// QA-only Windows verification entry point for ui-010 C (the desktop sample
// pad screen; docs/specs/ui/ui-010-track-kinds-and-surfaces.md). Never part
// of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), with a silent synth
// (no sound is played). Through the widgets' own callbacks (not OS mouse /
// keyboard input) it captures the screen with the real fonts at the window
// size (ko, en) into UI010P_ROOT/captures with native-verification.json.
//
// Build: flutter build windows --debug --no-pub -t test/ui010_sample_pad_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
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
  'UI010P_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-010\verify-pad',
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

/// No sound: the count-in clicks and the melody are not played.
class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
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

Rect? rectOf(String key) => _rectWhere((e) => e.widget.key == ValueKey(key));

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

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(String key) {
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
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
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

T? find<T extends Widget>() {
  T? result;
  void visit(Element element) {
    if (element.widget is T) result ??= element.widget as T;
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Song _song() {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 28)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: [for (var s = 0; s < 32; s += 4) DrumNote(kind: 'kick', step: s, velocity: 100)])
    ..tracks['beatDec'] = TrackData(
      drums: [
        for (final s in const [4, 12, 20, 28]) DrumNote(kind: 'clap', step: s, velocity: 90),
        for (var s = 0; s < 32; s += 4) DrumNote(kind: 'shaker', step: s, velocity: 70),
        for (final s in const [14, 30]) DrumNote(kind: 'tambourine', step: s, velocity: 80),
      ],
    );
  return Song(id: 'ui010-pad-verify', title: '샘플 패드 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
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
  SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1); // no sound
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code (no OS mouse / keyboard input); silent synth',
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

    Future<void> capture(String name, {int wait = 700}) async {
      await settle(wait);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    Future<void> tap(String key, [int ms = 600]) async {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool has(String key) => rectOf(key) != null;
    bool inWindow(String key) {
      final r = rectOf(key);
      return r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    }

    DrumGrid? grid() => find<DrumGrid>();
    List<String> rows() => [for (final s in grid()!.specs) s.kind];
    const six = ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setEditTracksFolded(false);
      await LoopPrefs.instance.setKeyboardBindings(kDrumHandsGroup, [for (final key in drumHandKeys) key.usbHidUsage]);
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
      await settle(2000);
      find<Arrangement>()!.onOpenTrack!('beatDec');
      await settle(1400);

      // 1. one screen, six pads over two hands
      c['desk'] = grid() != null && grid()!.desk && grid()!.pads != null && has('drum-desk-grid');
      c['sixPadsInOrder'] = rows().join(',') == six.join(',');
      c['noSwitchNoHum'] = !has('desktop-hum') && has('drum-keys') && has('drum-draw-mode') && has('drum-select-mode');
      c['padAdd'] = has('pad-add') && !has('drum-sounds') && textsUnder('pad-add') == (ko ? '패드' : 'Pad');
      c['hands'] =
          [for (final kind in six.sublist(0, 3)) has('drum-pad-L-$kind') && !has('drum-pad-R-$kind') && has('pad-sound-L-$kind')].every((v) => v) &&
          [for (final kind in six.sublist(3)) has('drum-pad-R-$kind') && !has('drum-pad-L-$kind') && has('pad-sound-R-$kind')].every((v) => v);
      c['keys'] =
          [for (final kind in six.sublist(0, 3)) textsUnder('drum-pad-key-L-$kind')].join() == 'ASD' &&
          [for (final kind in six.sublist(3)) textsUnder('drum-pad-key-R-$kind')].join() == 'JKL';
      c['inWindow'] = inWindow('drum-desk-grid') && inWindow('drum-pad-L-tambourine') && inWindow('drum-pad-R-claves');
      final box = rectOf('drum-desk-grid')!, lanes = rectOf('drum-grid-lanes')!;
      c['noScrolling'] = (lanes.height - (box.height - 2)).abs() < 1.5;
      m['six'] = {'grid': [box.left, box.top, box.width, box.height], 'row': lanes.height / 6, 'pad': rectOf('drum-pad-L-clap')!.height};
      await capture('$lang-p1-six-pads');

      // 2. the pad sound window
      await tap('pad-sound-L-clap', 900);
      c['window'] = has('pad-sound-dialog') && textsUnder('pad-sound-title') == (ko ? '패드 소리 · A' : 'Pad sound · A');
      c['fifteenSounds'] = const ['kick', 'snare', 'hihat', 'crash', 'ride', 'rimshot', 'clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves', 'woodhi', 'woodlo', 'triangle'].every((kind) => has('pad-sound-$kind'));
      c['tabs'] = textsUnder('pad-sound-dialog').contains(ko ? '기본 소리' : 'Built-in sounds') && textsUnder('pad-sound-mine') == (ko ? '내 소리|준비 중' : 'My sounds|Coming later');
      c['windowInWindow'] = inWindow('pad-sound-dialog') && inWindow('pad-remove');
      await capture('$lang-p2-pad-sound');
      await tap('pad-sound-kick', 700);
      c['pickChangesPadAndRow'] = rows().first == 'kick' && grid()!.notes.where((n) => n.kind == 'kick').length == 4 && grid()!.notes.every((n) => n.kind != 'clap');
      await capture('$lang-p2b-picked-kick');
      await tap('pad-sound-close', 800);
      c['closed'] = !has('pad-sound-dialog') && has('drum-pad-L-kick');

      // 3. two more pads: eight
      await tap('pad-add', 900);
      c['addOpensWindow'] = rows().length == 7 && has('pad-sound-dialog');
      await tap('pad-sound-triangle', 600);
      await tap('pad-sound-close', 800);
      await tap('pad-add', 900);
      await tap('pad-sound-close', 800);
      c['eight'] = rows().length == 8 && grid()!.pads!.onAdd == null;
      final box8 = rectOf('drum-desk-grid')!, lanes8 = rectOf('drum-grid-lanes')!;
      c['eightNoScrolling'] = (lanes8.height - (box8.height - 2)).abs() < 1.5;
      c['eightInWindow'] = [for (final kind in rows().sublist(0, 4)) inWindow('drum-pad-L-$kind')].every((v) => v) && [for (final kind in rows().sublist(4)) inWindow('drum-pad-R-$kind')].every((v) => v);
      m['eight'] = {'row': lanes8.height / 8, 'pad': rectOf('drum-pad-L-kick')!.height};
      await capture('$lang-p3-eight-pads');

      // 4. take one away (it has notes: asks first)
      await tap('pad-sound-L-shaker', 900);
      await tap('pad-remove', 900);
      c['removeAsks'] = has('confirm-delete');
      await capture('$lang-p4-remove-asks');
      await tap('confirm-delete-ok', 900);
      c['removed'] = rows().length == 7 && !rows().contains('shaker') && grid()!.notes.every((n) => n.kind != 'shaker');
      await capture('$lang-p4b-seven-pads');
      navigator!.pop();
      await settle(1200);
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
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
