// QA-only Windows verification entry point for ui-007 (desktop top bar and
// mixer panel, docs/specs/ui/ui-007-top-bar-mixer.md). Never part of the
// product build.
//
// Runs the REAL app (app.main()) with every path_provider location redirected
// into a sandbox inside the repo (the user's Documents songs / prefs.json /
// AppData are never read or written) and an in-memory shared_preferences
// store. It opens the current EditScreen on a sandbox song and, through the
// widgets' own callbacks (code, not mouse / keyboard input), captures with
// the real fonts: the top bar, the whole-song play state, the BPM popover,
// the key window, the mixer panel in the edit and arrange views, and the
// same in a 960x600 box, into UI007_ROOT/captures with
// native-verification.json.
//
// UI007_WAIT=1 (environment variable at launch): after the automatic part the
// app does NOT exit; it stays on the editor so a person can check the same
// build with the real mouse and keyboard.
//
// Build (debug: the root-layer capture uses debugLayer):
//   flutter build windows --debug --no-pub -t test/ui007_top_bar_mixer_verify_app.dart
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
import 'package:humming/looptap/widgets/desktop_mixer_panel.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI007_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-007\verify',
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
  final sec = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(
      notes: [n(69, 0, 4), n(72, 4, 2), n(71, 6, 2), n(69, 8, 8), n(72, 16, 4), n(74, 20, 4), n(76, 24, 6)],
    )
    ..tracks['bass'] = TrackData(notes: [n(45, 0, 8), n(40, 16, 8)])
    ..tracks['drums'] = TrackData(
      drums: [for (var s = 0; s < 32; s += 8) DrumNote(kind: 'kick', step: s, velocity: 100), for (var s = 4; s < 32; s += 8) DrumNote(kind: 'snare', step: s, velocity: 90)],
    );
  return Song(id: 'ui007-verify', title: '상단 바와 믹서 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [sec]);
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
  final wait = Platform.environment['UI007_WAIT'] == '1';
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
    Future<void> tap(String key, [int ms = 500]) async {
      final f = tapOf(ValueKey(key));
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    Future<void> openTrack(String id) async {
      top().onView!('arrange');
      await settle();
      find<Arrangement>()!.onOpenTrack!(id);
      await settle();
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};

    /// One pass over the editor laid out in [box] (null = the whole window).
    Future<void> pass(String lang, Size? box) async {
      final tag = '$lang-${box == null ? 'window' : '${box.width.toInt()}x${box.height.toInt()}'}';
      final size = box ?? window;
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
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
      await openTrack('melody');
      tapOfText(lang == 'ko' ? '그리드' : 'Grid', under: 'EditScreen')?.call();
      await settle(800);

      // 1. the top bar: no playhead readout, no more menu; A and the mixer button
      c['noPosition'] = rectOf(const ValueKey('top-position')) == null;
      c['noMoreMenu'] = rectOf(const ValueKey('top-more')) == null;
      final bar = rectOf(const ValueKey('desktop-top-bar'));
      for (final key in const ['top-back', 'top-title', 'top-view-switch', 'top-metro', 'top-count-in', 'top-loop', 'top-stop', 'top-play', 'top-play-all', 'top-record', 'top-bpm', 'top-key', 'top-undo', 'top-redo', 'top-mixer', 'top-shortcuts', 'top-export']) {
        final r = rectOf(ValueKey(key));
        c['inBar:$key'] = r != null && bar != null && r.width > 0 && r.left >= 0 && r.right <= size.width + .5 && r.bottom <= bar.bottom + .5;
      }
      m['title'] = rectOf(const ValueKey('top-title'))?.width;
      m['playAll'] = rectOf(const ValueKey('top-play-all'))?.size.toString();
      await capture('$tag-01-top-bar');

      // 2. A = the whole song; ▶ takes over
      top().onPlayAll();
      await settle(1500);
      c['songPlayingOnly'] = top().songPlaying && !top().playing;
      await capture('$tag-02-song-playing');
      top().onPlay();
      await settle(600);
      c['sectionPlayingOnly'] = top().playing && !top().songPlaying;
      top().onStop();
      await settle(400);
      c['stopped'] = !top().playing && !top().songPlaying;

      // 3. the BPM popover (under the button, inside the window)
      await tap('top-bpm');
      final pop = rectOf(const ValueKey('bpm-popover'));
      final bpm = rectOf(const ValueKey('top-bpm'));
      c['bpmPopoverBelowButton'] = pop != null && bpm != null && pop.top >= bpm.bottom && pop.left >= 0 && pop.right <= window.width;
      m['bpmPopover'] = pop?.toString();
      await capture('$tag-03-bpm-popover');
      await tap('top-bpm');

      // 4. the key window: pick F major, the button names both keys
      top().onKey();
      await settle(700);
      tapOfText('F', under: '_KeySheet')?.call();
      tapOfText(lang == 'ko' ? '메이저' : 'Major', under: '_KeySheet')?.call();
      await settle(400);
      final sheet = rectOfType('_KeySheet');
      m['keyWindowContentHeight'] = sheet?.height;
      // the modal shows 88 % of the window height minus 48 px of padding:
      // the whole window (buttons too) must fit a 600 px tall window
      c['keyWindowFits600'] = sheet != null && sheet.height <= 600 * .88 - 48;
      final apply = rectOf(const ValueKey('key-apply'));
      c['keyApplyVisible'] = apply != null && apply.bottom <= window.height;
      await capture('$tag-04-key-window');
      await tap('key-apply', 700);
      c['keyApplied'] = top().keyLabel == (lang == 'ko' ? 'F 메이저' : 'F Major');
      commands().undo();
      await settle(400);
      c['keyUndone'] = top().keyLabel == (lang == 'ko' ? 'A 마이너' : 'A Minor');

      // 5. the mixer panel in the edit view, while the section plays
      await tap('top-mixer');
      await tap('mixer-mute-vocal');
      top().onPlay();
      await settle(900);
      final panel = rectOf(const ValueKey('mixer-panel'));
      final handle = _rectWhere((e) => e.widget is DesktopSplitHandle);
      c['mixerOpenWhilePlaying'] = panel != null && top().playing && top().mixerOpen;
      c['mixerHeight172AtBottom'] = panel != null && panel.height == DesktopMixerPanel.height && (panel.bottom - size.height).abs() < .5;
      c['gridKeeps200'] = panel != null && handle != null && panel.top - handle.bottom >= 200;
      var whole = 0;
      for (final meta in find<DesktopMixerPanel>()?.tracks ?? const <TrackMeta>[]) {
        final s = rectOf(ValueKey('mixer-strip-${meta.id}'));
        if (s != null && panel != null && s.left >= panel.left - .5 && s.right <= panel.right + .5) whole++;
      }
      m['mixerWholeStrips'] = whole;
      c['mixerAtLeast4Strips'] = whole >= 4;
      m['mixerPanel'] = panel?.toString();
      m['editGridRoom'] = panel == null || handle == null ? null : panel.top - handle.bottom;
      await capture('$tag-05-mixer-edit-playing');
      top().onStop();
      await settle(400);

      // 6. the same panel in the arrange view
      top().onView!('arrange');
      await settle(700);
      final arrange = rectOf(const ValueKey('mixer-panel'));
      c['mixerInArrange'] = arrange != null && (arrange.bottom - size.height).abs() < .5;
      await capture('$tag-06-mixer-arrange');
      await tap('mixer-panel-close');
      c['mixerClosed'] = rectOf(const ValueKey('mixer-panel')) == null && !top().mixerOpen;
      navigator!.pop();
      await settle(800);
    }

    await pass('ko', null);
    await pass('ko', const Size(960, 600));
    await pass('en', const Size(960, 600));
    await LocaleService.instance.setLocale(const Locale('ko'));
    await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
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
    debugPrint('[ui007-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return; // keep running: the window stays open for real mouse / keyboard checks
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
