// QA-only Windows verification entry point for ui-006 B ("start with a hum":
// the recording screens, the listen screen, the editor with "melody added";
// docs/specs/ui/ui-006-new-song-start.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). The microphone and the
// conversion are replaced: a recorder that writes a few bytes and reports a
// made-up input level, a silent synth, and conversion answers made in code
// (no microphone is opened, no sound is played, nothing is sent anywhere).
// Through the widgets' own callbacks (not OS mouse / keyboard input) it
// captures every screen with the real fonts at the window size (ko, en) and
// the ready / listen screens in a 960x600 box, into UI006H_ROOT/captures
// with native-verification.json. UI006H_WAIT=1 keeps the window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui006_hum_start_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/api/engine_api.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/models/models.dart' as eng;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI006H_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-006\verify-hum',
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

/// No microphone: a few bytes in the file, a level that moves like a voice.
class _QaRecorder extends RecordPlatform with MockPlatformInterfaceMixin {
  int starts = 0, stops = 0;
  String? path;
  final List<String> paths = [];
  final List<String?> devices = [];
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
    paths.add(path);
    devices.add(config.device?.id);
    File(path).writeAsBytesSync(const [82, 73, 70, 70, 10, 20, 30, 40]);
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
  Future<List<InputDevice>> listInputDevices(String id) async => const [
    InputDevice(id: 'realtek', label: '마이크 (Realtek Audio)'),
    InputDevice(id: 'usb', label: 'USB Microphone'),
  ];
  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _QaEngine extends EngineApi {
  _QaEngine() : super(baseUrl: 'http://qa.invalid');
  Future<eng.AnalyzeResponse> Function()? respond;
  int calls = 0;
  @override
  Future<eng.AnalyzeResponse> analyze(String path, eng.AnalyzeOptions options, {CancelToken? cancelToken}) {
    calls++;
    return respond!();
  }
}

eng.AnalyzeResponse _melody() {
  const notes = [(57, 0, 3), (60, 3, 2), (59, 5, 2), (57, 7, 6), (60, 14, 3), (62, 17, 3), (64, 20, 5), (62, 26, 3), (60, 29, 3)];
  return eng.AnalyzeResponse.fromJson({
    'waveform': <String, dynamic>{},
    'notes': <Map<String, dynamic>>[
      for (final (pitch, step, dur) in notes)
        <String, dynamic>{
          'pitch': pitch,
          'pitch_original': pitch,
          'step': step,
          'dur_steps': dur,
          'start': step * .16,
          'duration': dur * .16,
          'end': (step + dur) * .16,
          'confidence': .9,
        },
    ],
  });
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
  final wait = Platform.environment['UI006H_WAIT'] == '1';
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code; fake recorder (no microphone), silent synth, conversion answers made in code (no network)',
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
    // ui-028: the question was answered (headphones): the takes are heard
    LoopPrefs.instance.vocalBackingAsked.value = true;
    LoopPrefs.instance.vocalBackingOn.value = true;
    void visitNav(Element e) {
      if (e is StatefulElement && e.state is NavigatorState) navigator ??= e.state as NavigatorState;
      e.visitChildren(visitNav);
    }

    visitNav(WidgetsBinding.instance.rootElement!);
    final store = Provider.of<LoopStore>(navigator!.context, listen: false);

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

    Future<void> tap(String key, [int ms = 500]) async {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool has(String key) => rectOf(key) != null;
    bool within(String key, double w, double h) {
      final r = rectOf(key);
      return r != null && r.left >= -.5 && r.top >= -.5 && r.right <= w + .5 && r.bottom <= h + .5;
    }

    Future<bool> waitUntil(bool Function() done, [int ms = 8000]) async {
      for (var t = 0; t < ms && !done(); t += 100) {
        await settle(100);
      }
      return done();
    }

    List<Section> sections() => (((elementNamed('EditScreen')! as StatefulElement).state) as EditScreenDebug).debugSections;
    int melodyNotes() => sections().single.tracks['melody']?.pitchNotes.length ?? -1;
    int userSongs() => store.songs.where((s) => s.id.startsWith('lt')).length;

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setHumMic('', '');
      await settle(900);
      final songsBefore = userSongs();
      final recordedBefore = recorder.paths.length;

      // ── the real way in: the song list → new song → the humming card ──
      await tap(has('first-song-start') ? 'first-song-start' : 'songs-new', 900);
      await tap('new-song-hum', 2400);
      c['cardOpensReadyScreen'] = has('hum-ready') && !has('hum-countin') && elementNamed('GuidedHumPanel') == null;
      c['melodyTrackOnly'] = [for (final t in sections().single.trackMetas) t.id].join(',') == 'melody';
      c['readyWords'] =
          textsUnder('hum-ready').contains(ko ? '멜로디를 흥얼거려 주세요' : 'Hum your melody') &&
          textsUnder('hum-ready').contains(ko ? '녹음 시작' : 'Start recording') &&
          textsUnder('hum-ready').contains(ko ? '빠르기 92 BPM · 박자 소리에 맞춰 불러요' : 'Tempo 92 BPM · sing along with the click');
      c['steps'] = textsUnder('hum-steps') == (ko ? '1 녹음|2 들어 보기|3 편집기' : '1 Record|2 Listen|3 Editor') && has('hum-step-1-on');
      c['stepsAtTheRightEdge'] = (window.width - (rectOf('hum-steps')?.right ?? 0)) < 24;
      await waitUntil(() => has('hum-mic-status'), 4000);
      c['micRowDefaultName'] = textsUnder('hum-mic-pick').startsWith(ko ? '기본 마이크' : 'Default microphone');
      c['micLevelAndWords'] = has('hum-mic-level') && textsUnder('hum-mic').contains(ko ? '소리가 잘 들어와요' : 'Sound is coming in');
      c['readyInWindow'] = within('hum-start', window.width, window.height) && within('hum-mic', window.width, window.height);
      await capture('$lang-h1-ready');
      await settle(3000);
      c['nothingCountsWithoutTheButton'] = has('hum-ready') && recorder.paths.skip(recordedBefore).every((x) => x.contains('humtrack_hum_level_'));
      await tap('hum-back', 1500);
      c['backLeavesNoSong'] = elementNamed('EditScreen') == null && userSongs() == songsBefore;

      // ── the same screen with conversion answers made here ──
      final engine = _QaEngine();
      var gate = Completer<eng.AnalyzeResponse>();
      engine.respond = () => gate.future;
      navigator!.push(
        MaterialPageRoute<void>(
          builder: (_) => EditScreen(song: store.createHumStart(), humStart: true, humEngine: engine),
        ),
      );
      await settle(2400);
      // the microphone list
      await tap('hum-mic-pick', 900);
      c['micList'] = has('hum-mic-default') && has('hum-mic-0') && has('hum-mic-1');
      await capture('$lang-h1b-mic-list');
      await tap('hum-mic-1', 1500);
      c['micPicked'] = textsUnder('hum-mic-pick').startsWith('USB Microphone') && LoopPrefs.instance.humMicId.value == 'usb' && recorder.devices.last == 'usb';
      // count-in
      await tap('hum-start', 250);
      c['countIn'] = has('hum-countin') && textsUnder('hum-countin').contains(ko ? '준비 박자 · 곧 시작해요' : 'Count-in · starting soon');
      await capture('$lang-h2-countin', wait: 150);
      // recording
      c['recordingStarts'] = await waitUntil(() => has('hum-recording'));
      c['takeUsesPickedMic'] = recorder.devices.last == 'usb' && !recorder.paths.last.contains('humtrack_hum_level_');
      await capture('$lang-h3-recording', wait: 4200);
      c['recordingWords'] = textsUnder('hum-recording').contains(ko ? '녹음 중' : 'Recording') && textsUnder('hum-recording').contains('0:20');
      c['recordingInWindow'] = within('hum-done', window.width, window.height) && within('hum-cancel', window.width, window.height);
      // start over, then done
      final firstTake = recorder.paths.last;
      await tap('hum-restart', 300);
      c['startOverCountsIn'] = has('hum-countin') && !File(firstTake).existsSync();
      c['recordsAgain'] = await waitUntil(() => has('hum-recording'));
      await settle(3600);
      await tap('hum-done', 700);
      c['converting'] = has('hum-converting') && has('hum-step-2-on');
      await capture('$lang-h4-converting', wait: 300);
      // could not
      gate.completeError(StateError('offline'));
      c['failedScreen'] = await waitUntil(() => has('hum-failed'));
      c['failedWords'] =
          textsUnder('hum-failed').contains(ko ? '허밍을 노트로 바꾸지 못했어요' : 'Could not turn the hum into notes') &&
          textsUnder('hum-failed').contains(ko ? '녹음은 그대로 남아 있어서 다시 부르지 않아도 돼요.' : 'The recording is still here, so you do not have to sing again.');
      await capture('$lang-h5b-failed');
      // the same recording again
      final takes = recorder.starts;
      engine.respond = () async => _melody();
      await tap('hum-fail-retry', 600);
      c['retryConverts'] = await waitUntil(() => has('hum-review')) && recorder.starts == takes && engine.calls == 2;
      // listen
      c['reviewWords'] =
          textsUnder('hum-review').contains(ko ? '허밍이 이렇게 들려요' : 'This is how your hum sounds') &&
          textsUnder('hum-review-play-label') == (ko ? '피아노로 듣기' : 'Listen with Piano') &&
          textsUnder('hum-review-key') == (ko ? '키 A 마이너' : 'Key A Minor');
      final three = [for (final key in const ['hum-review-discard', 'hum-review-retake', 'hum-review-apply']) rectOf(key)];
      c['threeButtonsOneSize'] = three.every((r) => r != null) && {for (final r in three) '${(r!.width * 10).round()}x${(r.height * 10).round()}'}.length == 1;
      c['reviewInWindow'] = within('hum-review-apply', window.width, window.height) && within('hum-review-key', window.width, window.height) && within('hum-inst-strings', window.width, window.height);
      m['roll'] = () {
        final r = rectOf('hum-review-roll');
        return r == null ? null : [r.left, r.top, r.width, r.height];
      }();
      c['melodyConverted'] = melodyNotes() == 9;
      await capture('$lang-h5-review');
      await tap('hum-inst-acoustic', 700);
      c['chipChangesInstrument'] = textsUnder('hum-review-play-label') == (ko ? '어쿠스틱 기타로 듣기' : 'Listen with Acoustic guitar') && elementNamed('InstrumentSheet') == null;
      await tap('hum-inst-organ', 700);
      c['particle'] = textsUnder('hum-review-play-label') == (ko ? '오르간으로 듣기' : 'Listen with Organ');
      await tap('hum-review-play', 900);
      c['playing'] = textsUnder('hum-review-play-label') == (ko ? '오르간으로 듣는 중' : 'Playing with Organ');
      await capture('$lang-h5a-playing', wait: 500);
      await tap('hum-review-play', 600);
      c['stopped'] = textsUnder('hum-review-play-label') == (ko ? '오르간으로 듣기' : 'Listen with Organ');
      // don't add → keep listening
      await tap('hum-review-discard', 800);
      c['discardAsks'] = has('hum-discard') && textsUnder('hum-discard').contains(ko ? '이 녹음을 버릴까요?' : 'Discard this recording?');
      await capture('$lang-h5c-discard');
      await tap('hum-discard-stay', 800);
      c['keepListeningStays'] = !has('hum-discard') && has('hum-review');
      c['nothingSavedYet'] = userSongs() == songsBefore;
      // add this melody
      await tap('hum-review-apply', 2400);
      c['editorTakesOver'] = elementNamed('HumStartScreen') == null && elementNamed('PitchGridSurface') != null && LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewEdit;
      c['appliedLine'] = has('hum-applied') && textsUnder('hum-applied').startsWith(ko ? '멜로디를 넣었어요|실행 취소|Ctrl+Z' : 'Melody added|Undo|Ctrl+Z');
      c['melodyTrackOnlyInEditor'] = [for (final t in sections().single.trackMetas) t.id].join(',') == 'melody' && melodyNotes() == 9;
      c['savedNow'] = userSongs() == songsBefore + 1;
      await capture('$lang-h6-editor', wait: 300);
      await tap('hum-applied-undo', 900);
      c['undoTakesNotesOut'] = melodyNotes() == 0 && [for (final t in sections().single.trackMetas) t.id].join(',') == 'melody' && !has('hum-applied');
      await capture('$lang-h6b-undone');
      navigator!.pop();
      await settle(1200);
    }

    // ── 960x600: the ready, recording, "could not" and listen screens ──
    for (final lang in const ['ko', 'en']) {
      final c = <String, dynamic>{};
      checks['$lang-960x600'] = c;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setHumMic('', '');
      final engine = _QaEngine()..respond = () async => throw StateError('offline');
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
                    child: EditScreen(song: store.createHumStart(), humStart: true, humEngine: engine),
                  ),
                ),
              ),
        ),
      );
      await settle(2400);
      await waitUntil(() => has('hum-mic-status'), 4000);
      c['ready'] = within('hum-start', 960, 600) && within('hum-mic', 960, 600) && within('hum-steps', 960, 600);
      await capture('$lang-960x600-h1-ready');
      await tap('hum-start', 300);
      c['recording'] = await waitUntil(() => has('hum-recording')) && within('hum-done', 960, 600) && within('hum-cancel', 960, 600);
      await capture('$lang-960x600-h3-recording', wait: 2500);
      await tap('hum-done', 600);
      c['failed'] = await waitUntil(() => has('hum-failed')) && within('hum-fail-retry', 960, 600) && within('hum-fail-discard', 960, 600);
      await capture('$lang-960x600-h5b-failed');
      engine.respond = () async => _melody();
      await tap('hum-fail-retry', 600);
      c['review'] =
          await waitUntil(() => has('hum-review')) &&
          within('hum-review-apply', 960, 600) &&
          within('hum-review-discard', 960, 600) &&
          within('hum-review-key', 960, 600) &&
          within('hum-inst-strings', 960, 600);
      await capture('$lang-960x600-h5-review');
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
  if (wait) {
    debugPrint('[ui006h-verify] automatic part done (passed=${report['passed']}); close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
