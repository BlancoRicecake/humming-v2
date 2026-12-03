// ui-030 A (docs/specs/ui/ui-030-phone-small-sheets.md, PWO-10): the hum
// window inside the phone's editor. The small frame; a "ready" step before
// the count-in; through the speaker nothing sounds and the window's border
// shows the beat, with a headset the click and the section are heard; the
// take ends by itself after the section's length or on "I'm done".
//
// The real editor on a landscape phone screen, a recorder that writes a
// few bytes, an engine that answers with notes made here. The numbers in
// the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/api/engine_api.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/beat_flash.dart';
import 'package:humming/models/models.dart' as eng;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/desktop_view.dart';
import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneSmall;
import '../support/phone_sheets.dart' show collectOverflows, phoneSheetRect;
import '../support/vocal_take.dart' show ClickMidi;

class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static const bytes = [82, 73, 70, 70, 10, 20, 30, 40];
  int starts = 0, stops = 0;
  String? path;
  final List<String> paths = [];

  /// Takes only (not the ready step's level-only recordings).
  List<String> get takes => [
    for (final p in paths)
      if (!p.contains('humtrack_hum_level_')) p,
  ];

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
  Future<Amplitude> getAmplitude(String id) async => Amplitude(current: -20, max: -20);
  @override
  Future<List<InputDevice>> listInputDevices(String id) async => const [];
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
  Song? saved;
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
  @override
  List<Song> get songs => const [];
  @override
  Future<void> upsert(Song song) async => saved = Song.fromJson(song.toJson());
  @override
  Future<void> sweepVocals() async {}
}

class _Engine extends EngineApi {
  _Engine() : super(baseUrl: 'http://test.invalid');
  Future<eng.AnalyzeResponse> Function(eng.AnalyzeOptions)? respond;
  int calls = 0;
  @override
  Future<eng.AnalyzeResponse> analyze(String path, eng.AnalyzeOptions options, {CancelToken? cancelToken}) {
    calls++;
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
  late ClickMidi midi;
  // what the device says: 'wired', 'bluetooth', null (no headset)
  String? headset;
  final overflows = <String>[];
  const channels = [
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    midi = ClickMidi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_phone_hum_window_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    store = _Store();
    headset = null;
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = false;
    EditScreen.debugForgetPhoneViews();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'humming/audio' && (call.method == 'headsetRoute' || call.method == 'hasHeadset')) {
          return call.method == 'hasHeadset' ? headset != null : headset;
        }
        if (channel == 'xyz.luan/audioplayers' && call.method == 'create') {
          final name = 'xyz.luan/audioplayers/events/${(call.arguments as Map)['playerId']}';
          messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
        }
        return null;
      });
    }
    await AudioPlayer.global.ensureInitialized();
    overflows.clear();
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    RecordPlatform.instance = originalRecord;
    PathProviderPlatform.instance = originalPaths;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// Real file work only moves inside runAsync. Half a second of the test
  /// clock passes too.
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// One bar at 120 BPM: melody, bass and drums.
  Song song() => Song(
    id: 'hw',
    title: 'Phone song',
    key: 'C',
    scale: 'major',
    bpm: 120,
    sections: [
      Section(
        id: 'A',
        name: 'A',
        bars: 1,
        removedBaseTracks: {
          for (final t in Section(id: 'x', name: 'x').trackMetas)
            if (!const ['melody', 'bass', 'drums'].contains(t.id)) t.id,
        },
      ),
    ],
  );

  _Engine notes([List<int> pitches = const [60, 62, 64]]) => _Engine()..respond = (_) async => _melody(pitches);

  /// The editor on the edit view of [track], then its hum window.
  Future<void> open(
    WidgetTester tester,
    _Engine engine, {
    String track = 'melody',
    String locale = 'ko',
    Size size = kPhone,
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
    double textScale = 1,
  }) async {
    collectOverflows(overflows);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await settleIo(tester);
    });
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: insets,
                  viewPadding: insets,
                  textScaler: TextScaler.linear(textScale),
                ),
                child: child!,
              ),
          home: EditScreen(song: song(), humEngine: engine),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await phoneEditTrack(tester, track);
    await tester.tap(k('phone-hum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(k('hum-start'));
    await tester.pump();
    await settleIo(tester); // the device is asked how the singer listens
  }

  /// The count-in beats that are left (120 BPM), then the recorder starts.
  Future<void> countIn(WidgetTester tester) async {
    expect(k('hum-countin'), findsOneWidget);
    for (var i = 0; i < 4 && k('hum-recording').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    expect(k('hum-recording'), findsOneWidget);
  }

  Future<void> waitGone(WidgetTester tester, String key) async {
    for (var i = 0; i < 100 && k(key).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k(key), findsNothing);
  }

  List<PitchNote> melodyOf(WidgetTester tester) =>
      (tester.state(find.byType(EditScreen)) as EditScreenDebug).debugSections.single.tracks['melody']!.pitchNotes;

  testWidgets('3. the hum button opens the small window on a "ready" step: no count-in yet; the title, the section, "start recording"', (tester) async {
    await open(tester, notes());
    expect(k('hum-window'), findsOneWidget);
    expect(k('hum-ready'), findsOneWidget);
    expect(k('hum-countin'), findsNothing);
    expect(recorder.takes, isEmpty, reason: 'nothing is recorded before "start"');
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '허밍 · 멜로디');
    expect(tester.widget<Text>(k('phone-sheet-sub')).data, '섹션 A · 1마디 · 120 BPM');
    expect(find.text('녹음 시작'), findsOneWidget);
    expect(k('hum-mic'), findsOneWidget);
    expect(tester.getSize(k('hum-start')).height, greaterThanOrEqualTo(44));
    // 10. the old names are gone
    expect(find.textContaining('to MIDI'), findsNothing);
    expect(find.textContaining('Melody'), findsNothing);
    // the small frame: not the whole screen, in the middle
    final rect = phoneSheetRect(tester);
    expect(rect.width, lessThanOrEqualTo(560));
    expect(rect.height, lessThan(300));
    expect((rect.center.dx - 422).abs(), lessThan(1));
    // waiting does not start anything
    await tester.pump(const Duration(seconds: 3));
    expect(k('hum-ready'), findsOneWidget);
    expect(midi.clicks, 0);
    expect(overflows, isEmpty);
  });

  testWidgets('4, 5. through the speaker: four count-in beats without a sound, the border shows the beat, then the take', (tester) async {
    await open(tester, notes());
    expect(tester.widget<Text>(k('hum-how')).data, contains('화면 깜빡임'));
    midi.notes.clear(); // (the notes that warm the sounds up when the editor opens)
    await start(tester);
    expect(k('hum-countin'), findsOneWidget);
    expect(tester.widget<Text>(k('hum-countin-number')).data, isIn(['4', '3']));
    expect(find.byType(BeatFlash), findsOneWidget);
    await countIn(tester);
    expect(recorder.takes, hasLength(1));
    expect(midi.clicks, 0, reason: 'no click through the speaker');
    expect(midi.notes, isEmpty, reason: 'the section does not play along');
    expect(find.byType(BeatFlash), findsOneWidget);
    expect(find.byType(BeatCount), findsOneWidget);
    expect(find.textContaining('녹음 중'), findsOneWidget);
    expect(overflows, isEmpty);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitGone(tester, 'hum-window');
  });

  testWidgets('5. with a headset: the click is heard and the border stays as it is', (tester) async {
    headset = 'wired';
    await open(tester, notes());
    expect(tester.widget<Text>(k('hum-how')).data, contains('박자 소리'));
    await start(tester);
    await countIn(tester);
    expect(midi.clicks, greaterThan(0));
    expect(find.byType(BeatFlash), findsNothing);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitGone(tester, 'hum-window');
  });

  testWidgets('5. the headset is looked at again while the window waits: the line follows', (tester) async {
    await open(tester, notes());
    expect(tester.widget<Text>(k('hum-how')).data, contains('화면 깜빡임'));
    headset = 'bluetooth';
    await tester.pump(const Duration(seconds: 3));
    await settleIo(tester);
    expect(tester.widget<Text>(k('hum-how')).data, contains('박자 소리'));
  });

  testWidgets('6, 7. the take ends by itself after the length of the section; the notes go on the track and the window closes', (tester) async {
    final engine = notes([60, 64, 67]);
    await open(tester, engine);
    await start(tester);
    await countIn(tester);
    // one bar at 120 BPM is two seconds
    for (var i = 0; i < 8 && k('hum-recording').evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    await waitGone(tester, 'hum-window');
    expect(engine.calls, 1);
    expect(melodyOf(tester).map((n) => n.midi), [60, 64, 67]);
  });

  testWidgets('6. "done" ends the take early', (tester) async {
    final engine = notes();
    await open(tester, engine);
    await start(tester);
    await countIn(tester);
    expect(tester.getSize(k('hum-done')).height, greaterThanOrEqualTo(44));
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitGone(tester, 'hum-window');
    expect(engine.calls, 1);
    expect(melodyOf(tester), hasLength(3));
  });

  testWidgets('7. a conversion that fails says so in the window: try again with the same take, or record again', (tester) async {
    var fail = true;
    final engine = _Engine();
    engine.respond = (_) async => fail ? throw StateError('offline') : _melody(const [60, 62]);
    await open(tester, engine);
    await start(tester);
    await countIn(tester);
    await tester.tap(k('hum-done'));
    await tester.pump();
    for (var i = 0; i < 60 && k('hum-failed').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k('hum-failed'), findsOneWidget);
    expect(k('hum-fail-retry'), findsOneWidget);
    expect(k('hum-fail-retake'), findsOneWidget);
    expect(melodyOf(tester), isEmpty);
    expect(overflows, isEmpty);
    fail = false;
    await tester.tap(k('hum-fail-retry'));
    await tester.pump();
    await waitGone(tester, 'hum-window');
    expect(engine.calls, 2);
    expect(melodyOf(tester), hasLength(2));
  });

  testWidgets('8. closed on the ready step, in the count-in or in the take: nothing goes on the track', (tester) async {
    final engine = notes();
    // the ready step: the close button
    await open(tester, engine);
    await tester.tap(k('phone-sheet-close'));
    await tester.pump();
    await waitGone(tester, 'hum-window');
    // the count-in: "cancel" goes back to ready, "back" closes
    await tester.tap(k('phone-hum'));
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
    await start(tester);
    await tester.tap(k('hum-cancel'));
    await tester.pump();
    await settleIo(tester);
    expect(k('hum-ready'), findsOneWidget);
    await start(tester);
    await countIn(tester);
    // the take: a press outside gives it up
    await tester.tapAt(const Offset(12, 380));
    await tester.pump();
    await waitGone(tester, 'hum-window');
    expect(engine.calls, 0);
    expect(melodyOf(tester), isEmpty);
    await settleIo(tester);
    // (the take's file is gone)
    expect(recorder.takes.where((p) => File(p).existsSync()), isEmpty);
  });

  testWidgets('9. a drum track: "add by beatbox", and which three sounds are understood', (tester) async {
    await open(tester, notes(), track: 'drums');
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '비트박스로 넣기');
    expect(k('hum-beatbox-hint'), findsOneWidget);
    for (final sound in ['킥', '스네어', '하이햇']) {
      expect(find.textContaining(sound), findsWidgets, reason: sound);
    }
    expect(overflows, isEmpty);
  });

  // The sweep's G (docs/work-orders/phone-sweep.md): wide words at 1.3 on a
  // small phone overflowed the microphone row.
  testWidgets('large English text on a small phone: the microphone row does not overflow, the level keeps its room', (
    tester,
  ) async {
    await open(tester, notes(), size: kPhoneSmall, insets: kPhoneInsets, locale: 'en', textScale: 1.3);
    final row = tester.getRect(k('hum-mic'));
    expect(tester.getRect(k('hum-mic-status')).right, lessThanOrEqualTo(row.right - 11.5));
    expect(tester.getSize(k('hum-mic-level')).width, greaterThan(24));
    expect(overflows, isEmpty);
  });

  testWidgets('the usual size: the words of the microphone row are not scaled', (tester) async {
    await open(tester, notes());
    final status = k('hum-mic-status');
    expect(tester.getRect(status).width, closeTo(tester.getSize(status).width, .01));
    expect(overflows, isEmpty);
  });

  for (final (name, size, insets, locale, long) in const [
    ('notch', kPhone, kPhoneInsets, 'ko', false),
    ('667', kPhoneSmall, EdgeInsets.zero, 'ko', false),
    ('667 en', kPhoneSmall, kPhoneInsets, 'en', false),
    ('667 long', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('nothing overflows on the ready step, in the count-in and in the take: $name', (tester) async {
      await open(tester, notes(), size: size, insets: insets, locale: locale, long: long);
      final rect = phoneSheetRect(tester);
      expect(rect.left, greaterThanOrEqualTo(insets.left + 8));
      expect(rect.bottom, lessThanOrEqualTo(size.height - 8));
      await start(tester);
      await countIn(tester);
      expect(overflows, isEmpty);
      await tester.tap(k('hum-done'));
      await tester.pump();
      await waitGone(tester, 'hum-window');
      expect(overflows, isEmpty);
    });
  }
}
