// QA-only Windows verification entry point for ui-006 (starting a new song:
// the "new song" window, the editor without tracks, the first track's
// guidance, starting from a MIDI file;
// docs/specs/ui/ui-006-new-song-start.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written) and, through the
// widgets' own callbacks and pointer events made in code (not OS mouse /
// keyboard input; the file window is replaced by a file made in code),
// captures the screens with the real fonts at the window size (ko, en) and
// the editor without tracks in a 960x600 box, into UI006_ROOT/captures with
// native-verification.json. UI006_WAIT=1 keeps the window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui006_new_song_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/looptap/widgets/track_kind_cards.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/smf_builder.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI006_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-006\verify',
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

/// A song with no tracks ("start with an empty editor").
Song _blank() => Song(
  id: 'ui006-blank',
  title: '빈 곡',
  sections: [Section(id: 'A', name: 'A', removedBaseTracks: {for (final t in kTracks) t.id})],
);

List<SmfEvent> _everyBar(int channel, int pitch, int from, int to, {int length = kSmfStep * 2}) => [
  for (var b = from; b <= to; b++) ...smfNote(channel, pitch, (b - 1) * kSmfBar, length),
];

/// 20 bars: a lead, a bass line and drums.
Uint8List _goodMidi() => smfSong(
  bpm: 96,
  parts: [
    [smfName('Lead'), smfProgram(0, 80), for (var b = 0; b < 20; b++) ...smfNote(0, 60 + const [0, 4, 7, 12, 7, 4][b % 6], b * kSmfBar, kSmfBar - kSmfStep)],
    [smfProgram(1, 33), for (var b = 0; b < 20; b++) ...[...smfNote(1, 36, b * kSmfBar, kSmfPpq), ...smfNote(1, 43, b * kSmfBar + kSmfPpq * 2, kSmfPpq)]],
    [for (var b = 0; b < 20; b++) ...[...smfNote(9, 36, b * kSmfBar, kSmfStep), ...smfNote(9, 38, b * kSmfBar + kSmfPpq, kSmfStep), ...smfNote(9, 36, b * kSmfBar + kSmfPpq * 2, kSmfStep), ...smfNote(9, 38, b * kSmfBar + kSmfPpq * 3, kSmfStep)]],
  ],
);

/// A waltz: not in 4/4, cannot be opened.
Uint8List _waltzMidi() => smfSong(beats: 3, parts: [_everyBar(0, 60, 1, 4)]);

Element? elementNamed(String name) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == name) {
      found = e;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found;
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
  final wait = Platform.environment['UI006_WAIT'] == '1';
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'automatic part = widget callbacks and pointer events made in code (no OS mouse / keyboard input)',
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

    Future<void> tap(String key, [int ms = 500]) async {
      final f = tapOf(ValueKey(key));
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    var pointer = 900;
    Future<void> press(List<Offset> path, {int buttons = kPrimaryButton}) async {
      final id = pointer++;
      GestureBinding.instance.handlePointerEvent(PointerDownEvent(pointer: id, position: path.first, kind: PointerDeviceKind.mouse, buttons: buttons));
      await settle(60);
      for (final at in path.skip(1)) {
        GestureBinding.instance.handlePointerEvent(PointerMoveEvent(pointer: id, position: at, kind: PointerDeviceKind.mouse, buttons: buttons));
        await settle(60);
      }
      GestureBinding.instance.handlePointerEvent(PointerUpEvent(pointer: id, position: path.last, kind: PointerDeviceKind.mouse));
      await settle(500);
    }

    String textsUnder(String key) {
      final found = <String>[];
      void visit(Element e) {
        final w = e.widget;
        if (w is Text && w.data != null) found.add(w.data!);
        e.visitChildren(visit);
      }

      var done = false;
      void start(Element e) {
        if (done) return;
        if (e.widget.key == ValueKey(key)) {
          done = true;
          visit(e);
          return;
        }
        e.visitChildren(start);
      }

      start(WidgetsBinding.instance.rootElement!);
      return found.join('|');
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool inWindow(Rect? r) => r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    bool has(String key) => rectOf(ValueKey(key)) != null;
    Future<bool> waitUntil(bool Function() done, [int ms = 6000]) async {
      for (var t = 0; t < ms && !done(); t += 100) {
        await settle(100);
      }
      return done();
    }

    String? fileName;
    Uint8List? fileBytes;
    var fileWindows = 0;
    SongsScreen.debugMidiPicker = () async {
      fileWindows++;
      return fileBytes == null ? null : (name: fileName!, bytes: fileBytes!);
    };

    // ── the song list of someone with no song yet, and the window ──
    for (final lang in const ['ko', 'en']) {
      final tag = '$lang-window';
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await settle(900);
      c['firstSongCardSaysNewSong'] = textsUnder('first-song-start') == (ko ? '새 곡 시작하기' : 'Start a new song');
      c['noMidiIconInHeader'] = !has('songs-import-midi');
      await capture('$tag-01-first-song');
      await tap('first-song-start', 900);
      c['windowOpens'] = has('new-song-dialog') && elementNamed('EditScreen') == null;
      final cards = [for (final key in const ['new-song-hum', 'new-song-midi', 'new-song-blank']) rectOf(ValueKey(key))];
      if (cards.every((r) => r != null)) {
        m['cards'] = [for (final r in cards) {'left': r!.left, 'top': r.top, 'width': r.width, 'height': r.height}];
        c['threeCardsOneSize'] = {for (final r in cards) '${(r!.width * 10).round()}x${(r.height * 10).round()}'}.length == 1 && {for (final r in cards) (r!.top * 10).round()}.length == 1;
        c['cardGap14'] = (cards[1]!.left - cards[0]!.right - 14).abs() < .1 && (cards[2]!.left - cards[1]!.right - 14).abs() < .1;
        c['cardsInWindow'] = cards.every(inWindow);
      } else {
        c['threeCardsOneSize'] = false;
      }
      c['cardTitles'] =
          textsUnder('new-song-hum').startsWith(ko ? '허밍으로 시작|' : 'Start by humming|') &&
          textsUnder('new-song-midi').startsWith(ko ? 'MIDI 파일로 시작|' : 'Start from a MIDI file|') &&
          textsUnder('new-song-blank').startsWith(ko ? '빈 편집기로 시작|' : 'Start with an empty editor|');
      await capture('$tag-02-new-song-window');
      await tap('new-song-close', 700);
      c['closeMakesNoSong'] = !has('new-song-dialog') && elementNamed('EditScreen') == null;
    }

    Future<void> pass(String lang) async {
      final tag = '$lang-window';
      final ko = lang == 'ko';
      final c = checks[tag] as Map<String, dynamic>;
      final m = measure[tag] as Map<String, dynamic>;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
      LoopPrefs.instance.firstTrackHintSeen.value = false;
      await settle(600);

      // 1. "start with an empty editor": the editor without tracks
      await tap(has('first-song-start') ? 'first-song-start' : 'songs-new', 900);
      await tap('new-song-blank', 2200);
      c['blankOpensNoTracks'] = elementNamed('EditScreen') != null && has('no-tracks') && find<Arrangement>() == null;
      c['blankInArrangeView'] = LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewArrange;
      c['noTracksInWindow'] = inWindow(rectOf(const ValueKey('no-tracks')));
      c['inspectorSaysSo'] = has('inspector-no-tracks');
      m['noTracks'] = {'texts': textsUnder('no-tracks'), 'inspector': textsUnder('inspector-no-tracks')};
      await capture('$tag-03-no-tracks');

      // 2. the first track: selected, still the arrange view, the bubble
      find<TrackKindCards>()!.onPick('melody');
      await settle(1200);
      final lanes = find<Arrangement>();
      c['firstTrackMade'] = lanes != null && lanes.tracks.length == 1 && lanes.tracks.single.id == 'melody' && !has('no-tracks');
      c['firstTrackHint'] = textsUnder('first-track-hint') == (ko ? '줄을 더블클릭하거나 Enter를 누르면 음을 넣는 화면이 열려요' : 'Double-click the row or press Enter to open the screen where you put the notes in');
      c['hintInWindow'] = inWindow(rectOf(const ValueKey('first-track-hint')));
      c['stillArrangeView'] = LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewArrange;
      await capture('$tag-04-first-track-hint');

      // 3. opened: on its grid, with the "first note" card; a click on the
      // card lands on the cell behind it
      find<Arrangement>()!.onOpenTrack!('melody');
      await settle(1500);
      final guide = rectOf(const ValueKey('empty-grid-guide'));
      c['opensOnGrid'] = find<StepGrid>() != null && guide != null && LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewEdit;
      c['guideInWindow'] = inWindow(guide);
      c['hintGone'] = !has('first-track-hint');
      m['emptyGuide'] = {'texts': textsUnder('empty-grid-guide'), 'width': guide?.width, 'height': guide?.height};
      await capture('$tag-05-empty-grid');
      if (guide != null) {
        await press([guide.center]);
        c['clickThroughGuide'] = find<StepGrid>()!.notes.length == 1 && !has('empty-grid-guide');
        await capture('$tag-06-first-note');
      }
      navigator!.pop();
      await settle(1200);
      c['backOnList'] = elementNamed('EditScreen') == null;

      // 4. "start from a MIDI file": the whole file, the arrange view, the line
      fileName = ko ? '여름 노래.mid' : 'summer song.mid';
      fileBytes = _goodMidi();
      final before = fileWindows;
      await tap('songs-new', 900);
      await tap('new-song-midi', 100);
      final opened = await waitUntil(() => elementNamed('EditScreen') != null && has('midi-opened'));
      c['midiOpens'] = opened && fileWindows == before + 1 && elementNamed('AlertDialog') == null;
      c['midiLine'] = textsUnder('midi-opened') == (ko ? '여름 노래.mid을 열었어요 · 트랙 3개 · 20마디' : 'Opened summer song.mid · 3 tracks · 20 bars');
      final line = rectOf(const ValueKey('midi-opened'));
      c['midiLineUnderTopBar'] = inWindow(line) && line!.top < 120;
      m['midiLine'] = {'top': line?.top, 'left': line?.left, 'width': line?.width, 'height': line?.height};
      await capture('$tag-07-midi-opened');
      final midiLanes = find<Arrangement>();
      c['midiTracksOnly'] = midiLanes != null && {for (final t in midiLanes.tracks) t.id}.containsAll(const {'melody', 'melodyDec', 'drums'}) && midiLanes.tracks.length == 3;
      c['midiArrangeView'] = LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewArrange;
      final midiSong = find<EditScreen>()?.song;
      c['midiSections'] = midiSong != null && [for (final s in midiSong.sections) '${s.name}:${s.bars}'].join(',') == 'A:8,B:8,C:4';
      c['midiLineGoesAway'] = await waitUntil(() => !has('midi-opened'), 7000);
      await capture('$tag-08-midi-song');
      navigator!.pop();
      await settle(1200);

      // 5. a file that cannot be opened: the window with the reason
      fileName = 'waltz.mid';
      fileBytes = _waltzMidi();
      await tap('songs-new', 900);
      await tap('new-song-midi', 100);
      c['failedWindow'] = await waitUntil(() => has('midi-open-failed'));
      await settle(400);
      c['failedWords'] = textsUnder('midi-open-failed').startsWith(
        ko
            ? '이 MIDI 파일을 읽지 못했어요|파일이 손상됐거나 지원하지 않는 형식일 수 있어요. 다른 파일로 다시 해 보세요.|4/4 박자가 아닌 파일은 아직 열 수 없어요|'
            : 'Could not read this MIDI file|The file may be damaged or in a format that is not supported. Try again with another file.|Files that are not in 4/4 cannot be opened yet|',
      );
      c['failedButtons'] = textsUnder('midi-open-failed-close') == (ko ? '닫기' : 'Close') && textsUnder('midi-open-failed-again') == (ko ? '다른 파일 고르기' : 'Pick another file');
      c['failedInWindow'] = inWindow(rectOf(const ValueKey('midi-open-failed')));
      await capture('$tag-09-midi-failed');
      // "pick another file": the file window again (cancelled this time)
      fileBytes = null;
      final again = fileWindows;
      await tap('midi-open-failed-again', 900);
      c['pickAnotherOpensFileWindow'] = fileWindows == again + 1 && !has('midi-open-failed') && elementNamed('EditScreen') == null;
    }

    await pass('ko');
    await pass('en');

    // ── the editor without tracks in a 960x600 box (real fonts) ──
    for (final lang in const ['ko', 'en']) {
      final c = <String, dynamic>{};
      checks['$lang-960x600'] = c;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      navigator!.push(
        MaterialPageRoute<void>(
          builder:
              (context) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 960,
                  height: 600,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(size: const Size(960, 600)),
                    child: EditScreen(song: _blank()),
                  ),
                ),
              ),
        ),
      );
      await settle(2200);
      final box = rectOf(const ValueKey('no-tracks'));
      c['noTracksIn960x600'] = box != null && box.right <= 960.5 && box.bottom <= 600.5;
      final cardsRect = rectOfType('TrackKindCards');
      c['cardsIn960x600'] = cardsRect != null && cardsRect.right <= 960.5 && cardsRect.bottom <= 600.5 && cardsRect.left >= 0;
      measure['$lang-960x600'] = {
        'noTracks': box == null ? null : [box.left, box.top, box.width, box.height],
        'cards': cardsRect == null ? null : [cardsRect.left, cardsRect.top, cardsRect.width, cardsRect.height],
      };
      await capture('$lang-960x600-10-no-tracks');
      navigator!.pop();
      await settle(900);
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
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
    debugPrint('[ui006-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
