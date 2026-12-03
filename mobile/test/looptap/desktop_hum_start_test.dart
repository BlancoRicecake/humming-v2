// ui-006 B (docs/specs/ui/ui-006-new-song-start.md): "start with a hum" on
// desktop. Three steps on the whole screen: record (ready, count-in,
// recording, converting, "could not"), listen (the melody, instrument chips,
// the key), then the editor on the grid with "melody added · undo".
// Nothing is saved before "add this melody".
//
// The real screens and the real editor, with a file-backed fake recorder and
// a fake conversion engine: no microphone, no network.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/api/engine_api.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/guided_hum_panel.dart';
import 'package:humming/looptap/widgets/hum_start_screen.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/models/models.dart' as eng;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/offline_fonts.dart';

class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({
    required String assetPath,
    int bank = 0,
    int program = 0,
  }) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static const bytes = [82, 73, 70, 70, 10, 20, 30, 40];
  int starts = 0;
  int stops = 0;
  String? path;
  bool permission = true;
  double level = -20;
  List<InputDevice> inputs = const [
    InputDevice(id: 'usb', label: 'USB Mic'),
    InputDevice(id: 'built', label: 'Built-in'),
  ];
  final List<RecordConfig> configs = [];
  final List<String> paths = [];

  /// Takes only (not the ready screen's level-only recordings).
  List<String> get takes => [
    for (final p in paths)
      if (!p.contains('humtrack_hum_level_')) p,
  ];

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async =>
      permission;
  @override
  Future<bool> isEncoderSupported(String id, AudioEncoder encoder) async =>
      true;
  @override
  Future<void> start(
    String id,
    RecordConfig config, {
    required String path,
  }) async {
    starts++;
    this.path = path;
    configs.add(config);
    paths.add(path);
    File(path).writeAsBytesSync(bytes);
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
  Future<Amplitude> getAmplitude(String id) async =>
      Amplitude(current: level, max: level);
  @override
  Future<List<InputDevice>> listInputDevices(String id) async => inputs;
  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _Store extends LoopStore {
  final List<Song> saved = [];
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
  @override
  List<Song> get songs => [Song(id: 'mine', title: 'Mine'), ...saved];
  @override
  Future<void> upsert(Song song) async {
    saved
      ..removeWhere((s) => s.id == song.id)
      ..add(Song.fromJson(song.toJson()));
  }

  @override
  Future<void> sweepVocals() async {}
}

class _Engine extends EngineApi {
  _Engine() : super(baseUrl: 'http://test.invalid');
  Future<eng.AnalyzeResponse> Function(eng.AnalyzeOptions)? respond;
  int calls = 0;
  final List<String> files = [];
  @override
  Future<eng.AnalyzeResponse> analyze(
    String path,
    eng.AnalyzeOptions options, {
    CancelToken? cancelToken,
  }) {
    calls++;
    files.add(path);
    return respond!(options);
  }
}

eng.AnalyzeResponse _melody(List<int> pitches) => eng.AnalyzeResponse.fromJson({
  'waveform': <String, dynamic>{},
  'notes': <Map<String, dynamic>>[
    for (final (i, pitch) in pitches.indexed)
      <String, dynamic>{
        'pitch': pitch,
        'pitch_original': pitch,
        'step': i * 4,
        'dur_steps': 4,
        'start': i * .5,
        'duration': .5,
        'end': i * .5 + .5,
        'confidence': .9,
      },
  ],
});

void main() {
  late Directory root;
  late RecordPlatform originalRecord;
  late PathProviderPlatform originalPaths;
  late _Recorder recorder;
  late _Store store;
  final errors = <String>[];
  final channels = <String>[
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_hum_start_ui_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    store = _Store();
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.humMicId.value = '';
    LoopPrefs.instance.humMicLabel.value = '';
    // ui-028: "how are you listening?" was answered (headphones): a hum
    // take is heard, as before
    LoopPrefs.instance.vocalBackingAsked.value = true;
    LoopPrefs.instance.vocalBackingOn.value = true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'xyz.luan/audioplayers' && call.method == 'create') {
          final name =
              'xyz.luan/audioplayers/events/${(call.arguments as Map)['playerId']}';
          messenger.setMockMethodCallHandler(
            MethodChannel(name),
            (_) async => null,
          );
        }
        return null;
      });
    }
    await AudioPlayer.global.ensureInitialized();
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    RecordPlatform.instance = originalRecord;
    PathProviderPlatform.instance = originalPaths;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.humMicId.value = '';
    LoopPrefs.instance.humMicLabel.value = '';
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = null;
    SongsScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// Real file work (the take's copy, the saved microphone) only moves
  /// inside runAsync. Half a second of the test clock passes too.
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> disposeUi(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settleIo(tester);
  }

  Song humSong() => Song(
    id: 'hum1',
    title: 'Untitled loop 1',
    key: 'C',
    scale: 'chromatic',
    bpm: 120,
    sections: [
      Section(
        id: 'A',
        name: 'A',
        bars: 1,
        removedBaseTracks: {
          for (final t in kTracks)
            if (t.id != 'melody') t.id,
        },
      ),
    ],
  );

  /// A page with one button; the button opens the hum start. Leaving the
  /// flow comes back to this page.
  Future<void> open(
    WidgetTester tester,
    _Engine engine, {
    String locale = 'ko',
    Size size = const Size(1280, 720),
    bool desktop = true,
  }) async {
    addTearDown(() => disposeUi(tester));
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final song = humSong();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed:
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder:
                                (_) => EditScreen(
                                  song: song,
                                  humStart: true,
                                  humEngine: engine,
                                ),
                          ),
                        ),
                    child: const Text('go'),
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  HumStartScreen screen(WidgetTester tester) =>
      tester.widget<HumStartScreen>(find.byType(HumStartScreen));
  List<Section> sections(WidgetTester tester) =>
      (tester.state(find.byType(EditScreen)) as EditScreenDebug).debugSections;
  List<int> melody(WidgetTester tester) => [
    for (final n in sections(tester).single.tracks['melody']!.pitchNotes) n.midi,
  ];

  Future<void> start(WidgetTester tester) async {
    await tester.tap(k('hum-start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// The four count-in beats (120 BPM), then the recorder starts.
  Future<void> countIn(WidgetTester tester) async {
    expect(k('hum-countin'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await settleIo(tester);
    expect(k('hum-recording'), findsOneWidget);
  }

  Future<void> waitFor(WidgetTester tester, String key) async {
    for (var i = 0; i < 100 && k(key).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k(key), findsOneWidget);
  }

  /// Ready screen → the listen screen, with a successful conversion.
  Future<void> recordToReview(WidgetTester tester) async {
    await start(tester);
    await countIn(tester);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitFor(tester, 'hum-review');
  }

  test('"로 / 으로" after the instrument name', () {
    expect(koWithRo('피아노'), '피아노로');
    expect(koWithRo('어쿠스틱 기타'), '어쿠스틱 기타로');
    expect(koWithRo('신스'), '신스로');
    expect(koWithRo('오르간'), '오르간으로');
    expect(koWithRo('스트링'), '스트링으로');
    expect(koWithRo('Piano 1'), 'Piano 1로');
  });

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: every screen fits, from "ready" to the editor', (tester) async {
        final ko = locale == 'ko';
        final engine = _Engine()..respond = (_) async => throw StateError('offline');
        await open(tester, engine, locale: locale, size: size);
        // B.1 ready: nothing counts yet
        expect(k('hum-ready'), findsOneWidget);
        expect(find.text(ko ? '허밍으로 시작' : 'Start with a hum'), findsOneWidget);
        expect(find.text(ko ? '멜로디를 흥얼거려 주세요' : 'Hum your melody'), findsOneWidget);
        expect(find.text(ko ? '최대 20초까지 녹음돼요' : 'Up to 20 seconds are recorded'), findsOneWidget);
        expect(find.text(ko ? '빠르기 120 BPM · 박자 소리에 맞춰 불러요' : 'Tempo 120 BPM · sing along with the click'), findsOneWidget);
        expect(k('hum-step-1-on'), findsOneWidget);
        expect(k('hum-step-2'), findsOneWidget);
        expect(k('hum-countin'), findsNothing);
        expect(recorder.takes, isEmpty);
        await tester.pump(const Duration(seconds: 3));
        expect(k('hum-ready'), findsOneWidget, reason: 'the count-in waits for the button');
        // B.2 count-in
        await start(tester);
        expect(tester.widget<Text>(k('hum-countin-number')).data, '4');
        expect(find.text(ko ? '준비 박자 · 곧 시작해요' : 'Count-in · starting soon'), findsOneWidget);
        // B.3 recording
        await countIn(tester);
        expect(find.text(ko ? '녹음 중' : 'Recording'), findsOneWidget);
        expect(find.text(ko ? '처음부터 다시' : 'Start over'), findsOneWidget);
        expect(find.text('0:20'), findsOneWidget);
        expect(recorder.takes, hasLength(1));
        // B.5 could not convert
        await tester.tap(k('hum-done'));
        await tester.pump();
        await waitFor(tester, 'hum-failed');
        expect(find.text(ko ? '허밍을 노트로 바꾸지 못했어요' : 'Could not turn the hum into notes'), findsOneWidget);
        expect(find.text(ko ? '녹음은 그대로 남아 있어서 다시 부르지 않아도 돼요.' : 'The recording is still here, so you do not have to sing again.'), findsOneWidget);
        expect(k('hum-step-2-on'), findsOneWidget);
        // the same recording, converted again
        engine.respond = (_) async => _melody([60, 62, 64]);
        await tester.tap(k('hum-fail-retry'));
        await tester.pump();
        await waitFor(tester, 'hum-review');
        expect(engine.calls, 2);
        expect(engine.files[1], engine.files[0], reason: 'the same file');
        expect(recorder.takes, hasLength(1), reason: 'nothing was recorded again');
        // B.6 listen
        expect(find.text(ko ? '허밍이 이렇게 들려요' : 'This is how your hum sounds'), findsOneWidget);
        expect(tester.widget<Text>(k('hum-review-play-label')).data, ko ? '피아노로 듣기' : 'Listen with Piano');
        expect(find.text(ko ? '키 C 크로매틱' : 'Key C Chromatic'), findsOneWidget);
        expect(find.text(ko ? '이 멜로디 넣기' : 'Add this melody'), findsOneWidget);
        expect(screen(tester).notes.map((n) => n.midi), [60, 62, 64]);
        final buttons = [for (final key in const ['hum-review-discard', 'hum-review-retake', 'hum-review-apply']) tester.getSize(k(key))];
        expect(buttons.map((s) => s.width.round()).toSet(), hasLength(1), reason: 'three buttons of the same size');
        // B.7 the editor
        await tester.tap(k('hum-review-apply'));
        await tester.pump();
        await settleIo(tester);
        expect(find.byType(HumStartScreen), findsNothing);
        expect(k('hum-applied'), findsOneWidget);
        expect(find.text(ko ? '멜로디를 넣었어요' : 'Melody added'), findsOneWidget);
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('the microphone row: the level, "sound is coming in" / "no sound", and another microphone', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    expect(tester.widget<Text>(k('hum-mic-name')).data, '기본 마이크');
    expect(k('hum-mic-level'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<Text>(k('hum-mic-status')).data, '소리가 잘 들어와요');
    expect(recorder.configs.single.device, isNull, reason: 'the system default');
    // three quiet seconds
    recorder.level = -80;
    await tester.pump(const Duration(milliseconds: 3600));
    expect(tester.widget<Text>(k('hum-mic-status')).data, '소리가 들어오지 않아요');
    // another microphone: saved, and the meter moves to it
    await tester.tap(k('hum-mic-pick'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(k('hum-mic-default'), findsOneWidget);
    expect(find.text('Built-in'), findsOneWidget);
    await tester.tap(k('hum-mic-0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
    expect(LoopPrefs.instance.humMicId.value, 'usb');
    expect(tester.widget<Text>(k('hum-mic-name')).data, 'USB Mic');
    expect(recorder.configs.last.device?.id, 'usb');
    expect(recorder.paths.last, contains('humtrack_hum_level_'));
    // the level-only recordings are thrown away, the take uses that microphone
    recorder.level = -20;
    await start(tester);
    await countIn(tester);
    expect(recorder.takes, hasLength(1));
    expect(recorder.configs.last.device?.id, 'usb');
    for (final p in recorder.paths) {
      if (p.contains('humtrack_hum_level_')) {
        expect(File(p).existsSync(), isFalse, reason: 'no level file is kept');
      }
    }
    await disposeUi(tester);
    expect(errors, isEmpty);
  });

  uiTest('a saved microphone that is gone = the system default', (tester) async {
    LoopPrefs.instance.humMicId.value = 'unplugged';
    LoopPrefs.instance.humMicLabel.value = 'Old mic';
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    expect(tester.widget<Text>(k('hum-mic-name')).data, '기본 마이크');
    await start(tester);
    await countIn(tester);
    expect(recorder.configs.last.device, isNull);
    await disposeUi(tester);
  });

  uiTest('"cancel" goes back to the ready screen; "start over" counts in again', (tester) async {
    final gate = Completer<eng.AnalyzeResponse>();
    final engine = _Engine()..respond = (_) => gate.future;
    await open(tester, engine);
    // count-in → cancel
    await start(tester);
    expect(k('hum-countin'), findsOneWidget);
    await tester.tap(k('hum-cancel'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    expect(recorder.takes, isEmpty);
    await tester.pump(const Duration(seconds: 3));
    expect(recorder.takes, isEmpty, reason: 'the cancelled count-in never starts a take');
    // recording → start over
    await start(tester);
    await countIn(tester);
    final first = recorder.takes.single;
    expect(File(first).existsSync(), isTrue);
    await tester.tap(k('hum-restart'));
    await tester.pump();
    expect(k('hum-countin'), findsOneWidget);
    expect(tester.widget<Text>(k('hum-countin-number')).data, '4');
    await settleIo(tester);
    expect(File(first).existsSync(), isFalse, reason: 'the first take is thrown away');
    await tester.pump(const Duration(milliseconds: 1600));
    await settleIo(tester);
    expect(k('hum-recording'), findsOneWidget);
    expect(recorder.takes, hasLength(2));
    // recording → Esc
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    expect(File(recorder.takes.last).existsSync(), isFalse);
    // converting → cancel
    await start(tester);
    await countIn(tester);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-converting'), findsOneWidget);
    expect(find.text('노트로 바꾸는 중이에요'), findsOneWidget);
    expect(k('hum-step-2-on'), findsOneWidget);
    await tester.tap(k('hum-cancel'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    // the answer comes after all: it is not put in
    gate.complete(_melody([72]));
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    expect(melody(tester), isEmpty);
    expect(File(recorder.takes.last).existsSync(), isFalse);
    expect(store.saved, isEmpty);
    expect(errors, isEmpty);
  });

  uiTest('keys: Space starts, Enter finishes, Space plays the melody', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60, 62]);
    await open(tester, engine);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await countIn(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(k('hum-recording'), findsOneWidget, reason: 'Space does not end a take');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await waitFor(tester, 'hum-review');
    expect(screen(tester).playing, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(screen(tester).playing, isTrue);
    expect(tester.widget<Text>(k('hum-review-play-label')).data, '피아노로 듣는 중');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(screen(tester).playing, isFalse);
    expect(errors, isEmpty);
  });

  uiTest('listen: a chip changes the instrument without a window; nothing is saved', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60, 62]);
    await open(tester, engine);
    await recordToReview(tester);
    expect(screen(tester).program, 0);
    expect(screen(tester).hasTake, isTrue, reason: 'the hummed take can be heard');
    expect(k('hum-review-take'), findsOneWidget);
    final routes = <Route<dynamic>>[];
    Navigator.of(tester.element(find.byType(HumStartScreen))).popUntil((r) {
      routes.add(r);
      return true;
    });
    await tester.tap(k('hum-inst-organ'));
    await tester.pump();
    expect(screen(tester).program, 16);
    expect(tester.widget<Text>(k('hum-review-play-label')).data, '오르간으로 듣기');
    expect(ModalRoute.of(tester.element(find.byType(HumStartScreen)))!.isCurrent, isTrue, reason: 'no sheet was opened');
    await tester.tap(k('hum-inst-strings'));
    await tester.pump();
    expect(screen(tester).program, 48);
    // the key: the key window of the guided start (a pick moves the melody)
    await tester.tap(k('hum-review-key'));
    await tester.pumpAndSettle();
    expect(ModalRoute.of(tester.element(find.byType(HumStartScreen)))!.isCurrent, isFalse);
    Navigator.of(tester.element(find.byType(HumStartScreen))).pop();
    await tester.pumpAndSettle();
    // an autosave tick passes: no song
    await tester.pump(const Duration(seconds: 13));
    await settleIo(tester);
    expect(store.saved, isEmpty);
    // Ctrl+S and Ctrl+Z do nothing here
    final commands = tester.widget<DesktopCommands>(find.byType(DesktopCommands));
    commands.save();
    commands.undo();
    await tester.pump();
    await settleIo(tester);
    expect(store.saved, isEmpty);
    expect(melody(tester), [60, 62]);
    expect(errors, isEmpty);
  });

  uiTest('"don\'t add": asks first; "keep listening" stays, "discard and leave" makes no song', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    await recordToReview(tester);
    await tester.tap(k('hum-review-discard'));
    await tester.pumpAndSettle();
    expect(k('hum-discard'), findsOneWidget);
    expect(find.text('이 녹음을 버릴까요?'), findsOneWidget);
    expect(find.text('버리면 곡이 만들어지지 않고 곡 목록으로 돌아가요.'), findsOneWidget);
    await tester.tap(k('hum-discard-stay'));
    await tester.pumpAndSettle();
    expect(k('hum-discard'), findsNothing);
    expect(k('hum-review'), findsOneWidget);
    // ← asks the same
    await tester.tap(k('hum-back'));
    await tester.pumpAndSettle();
    expect(k('hum-discard'), findsOneWidget);
    await tester.tap(k('hum-discard-leave'));
    await tester.pumpAndSettle();
    await settleIo(tester);
    expect(find.byType(EditScreen), findsNothing);
    expect(find.text('go'), findsOneWidget);
    expect(store.saved, isEmpty);
    expect(root.listSync().whereType<File>().where((f) => f.path.contains('humtrack_')), isEmpty, reason: 'no recording is left behind');
    expect(errors, isEmpty);
  });

  uiTest('← on the first ready screen leaves at once (nothing to lose)', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    await tester.tap(k('hum-back'));
    await tester.pump();
    await settleIo(tester);
    await tester.pumpAndSettle();
    expect(k('hum-discard'), findsNothing);
    expect(find.byType(EditScreen), findsNothing);
    expect(store.saved, isEmpty);
  });

  uiTest('recording again keeps the melody until a new one is converted', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    await recordToReview(tester);
    expect(melody(tester), [60]);
    // "record again" → the ready screen; ← comes back to the melody
    await tester.tap(k('hum-review-retake'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    await tester.tap(k('hum-back'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-review'), findsOneWidget);
    expect(melody(tester), [60]);
    // again, and the conversion fails: the melody is still there
    engine.respond = (_) async => throw StateError('offline');
    await tester.tap(k('hum-review-retake'));
    await tester.pump();
    await settleIo(tester);
    await start(tester);
    await countIn(tester);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitFor(tester, 'hum-failed');
    expect(melody(tester), [60]);
    // "record again" on that screen, then "cancel" during the count-in
    await tester.tap(k('hum-fail-retake'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    await start(tester);
    await tester.tap(k('hum-cancel'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-review'), findsOneWidget, reason: 'cancel of a retake goes back to the melody');
    expect(melody(tester), [60]);
    // a new take that converts replaces it
    engine.respond = (_) async => _melody([62, 64]);
    await tester.tap(k('hum-review-retake'));
    await tester.pump();
    await settleIo(tester);
    await recordToReview(tester);
    expect(melody(tester), [62, 64]);
    expect(store.saved, isEmpty);
    expect(errors, isEmpty);
  });

  uiTest('"add this melody": the melody track only, on the grid; one undo takes the notes out', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60, 64]);
    await open(tester, engine);
    await recordToReview(tester);
    // tried on the listen screen: not history afterwards
    await tester.tap(k('hum-inst-synth'));
    await tester.pump();
    await tester.tap(k('hum-review-apply'));
    await tester.pump();
    await settleIo(tester);
    expect(find.byType(HumStartScreen), findsNothing);
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit);
    expect(find.byType(PitchGridSurface), findsOneWidget, reason: 'the grid, with the notes');
    expect([for (final t in sections(tester).single.trackMetas) t.id], ['melody']);
    expect(melody(tester), [60, 64]);
    expect(k('hum-applied'), findsOneWidget);
    expect(find.text('실행 취소'), findsWidgets);
    // saved now
    expect(store.saved.single.id, 'hum1');
    expect(store.saved.single.sections.single.tracks['melody']!.pitchNotes, hasLength(2));
    expect(store.saved.single.instruments['melody'], 81);
    // Ctrl+Z: the notes go, the track stays, the instrument stays
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(melody(tester), isEmpty);
    expect([for (final t in sections(tester).single.trackMetas) t.id], ['melody']);
    expect(k('hum-applied'), findsNothing);
    // nothing older to take back
    final commands = tester.widget<DesktopCommands>(find.byType(DesktopCommands));
    commands.undo();
    await tester.pump();
    expect(melody(tester), isEmpty);
    // redo brings them back
    commands.redo();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(melody(tester), [60, 64]);
    expect(errors, isEmpty);
  });

  uiTest('the "melody added" line: its button takes the notes out; it goes away by itself', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    await recordToReview(tester);
    await tester.tap(k('hum-review-apply'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-applied'), findsOneWidget);
    await tester.tap(k('hum-applied-undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(melody(tester), isEmpty);
    expect(k('hum-applied'), findsNothing);
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).redo();
    await tester.pump();
    expect(melody(tester), [60]);
  });

  uiTest('the "melody added" line goes away after a few seconds', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    await recordToReview(tester);
    await tester.tap(k('hum-review-apply'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-applied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(k('hum-applied'), findsNothing);
    expect(melody(tester), [60]);
  });

  uiTest('no microphone permission: says so, with "open settings" and "try again"', (tester) async {
    recorder.permission = false;
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine);
    expect(k('hum-ready'), findsOneWidget);
    expect(k('hum-mic-level'), findsNothing, reason: 'no meter without the microphone');
    await start(tester);
    await settleIo(tester);
    expect(k('hum-error'), findsOneWidget);
    expect(find.text('마이크 권한이 필요해요'), findsOneWidget);
    expect(k('hum-error-settings'), findsOneWidget);
    recorder.permission = true;
    await tester.tap(k('hum-error-retry'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    expect(k('hum-mic-level'), findsOneWidget);
    // "leave" on that screen leaves the flow
    recorder.permission = false;
    await start(tester);
    await settleIo(tester);
    await tester.tap(k('hum-error-leave'));
    await tester.pump();
    await settleIo(tester);
    await tester.pumpAndSettle();
    expect(find.byType(EditScreen), findsNothing);
    expect(errors, isEmpty);
  });

  // (ui-024 E: a phone has this screen too, in its own look:
  // test/looptap/phone_hum_start_test.dart)
  uiTest('phone / tablet: the same screen in the phone\'s look (not the old guide)', (tester) async {
    final engine = _Engine()..respond = (_) async => _melody([60]);
    await open(tester, engine, desktop: false, size: const Size(800, 1200));
    expect(find.byType(HumStartScreen), findsOneWidget);
    expect(screen(tester).phone, isTrue);
    expect(find.byType(GuidedHumPanel), findsNothing);
  });

  uiTest('the new song window\'s humming card opens the hum start with the melody track only', (tester) async {
    SongsScreen.debugDesktopOverride = true;
    EditScreen.debugDesktopOverride = true;
    addTearDown(() => disposeUi(tester));
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(k('songs-new'));
    await tester.pumpAndSettle();
    await tester.tap(k('new-song-hum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
    final editor = tester.widget<EditScreen>(find.byType(EditScreen));
    expect(editor.humStart, isTrue);
    expect(editor.guidedStart, isFalse);
    expect(editor.guidedEntrySource, 'new_song');
    expect([for (final t in editor.song.sections.single.trackMetas) t.id], ['melody']);
    expect(find.byType(HumStartScreen), findsOneWidget);
    expect(k('hum-ready'), findsOneWidget);
    expect(store.saved, isEmpty);
  });
}
