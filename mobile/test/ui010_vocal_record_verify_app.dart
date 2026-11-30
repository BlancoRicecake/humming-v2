// QA-only Windows verification entry point for ui-010 E-1 and E-2 (the
// desktop vocal screen: recording in place, and its sound side;
// docs/specs/ui/ui-010-track-kinds-and-surfaces.md). Never part of the
// product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). The microphone is
// replaced by a recorder that writes a tone made in code and reports a
// made-up level; the synth is silent (no microphone is opened, no sound is
// played). Through the widgets' own callbacks (not OS mouse / keyboard
// input) it captures the screen with the real fonts at the window size
// (ko, en) into UI010V_ROOT/captures with native-verification.json.
//
// Build: flutter build windows --debug --no-pub -t test/ui010_vocal_record_verify_app.dart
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
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/vocal_fx_processor.dart';
import 'package:humming/looptap/music/vocal_fx.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_sound_surface.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI010V_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-010\verify-vocal',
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

/// No microphone: a tone with a slow swell in the file, a level that moves.
class _QaRecorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static final Uint8List tone = () {
    final pcm = Float32List(44100 * 24);
    for (var i = 0; i < pcm.length; i++) {
      final t = i / 44100;
      pcm[i] = (.12 + .3 * math.sin(t * 2.1).abs() * math.sin(t * .7 + 1).abs()) * math.sin(2 * math.pi * 220 * t);
    }
    return encodeWavMono16(pcm, 44100);
  }();
  int starts = 0, stops = 0;
  String? path;
  final _clock = Stopwatch()..start();

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async => true;
  @override
  Future<bool> isEncoderSupported(String id, AudioEncoder encoder) async => true;
  @override
  Future<void> start(String id, RecordConfig config, {required String path}) async {
    starts++;
    this.path = path;
    File(path).writeAsBytesSync(tone);
  }

  @override
  Future<String?> stop(String id) async {
    if (starts <= stops) return null;
    stops++;
    return path;
  }

  @override
  Future<void> dispose(String id) async {}
  @override
  Future<bool> isRecording(String id) async => starts > stops;
  @override
  Future<Amplitude> getAmplitude(String id) async {
    final t = _clock.elapsedMilliseconds / 1000;
    final v = -22 + 14 * math.sin(t * 9) * math.sin(t * 2.3) + 4 * math.sin(t * 31);
    return Amplitude(current: v, max: v);
  }

  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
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
  Section sec(String id, int bars) => Section(id: id, name: id, bars: bars)
    ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < bars * 16; s += 8) n(69 + (s ~/ 8) % 3, s, 6)]);
  return Song(id: 'ui010-vocal-verify', title: '보컬 녹음 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [sec('A', 2), sec('B', 4), sec('C', 2)]);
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
  final recorder = _QaRecorder();
  RecordPlatform.instance = recorder; // never the real microphone
  SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1); // no sound
  // the effects are rendered for real, here; autotune (the server) is passed
  // through: nothing is sent anywhere
  EditScreen.debugVocalFxRenderer =
      (songId, sectionId) => VocalFxRenderer(
        read: (path) => File(LoopStorage.resolveVocal(path)).readAsBytes(),
        process: (audio, fx) async => fx.type == 'autotune' ? audio : processVocalFx(audio, fx),
        persist: (bytes) async => (await LoopStorage.saveVocalBytes(bytes, songId, sectionId, suffix: '_fx'))!,
      );
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code; fake recorder (no microphone), silent synth',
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
    int clips() => sections().first.tracks['vocal']?.effectiveClips.length ?? 0;

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setEditTracksFolded(false);
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
      await settle(2000);
      find<Arrangement>()!.onOpenTrack!('vocal');
      await settle(1400);

      // 1. nothing recorded
      c['screen'] = elementNamed('VocalRecordSurface') != null && elementNamed('VocalSurface') == null;
      c['emptyWords'] =
          textsUnder('vocal-rec-label') == (ko ? '녹음' : 'Record') &&
          textsUnder('vocal-empty').startsWith(ko ? '녹음 버튼을 누르면 준비 박자 뒤에 시작해요' : 'Press record: it starts after the count-in');
      c['tools'] = ['vocal-view-sound', 'vocal-view-record', 'vocal-range-section', 'vocal-range-song', 'vocal-edit', 'vocal-convert', 'vocal-sound-chip', 'vocal-clear'].every(has) && !has('vocal-autotune');
      c['toolsOffBeforeATake'] = !on('vocal-edit') && !on('vocal-convert') && !on('vocal-clear') && on('vocal-range-song');
      c['toolWords'] =
          textsUnder('vocal-range-section') == (ko ? '이 섹션' : 'This section') &&
          textsUnder('vocal-range-song') == (ko ? '곡 전체' : 'Whole song') &&
          textsUnder('vocal-edit') == (ko ? '편집' : 'Edit') &&
          textsUnder('vocal-sound-chip') == (ko ? '효과 없음' : 'No effects') &&
          textsUnder('vocal-clear') == (ko ? '지우기' : 'Clear');
      c['topBarRecord'] = has('top-record');
      c['inWindow'] = inWindow('vocal-wave') && inWindow('vocal-rec') && inWindow('vocal-clear');
      final box = rectOf('vocal-wave')!;
      m['wave'] = [box.left, box.top, box.width, box.height];
      await capture('$lang-r3-empty');

      // 2. count-in, recording, the take
      await tap('vocal-rec', 500);
      c['countIn'] = has('vocal-countin') && textsUnder('vocal-rec-label') == (ko ? '취소' : 'Cancel') && elementNamed('_VocalRecordModal') == null;
      await capture('$lang-r3b-countin', wait: 100);
      c['recording'] = await waitUntil(() => has('vocal-live'));
      await capture('$lang-r4-recording', wait: 2800);
      c['recordingWords'] = textsUnder('vocal-rec-label') == (ko ? '그만' : 'Stop') && has('vocal-rec-time');
      await tap('vocal-rec', 300);
      c['take'] = await waitUntil(() => has('vocal-take')) && clips() == 1;
      c['takeWords'] = textsUnder('vocal-rec-label') == (ko ? '다시 녹음' : 'Record again');
      c['toolsOn'] = on('vocal-edit') && on('vocal-convert') && on('vocal-sound-chip') && on('vocal-clear');
      await capture('$lang-r5-take');

      // 2b. the sound side (E-2)
      VocalSoundSurface? sound() => find<VocalSoundSurface>();
      List<String> fx() => [for (final f in sections().first.tracks['vocal']!.effectiveClips.first.fx) f.type];
      Future<bool> rendered() async {
        await settle(300);
        return waitUntil(() => sound() != null && !sound()!.busy, 20000);
      }

      await tap('vocal-sound-chip', 900);
      c['soundSide'] = sound() != null && elementNamed('VocalRecordSurface') == null && find<DesktopSplitHandle>()!.folded;
      c['soundWords'] =
          textsUnder('vocal-view-sound') == (ko ? '소리' : 'Sound') &&
          textsUnder('vocal-preset-warm') == (ko ? '따뜻한 보컬' : 'Warm vocal') &&
          textsUnder('vocal-go-record') == (ko ? '녹음하러 가기' : 'Go and record') &&
          textsUnder('vocal-device') == (ko ? '장치 설정' : 'Device settings');
      c['soundParts'] = ['vocal-preset-clean', 'vocal-preset-underwater', 'vocal-autotune-off', 'vocal-autotune-strong', 'vocal-fx-add', 'vocal-fx-amount', 'vocal-preview', 'vocal-go-record'].every(inWindow);
      await capture('$lang-r1a-sound-plain');
      await tap('vocal-preset-warm', 200);
      c['presetRendered'] = await rendered() && fx().join(',') == 'tone,saturation,deess,compressor' && sound()!.presetId == 'warm';
      await tap('vocal-autotune-natural', 200);
      c['autotuneKept'] = await rendered() && fx().join(',') == 'autotune,deess,saturation' && sound()!.autotune == 'natural';
      await capture('$lang-r1-sound');
      await tap('vocal-fx-add', 800);
      c['addList'] = has('vocal-fx-add-list') && !on('vocal-fx-add-deess') && on('vocal-fx-add-gate');
      await capture('$lang-r2-add-effect');
      await tap('vocal-fx-add-gate', 200);
      c['effectAdded'] = await rendered() && fx().join(',') == 'autotune,deess,saturation,gate' && has('vocal-fx-2');
      await capture('$lang-r1b-sound-effects');
      await tap('vocal-device', 1200);
      c['deviceDialog'] = has('vocal-device-dialog') && has('vocal-device-default') && has('vocal-device-backing');
      await capture('$lang-r1c-device');
      await tap('vocal-device-close', 800);
      await tap('vocal-go-record', 900);
      c['backToRecord'] = elementNamed('VocalRecordSurface') != null && !find<DesktopSplitHandle>()!.folded;
      c['chipSaysTheSound'] = textsUnder('vocal-sound-chip') == (ko ? '효과 3개 · 오토튠' : '3 effects · Autotune');
      await capture('$lang-r5b-take-with-sound');

      // 3. the whole song
      await tap('vocal-range-song', 800);
      c['songEmpty'] = has('vocal-empty') && !on('vocal-edit') && !on('vocal-clear');
      await capture('$lang-r6a-song-empty');
      await tap('vocal-rec', 500);
      c['songRecording'] = await waitUntil(() => has('vocal-live'));
      await settle(6500);
      await capture('$lang-r6b-song-recording', wait: 100);
      await tap('vocal-rec', 300);
      c['songTake'] = await waitUntil(() => has('vocal-take')) && clips() == 1 && on('vocal-clear');
      await capture('$lang-r6-song-take');
      await tap('vocal-clear', 800);
      c['songCleared'] = has('vocal-empty');
      await tap('vocal-range-section', 800);
      c['sectionTakeStillThere'] = has('vocal-take') && clips() == 1;
      navigator!.pop();
      await settle(1200);
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
    report['recorder'] = {
      'starts': recorder.starts,
      'stops': recorder.stops,
      'filesLeft': [
        for (final f in Directory(dirs['temp']!).listSync())
          if (p.basename(f.path).startsWith('humtrack_')) p.basename(f.path),
      ],
    };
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
