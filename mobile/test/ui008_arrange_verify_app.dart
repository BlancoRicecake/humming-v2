// QA-only Windows verification entry point for ui-008 (desktop arrange view:
// whole-song timeline, section band and tools, track rows, inspector;
// docs/specs/ui/ui-008-arrange-view.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), opens the current
// EditScreen on a sandbox song and, through the widgets' own callbacks (code,
// not OS mouse / keyboard input), captures the arrange view with the real
// fonts at the window size and in a 960x600 box, into UI008_ROOT/captures
// with native-verification.json. UI008_WAIT=1 keeps the window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui008_arrange_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI008_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-008\verify',
);

String _inside(String path) {
  final full = p.normalize(p.absolute(path));
  if (!p.isWithin(p.normalize(_workspace), full)) {
    throw StateError('QA path escapes $_workspace: $path -> $full');
  }
  return full;
}

class _QaPathProvider extends PathProviderPlatform {
  _QaPathProvider(this.dirs);
  final Map<String, String> dirs;
  @override
  Future<String?> getApplicationDocumentsPath() async => dirs['documents'];
  @override
  Future<String?> getApplicationSupportPath() async => dirs['support'];
  @override
  Future<String?> getApplicationCachePath() async => dirs['cache'];
  @override
  Future<String?> getTemporaryPath() async => dirs['temp'];
  @override
  Future<String?> getLibraryPath() async => dirs['library'];
  @override
  Future<String?> getDownloadsPath() async => dirs['downloads'];
  @override
  Future<String?> getExternalStoragePath() async => dirs['documents'];
  @override
  Future<List<String>?> getExternalCachePaths() async => [dirs['cache']!];
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => [dirs['documents']!];
}

T? find<T extends Widget>([Key? key]) {
  T? result;
  void visit(Element element) {
    if (element.widget is T && (key == null || element.widget.key == key)) {
      result ??= element.widget as T;
    }
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

/// Global rect of the first render box matching [test].
Rect? _rectWhere(bool Function(Element e) test) {
  Rect? result;
  void visit(Element e) {
    if (result != null) return;
    if (test(e)) {
      final box = e.renderObject;
      if (box is RenderBox && box.hasSize) {
        result = box.localToGlobal(Offset.zero) & box.size;
        return;
      }
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Rect? rectOf(Key key) => _rectWhere((e) => e.widget.key == key);
Rect? rectOfType(String type) => _rectWhere((e) => e.widget.runtimeType.toString() == type);

/// The nearest GestureDetector tap above a Text showing [label], inside the
/// first widget of runtime type [under].
VoidCallback? tapOfText(String label, {required String under}) {
  VoidCallback? found;
  void visit(Element e, VoidCallback? tap) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) tap = w.onTap;
    if (w is Text && w.data == label && tap != null) {
      found = tap;
      return;
    }
    e.visitChildren((c) => visit(c, tap));
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == under) {
      visit(e, null);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(Key key) {
  VoidCallback? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) found = w.onTap;
    if (w is InkResponse && w.onTap != null) found = w.onTap;
    if (w is ButtonStyleButton && w.onPressed != null) found = w.onPressed;
    if (found == null) e.visitChildren(visit);
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.key == key) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

Song _song() {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  List<DrumNote> beat() => [
    for (var s = 0; s < 32; s += 2) DrumNote(kind: 'hihat', step: s, velocity: 70),
    for (var s = 0; s < 32; s += 8) DrumNote(kind: 'kick', step: s, velocity: 100),
    for (var s = 4; s < 32; s += 8) DrumNote(kind: 'snare', step: s, velocity: 90),
  ];
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 28)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: beat());
  final b = Section(id: 'B', name: 'B', bars: 2, repeats: 2)
    ..tracks['melody'] = TrackData(notes: [n(72, 0, 14), n(76, 16, 12)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 4) n(45, s, 3)])
    ..tracks['drums'] = TrackData(drums: beat());
  final c = Section(id: 'C', name: 'C', bars: 2)
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(40, s, 6)])
    ..tracks['drums'] = TrackData(drums: beat());
  return Song(id: 'ui008-verify', title: '편곡 보기 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a, b, c]);
}

Future<void> main() async {
  final root = _inside(_root);
  final dirs = {
    for (final name in ['documents', 'support', 'cache', 'temp', 'library', 'downloads']) name: _inside(p.join(root, 'data', name)),
  };
  for (final d in dirs.values) {
    await Directory(d).create(recursive: true);
  }
  final sysTemp = p.normalize(p.absolute(Directory.systemTemp.path));
  if (!p.isWithin(p.normalize(_workspace), sysTemp)) {
    throw StateError('Set TMP/TEMP inside $_workspace before launching (currently $sysTemp), e.g. ${dirs['temp']}');
  }
  PathProviderPlatform.instance = _QaPathProvider(dirs);
  SharedPreferences.setMockInitialValues({}); // never the user's AppData file
  LoopStorage.rootOverride = Directory(dirs['documents']!);
  final wait = Platform.environment['UI008_WAIT'] == '1';
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'automatic part = widget callbacks from code (no OS mouse / keyboard input)',
    'wait': wait,
    'sandbox': dirs,
    'systemTemp': sysTemp,
    'captures': <String, dynamic>{},
    'checks': <String, dynamic>{},
    'measure': <String, dynamic>{},
  };
  final errors = <String>[];
  final checks = report['checks'] as Map<String, dynamic>;
  final measure = report['measure'] as Map<String, dynamic>;
  NavigatorState? navigator;
  Future<void> settle([int ms = 500]) => Future<void>.delayed(Duration(milliseconds: ms));
  try {
    await app.main();
    FlutterError.onError = (d) => errors.add(d.toString());
    await settle(1000);
    LoopPrefs.instance.metro.value = false;
    void visitNav(Element e) {
      if (e is StatefulElement && e.state is NavigatorState) navigator ??= e.state as NavigatorState;
      e.visitChildren(visitNav);
    }

    visitNav(WidgetsBinding.instance.rootElement!);

    Future<void> capture(String name) async {
      await settle(700);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    DesktopTopBar top() => find<DesktopTopBar>()!;
    DesktopCommands commands() => find<DesktopCommands>()!;
    SongSectionBand band() => find<SongSectionBand>()!;
    Future<void> tap(String key, [int ms = 500]) async {
      final f = tapOf(ValueKey(key));
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};

    Future<void> pass(String lang, Size? box) async {
      final tag = '$lang-${box == null ? 'window' : '${box.width.toInt()}x${box.height.toInt()}'}';
      final size = box ?? window;
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      navigator!.push(
        MaterialPageRoute<void>(
          builder:
              (context) =>
                  box == null
                      ? EditScreen(song: _song())
                      : Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: box.width,
                          height: box.height,
                          child: MediaQuery(
                            data: MediaQuery.of(context).copyWith(size: box),
                            child: EditScreen(song: _song()),
                          ),
                        ),
                      ),
        ),
      );
      await settle(2000);

      // 1. the whole song, section A selected
      final spans = find<Arrangement>()?.song;
      c['wholeSong4Spans'] = spans != null && spans.length == 4;
      c['noSongSettings'] = rectOf(const ValueKey('top-song-settings')) == null;
      final tools = rectOf(const ValueKey('section-tools'));
      c['toolsRow44'] = tools != null && tools.height == DesktopSectionTools.height;
      for (final key in const ['section-tool-rename', 'section-tool-bars-1', 'section-tool-bars-16', 'section-tool-repeat-minus', 'section-tool-repeat-plus', 'section-tool-duplicate', 'section-tool-delete']) {
        final r = rectOf(ValueKey(key));
        m['right:$key'] = r?.right;
      }
      final del = rectOf(const ValueKey('section-tool-delete'));
      final zoomOut = rectOf(const ValueKey('timeline-zoom-out'));
      // at the window size every tool is on screen without scrolling the row
      c['toolsFitOrScroll'] = del != null && zoomOut != null && (box != null || del.right <= zoomOut.left);
      final add = rectOf(const ValueKey('section-add'));
      final chipA = rectOf(const ValueKey('A'));
      c['addBeforeFirstChip'] = add != null && chipA != null && add.right <= chipA.left + .5;
      m['chipA'] = chipA?.toString();
      m['chipB'] = rectOf(const ValueKey('B'))?.toString();
      await capture('$tag-01-song-section-a');

      // 2. section B selected (twice as wide: two repeats)
      band().onSwitch(1);
      await settle(600);
      c['bSelected'] = find<Arrangement>()?.section.id == 'B';
      await capture('$tag-02-section-b');

      // 3. rename in place
      await tap('section-tool-rename', 700);
      c['renameInPlace'] = rectOf(const ValueKey('section-rename-field')) != null;
      await capture('$tag-03-rename-in-place');
      band().renaming.value = null;
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(400);

      // 4. 4 bars, then a new section after B
      await tap('section-tool-bars-4', 700);
      c['bars4'] = find<Arrangement>()?.section.bars == 4;
      await capture('$tag-04-b-4-bars');
      commands().undo();
      await settle(400);
      await tap('section-add', 700);
      c['addedAfterB'] = band().sections.length == 4 && band().activeIdx == 2 && band().sections[3].id == 'C';
      await capture('$tag-05-added-after-b');
      commands().undo();
      await settle(400);

      // 5. the song plays across the whole timeline
      top().onPlayAll();
      await settle(1500);
      c['songPlaying'] = top().songPlaying && find<Arrangement>()?.song?.length == 4;
      await capture('$tag-06-song-playing');
      top().onStop();
      await settle(400);

      // 5b. the track rows: names, the row menu, rename in place, a muted row
      final rows = find<Arrangement>()!;
      c['trackNames'] = rows.tools?.names['melody'] == (lang == 'ko' ? '멜로디' : 'Melody') && rows.tools?.names['melodyDec'] == (lang == 'ko' ? '멜로디 2' : 'Melody 2');
      c['noHintLine'] = rectOf(const ValueKey('arrange-hint')) == null;
      await tap('track-menu-melody', 700);
      c['trackMenuOpen'] = rectOf(const ValueKey('track-menu-rename-melody')) != null;
      await capture('$tag-08-track-menu');
      await tap('track-menu-melody', 400);
      rows.tools!.renaming.value = 'melody';
      await settle(700);
      c['trackRenameInPlace'] = rectOf(const ValueKey('track-rename-field')) != null;
      await capture('$tag-09-track-rename');
      rows.tools!.renaming.value = null;
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(400);
      rows.onToggleMute('bass');
      await settle(500);
      await capture('$tag-10-muted-row');
      rows.onToggleMute('bass');
      await settle(300);

      // 5c. the add-track cards
      rows.onAddTrack!();
      await settle(800);
      final cards = rectOf(const ValueKey('add-track-cards'));
      c['addTrackCards'] = cards != null && rectOf(const ValueKey('add-track-beatDec')) != null && rectOf(const ValueKey('add-track-audio')) == null;
      c['addTrackCardsInWindow'] = cards != null && cards.left >= 0 && cards.right <= window.width && cards.bottom <= window.height;
      await capture('$tag-11-add-track-cards');
      navigator!.pop();
      await settle(500);

      // 5d. the inspector: no groove, Advanced folded then open (docked windows)
      c['noGrooveRow'] = rectOf(const ValueKey('inspector-groove')) == null;
      if (rectOf(const ValueKey('inspector-advanced')) != null) {
        c['advancedFolded'] = rectOf(const ValueKey('inspector-pan')) == null;
        await capture('$tag-12-inspector-folded');
        LoopPrefs.instance.inspectorAdvancedOpen.value = true;
        await settle(500);
        c['advancedOpen'] = rectOf(const ValueKey('inspector-pan')) != null;
        await capture('$tag-13-inspector-advanced');
        LoopPrefs.instance.inspectorAdvancedOpen.value = false;
        await settle(300);
      }

      // 5e. zoomed in around section B; the scroll bar under the rows
      band().onSwitch(1);
      await settle(400);
      await tap('timeline-zoom-in', 400);
      await tap('timeline-zoom-in', 600);
      final bar = rectOf(const ValueKey('timeline-scroll'));
      final view = find<Arrangement>()!.visible;
      // section B's first instance is steps 32..64
      c['zoomKeepsSectionInView'] = view.start <= 32.5 && view.end >= 63.5;
      // (in the 960x600 box the rows fill the room, so the bar is at its bottom)
      c['scrollBarUnderRows'] = bar != null && (box != null || bar.bottom < size.height - 30);
      m['zoomedView'] = '${view.start.toStringAsFixed(1)}..${view.end.toStringAsFixed(1)}';
      await capture('$tag-14-zoomed');
      tapOf(const ValueKey('timeline-zoom-out'))?.call();
      await settle(300);
      tapOf(const ValueKey('timeline-zoom-out'))?.call();
      await settle(400);

      // 6. the delete question (section A has notes)
      band().onSwitch(0);
      await settle(400);
      await tap('section-tool-delete', 700);
      c['deleteAsks'] = rectOf(const ValueKey('confirm-delete')) != null;
      await capture('$tag-07-delete-confirm');
      await tap('confirm-delete-cancel');
      c['inWindow'] = (rectOf(const ValueKey('section-tools'))?.right ?? 9999) <= size.width + .5;
      navigator!.pop();
      await settle(800);
    }

    await pass('ko', null);
    await pass('ko', const Size(960, 600));
    await pass('en', const Size(960, 600));
    await LocaleService.instance.setLocale(const Locale('ko'));
    await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
    navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
    await settle(1500);
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  if (wait) {
    debugPrint('[ui008-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
