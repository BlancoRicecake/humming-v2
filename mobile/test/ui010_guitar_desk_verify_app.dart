// QA-only Windows verification entry point for ui-010 E-3 (the desktop
// instrument recording screen;
// docs/specs/ui/ui-010-track-kinds-and-surfaces.md). Never part of the
// product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). The audio engine is
// replaced by one made in code (no audio device is listed or opened) and
// the synth is silent. Through the widgets' own callbacks (not OS mouse /
// keyboard input) it captures the screen with the real fonts at the window
// size (ko, en) into UI010G_ROOT/captures with native-verification.json.
//
// Build: flutter build windows --debug --no-pub -t test/ui010_guitar_desk_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/guitar_engine.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI010G_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-010\verify-guitar',
);
const _track = 'guitarInput_x1';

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

/// No audio device: two names, a level that moves, and a tone for the take.
class _QaEngine implements GuitarEngine {
  final opens = <(int, int?)>[];
  int stops = 0, records = 0;
  final _clock = Stopwatch()..start();
  Stopwatch? _take;
  int _frames = 0;

  @override
  void refresh() {}
  @override
  List<String> devices({required bool output}) => output ? ['USB 헤드폰', '스피커 (Realtek Audio)'] : ['Scarlett Solo · 입력 1', '마이크 (Realtek Audio)'];
  @override
  void open(int input, int? output) => opens.add((input, output));
  @override
  void Function() get stop => () {
    stops++;
    _frames = _take == null ? _frames : (_take!.elapsedMilliseconds * GuitarEngine.rate / 1000).round();
    _take = null;
  };
  @override
  void Function() get close => () {};
  @override
  void setEffects(Set<GuitarEffect> effects) {}
  @override
  void setAmount(GuitarEffect effect, double amount) {}
  @override
  void setDetail(GuitarDetail parameter, double value) {}
  @override
  void Function(double) get volume => (_) {};
  @override
  double Function() get peak => () {
    final t = _clock.elapsedMilliseconds / 1000;
    return (.25 + .2 * math.sin(t * 7) * math.sin(t * 1.9)).clamp(0.02, 1.0);
  };
  @override
  double Function() get outputPeak => () => peak() * .7;
  @override
  int Function() get lost => () => 0;
  @override
  int Function() get frames => () => _take == null ? _frames : (_take!.elapsedMilliseconds * GuitarEngine.rate / 1000).round();
  @override
  void record(int capacity) {
    records++;
    _take = Stopwatch()..start();
  }

  @override
  Float32List take({required bool wet}) {
    final pcm = Float32List(math.max(4800, _frames));
    for (var i = 0; i < pcm.length; i++) {
      final t = i / GuitarEngine.rate;
      pcm[i] = (wet ? .5 : .25) * (.3 + .7 * math.sin(t * 2.6).abs()) * math.sin(2 * math.pi * 110 * t);
    }
    return pcm;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  final a = Section(id: 'A', name: 'A', bars: 2, extras: [const TrackRef(_track, 'audio')])
    ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(69 + (s ~/ 8) % 3, s, 6)])
    ..tracks[_track] = TrackData();
  return Song(id: 'ui010-guitar-verify', title: '악기 녹음 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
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
  var engine = _QaEngine();
  EditScreen.debugGuitarEngine = () => engine; // never a real audio device
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code; audio engine made in code (no device), silent synth',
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

    bool on(String key) => tapOf(key) != null;
    Future<bool> waitUntil(bool Function() done, [int ms = 9000]) async {
      for (var t = 0; t < ms && !done(); t += 100) {
        await settle(100);
      }
      return done();
    }

    List<Section> sections() => (((elementNamed('EditScreen')! as StatefulElement).state) as EditScreenDebug).debugSections;
    int clips() => sections().first.tracks[_track]?.effectiveClips.length ?? 0;

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      engine = _QaEngine();
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setEditTracksFolded(false);
      await LoopPrefs.instance.setGuitarDevices(input: 'Scarlett Solo · 입력 1', output: 'USB 헤드폰');
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
      await settle(2000);
      find<Arrangement>()!.onOpenTrack!(_track);
      await settle(1600);

      // 1. the sound side
      c['soundSide'] = has('guitar-sound') && !has('guitar-instrument') && find<DesktopSplitHandle>()!.folded;
      c['toolRow'] = ['guitar-view-sound', 'guitar-view-record', 'guitar-device-name', 'guitar-input-level', 'guitar-listen', 'guitar-device'].every(inWindow);
      c['rememberedDevice'] = textsUnder('guitar-device-name') == 'Scarlett Solo · 입력 1' && engine.opens.isEmpty;
      c['toolWords'] =
          textsUnder('guitar-view-sound') == (ko ? '소리' : 'Sound') &&
          textsUnder('guitar-listen') == (ko ? '듣기' : 'Listen') &&
          textsUnder('guitar-device') == (ko ? '장치 설정' : 'Device settings');
      c['noScrolling'] = has('guitar-rig');
      c['partsInWindow'] = ['board-drop', 'select-amp', 'library-reverb', 'guitar-output-sound', 'guitar-go-record'].every(inWindow);
      final amp = rectOf('select-amp'), row = rectOf('board-drop');
      m['sound'] = {'pedals': row == null ? null : [row.left, row.top, row.width, row.height], 'amp': amp == null ? null : [amp.left, amp.top, amp.width, amp.height]};
      c['ampHasRoom'] = amp != null && amp.height >= 120;
      await capture('$lang-r7-sound');
      await tap('guitar-listen', 900);
      c['listening'] = engine.opens.length == 1 && engine.opens.single.$2 == 0 && textsUnder('guitar-listen') == (ko ? '듣는 중' : 'Listening');
      await capture('$lang-r7b-listening', wait: 300);
      await tap('guitar-output-sound', 800);
      c['outputList'] = has('guitar-output-list') && textsUnder('guitar-output-list').contains(ko ? '바이올린' : 'Violin') && textsUnder('guitar-output-list').contains(ko ? '준비 중' : 'Coming later');
      await capture('$lang-r8-output-sound');
      await tap('guitar-output-sound', 600);
      await tap('guitar-device', 1000);
      c['deviceSettings'] = has('guitar-settings') && textsUnder('guitar-settings').startsWith(ko ? '장치 설정' : 'Device settings') && !textsUnder('guitar-settings').contains(ko ? '이 구간 녹음' : 'Record this section');
      await capture('$lang-r7c-device-settings');
      await tap('return-guitar-board', 800);

      // 2. the record side
      await tap('guitar-go-record', 900);
      c['recordSide'] = elementNamed('VocalRecordSurface') != null && !find<DesktopSplitHandle>()!.folded;
      c['recordTools'] = ['guitar-range-section', 'guitar-range-song', 'guitar-edit', 'guitar-sound-chip', 'guitar-clear'].every(inWindow) && !has('vocal-convert') && !has('vocal-autotune');
      c['recordToolsOff'] = !on('guitar-edit') && !on('guitar-clear') && !on('guitar-range-song');
      c['chip'] = textsUnder('guitar-sound-chip').startsWith(ko ? '기타 앰프 · 페달 ' : 'Guitar amp · ');
      await capture('$lang-r9-record-empty');
      await tap('vocal-rec', 400);
      c['countIn'] = has('vocal-countin') && textsUnder('vocal-rec-label') == (ko ? '취소' : 'Cancel');
      await capture('$lang-r9b-countin', wait: 100);
      c['recording'] = await waitUntil(() => has('vocal-live')) && engine.records == 1;
      await capture('$lang-r9c-recording', wait: 2600);
      await tap('vocal-rec', 300);
      c['take'] = await waitUntil(() => has('vocal-take')) && clips() == 1;
      c['takeWords'] = textsUnder('vocal-rec-label') == (ko ? '다시 녹음' : 'Record again') && on('guitar-edit') && on('guitar-clear');
      c['listeningGoesOn'] = engine.opens.length == 2;
      await capture('$lang-r10-take');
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
