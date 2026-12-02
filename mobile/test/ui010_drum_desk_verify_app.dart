// QA-only Windows verification entry point for ui-010 (track kinds and the
// desktop drum screen: pads, the editing grid and pads on one screen, the pad
// keys, "+ sound", beatbox; docs/specs/ui/ui-010-track-kinds-and-surfaces.md).
// Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), opens the current
// EditScreen on a sandbox song and, through the widgets' own callbacks and
// pointer events made in code (not OS mouse / keyboard input), captures the
// drum screen with the real fonts at the window size (ko, en), into
// UI010_ROOT/captures with native-verification.json. UI010_WAIT=1 keeps the
// window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui010_drum_desk_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_instrument.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI010_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-010\verify',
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
    for (final s in const [0, 6, 8, 16, 22, 24]) DrumNote(kind: 'kick', step: s, velocity: 100),
    for (var s = 4; s < 32; s += 8) DrumNote(kind: 'snare', step: s, velocity: 90),
  ];
  final a = Section(
      id: 'A',
      name: 'A',
      bars: 2,
      // an old song's lanes too: Melody Fill is a base track, plus an Audio
      // lane and a Guitar IN lane
      extras: [const TrackRef('audio_x1', 'audio'), TrackRef('${kGuitarInputTrack.id}_x2', 'audio')],
    )
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 28)])
    ..tracks['melodyDec'] = TrackData(notes: [n(76, 16, 8)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: beat())
    ..tracks['beatDec'] = TrackData(drums: [DrumNote(kind: 'clap', step: 4, velocity: 80)]);
  return Song(id: 'ui010-verify', title: '드럼 화면 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
}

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
  final wait = Platform.environment['UI010_WAIT'] == '1';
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
    // ui-028: the question was answered (headphones): a hum take is heard
    LoopPrefs.instance.vocalBackingAsked.value = true;
    LoopPrefs.instance.vocalBackingOn.value = true;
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

    DrumGrid? grid() => find<DrumGrid>();
    List<String> rows() => [for (final d in grid()!.specs) d.kind];
    Offset cell(String kind, int step) {
      final lanes = rectOf(const ValueKey('drum-grid-lanes'))!;
      final r = rows();
      return Offset(lanes.left + (step + .5) * lanes.width / grid()!.steps, lanes.top + (r.indexOf(kind) + .5) * lanes.height / r.length);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};

    Future<void> pass(String lang) async {
      final tag = '$lang-window';
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setEditTracksFolded(false);
      await LoopPrefs.instance.setKeyboardBindings(kDrumHandsGroup, [for (final key in drumHandKeys) key.usbHidUsage]);
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
      await settle(2000);
      Arrangement lanes() => find<Arrangement>()!;

      // 1. the track kinds of an old song (arrange view): names and icons
      final names = lanes().tools!.names;
      c['oldSongNames'] =
          [for (final t in lanes().tracks) names[t.id]].join(',') ==
          (ko ? '멜로디,멜로디 2,베이스,드럼,샘플 패드,보컬,보컬 2,악기 녹음' : 'Melody,Melody 2,Bass,Drums,Sample Pad,Vocal,Vocal 2,Instrument');
      final by = {for (final t in lanes().tracks) t.id: t};
      c['oneIconAKind'] = by['drums']!.icon != by['beatDec']!.icon && by['guitarInput_x2']!.icon != by['vocal']!.icon;
      await capture('$tag-01-track-kinds');

      // 2. the drum screen, three rows
      lanes().onOpenTrack!('drums');
      await settle(1200);
      c['desk'] = grid() != null && grid()!.desk && rectOf(const ValueKey('drum-desk-grid')) != null;
      c['noSwitch'] = tapOfText(ko ? '그리드' : 'Grid', under: 'EditScreen') == null;
      final box = rectOf(const ValueKey('drum-desk-grid'))!;
      for (final kind in const ['hihat', 'snare', 'kick']) {
        final left = rectOf(ValueKey('drum-pad-L-$kind')), right = rectOf(ValueKey('drum-pad-R-$kind')), row = rectOf(ValueKey('drum-row-$kind'));
        c['padBesideRow:$kind'] =
            left != null && right != null && row != null && (left.center.dy - row.center.dy).abs() < 1.5 && (right.center.dy - row.center.dy).abs() < 1.5 && left.width == 160 && right.width == 160;
      }
      c['padKeys'] =
          [for (final kind in const ['hihat', 'snare', 'kick']) textsUnder('drum-pad-key-L-$kind')].join() == 'DSA' &&
          [for (final kind in const ['hihat', 'snare', 'kick']) textsUnder('drum-pad-key-R-$kind')].join() == 'JKL';
      c['tools36x30'] = rectOf(const ValueKey('drum-draw-mode'))?.size == const Size(36, 30) && rectOf(const ValueKey('drum-select-mode'))?.size == const Size(36, 30);
      c['beatboxButton'] = textsUnder('desktop-hum') == (ko ? '비트박스' : 'Beatbox');
      c['keysButton'] = textsUnder('drum-keys') == (ko ? '연주 키' : 'Play keys');
      c['soundsButton'] = textsUnder('drum-sounds') == (ko ? '소리' : 'Sound');
      final lanesRect = rectOf(const ValueKey('drum-grid-lanes'))!;
      m['rows3'] = {'rowHeight': lanesRect.height / 3, 'gridBox': box.height, 'padHeight': rectOf(const ValueKey('drum-pad-L-kick'))?.height};
      c['inWindow'] = (rectOf(const ValueKey('drum-pad-R-kick'))?.bottom ?? 9999) <= window.height + .5 && (rectOf(const ValueKey('desktop-hum'))?.right ?? 9999) <= window.width + .5;
      await capture('$tag-02-drums');

      // 3. painting: a drag lights the cells passed, a right click turns one off
      final before = grid()!.notes.length;
      await press([cell('snare', 9), cell('snare', 11)]);
      c['dragPaints'] = grid()!.notes.where((n) => n.kind == 'snare' && n.step >= 9 && n.step <= 11).length == 3;
      await press([cell('snare', 10)], buttons: kSecondaryButton);
      c['rightClickClears'] = grid()!.notes.length == before + 2;
      await press([cell('snare', 9)]);
      c['clickAgainClears'] = grid()!.notes.length == before + 1;
      await capture('$tag-03-painted');

      // 4. Select: a cell picked, the Notes tab
      await tap('drum-select-mode', 600);
      await press([cell('kick', 0)]);
      c['pickOpensNotes'] = rectOf(const ValueKey('drum-notes-tab')) != null && textsUnder('grid-picked-count') == (ko ? '1개 고름' : '1 selected');
      await capture('$tag-04-picked');
      await tap('drum-draw-mode', 600);

      // 5. "+ sound"
      await tap('drum-sounds', 800);
      c['soundsList'] = rectOf(const ValueKey('drum-sounds-popover')) != null && textsUnder('drum-sounds-count') == '3 / 8';
      await capture('$tag-05-sounds');
      for (final kind in const ['crash', 'ride', 'rimshot', 'cowbell']) {
        await tap('drum-sound-$kind', 500);
      }
      c['sevenRows'] = rows().join(',') == 'crash,ride,hihat,rimshot,snare,cowbell,kick' && textsUnder('drum-sounds-count') == '7 / 8';
      await tap('drum-sounds', 600);
      final hands = DrumHands.of(rows());
      c['handsShared'] =
          hands.left.every((kind) => rectOf(ValueKey('drum-pad-L-$kind')) != null && rectOf(ValueKey('drum-pad-R-$kind')) == null) &&
          hands.right.every((kind) => rectOf(ValueKey('drum-pad-R-$kind')) != null);
      c['keysShared'] = [for (final kind in hands.left) textsUnder('drum-pad-key-L-$kind')].join() == 'ASDF' && [for (final kind in hands.right) textsUnder('drum-pad-key-R-$kind')].join() == 'JKL';
      final lanes7 = rectOf(const ValueKey('drum-grid-lanes'))!, box7 = rectOf(const ValueKey('drum-desk-grid'))!;
      m['rows7'] = {'rowHeight': lanes7.height / 7, 'gridBox': box7.height, 'padHeight': rectOf(ValueKey('drum-pad-L-${hands.left.first}'))?.height};
      // no scrolling: the rows fill the box
      c['sevenRowsFit'] = (lanes7.height - (box7.height - 2)).abs() < 1.5 && lanes7.height / 7 >= 18;
      await capture('$tag-06-seven-rows');

      // 6. the play keys window
      await tap('drum-keys', 900);
      c['keysDialog'] = rectOf(const ValueKey('drum-keys-dialog')) != null && textsUnder('drum-key-slot-0') == 'A' && textsUnder('drum-key-slot-7').isEmpty;
      await capture('$tag-07-play-keys');
      await tap('drum-keys-cancel', 700);

      // 7. beatbox
      await tap('desktop-hum', 1200);
      final modal = elementNamed('_HumModal');
      c['beatboxWindow'] = modal != null && (modal.widget as dynamic).beatbox == true;
      m['beatboxSoundsShown'] = rectOf(const ValueKey('beatbox-sounds')) != null;
      await capture('$tag-08-beatbox');
      if (modal != null) {
        Navigator.of(modal).pop();
        await settle(900);
      }
      c['beatboxClosed'] = elementNamed('_HumModal') == null;

      // 8. the sample pad track is as it was
      find<Arrangement>()!.onSelect('beatDec');
      await settle(900);
      c['samplePadKeepsSwitch'] = tapOfText(ko ? '그리드' : 'Grid', under: 'EditScreen') != null && rectOf(const ValueKey('drum-desk-grid')) == null;
      await capture('$tag-09-sample-pad');
      navigator!.pop();
      await settle(800);
    }

    await pass('ko');
    await pass('en');
    await LocaleService.instance.setLocale(const Locale('ko'));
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
    debugPrint('[ui010-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
