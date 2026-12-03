// ui-024 E (docs/specs/ui/ui-024-phone-songs-new.md, PWO-05): "start with
// a hum" on a phone. The desktop's three steps (record, listen, editor) in
// a phone's layout: no key names, no microphone list, no listening switch.
// Through the speaker the beat is on the screen; with a headset it is
// heard. Nothing is saved before "add this melody".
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
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/beat_flash.dart';
import 'package:humming/looptap/widgets/guided_hum_panel.dart';
import 'package:humming/looptap/widgets/hum_start_screen.dart';
import 'package:humming/models/models.dart' as eng;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneSmall, kPhoneLarge, kPhoneInsets;
import '../support/vocal_take.dart' show ClickMidi;

class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static const bytes = [82, 73, 70, 70, 10, 20, 30, 40];
  int starts = 0, stops = 0;
  String? path;
  final List<String> paths = [];

  /// Takes only (not the ready screen's level-only recordings).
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
  var headsetFails = false;
  final overflows = <String>[];
  void Function(FlutterErrorDetails)? onError;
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
    root = await Directory.systemTemp.createTemp('humtrack_phone_hum_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    store = _Store();
    headset = null;
    headsetFails = false;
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
          if (headsetFails) throw PlatformException(code: 'unavailable');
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
    onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        onError?.call(d);
      }
    };
  });
  tearDown(() async {
    FlutterError.onError = onError;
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

  Future<void> disposeUi(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settleIo(tester);
  }

  /// What "start with a hum" makes: a song with the melody track alone (one
  /// bar at 120 BPM).
  Song humSong() => Song(
    id: 'hum1',
    title: 'Untitled loop 1',
    key: 'C',
    scale: 'major',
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
    Size size = kPhone,
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    addTearDown(() => disposeUi(tester));
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final song = humSong();
    overflows.clear();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets),
                child: child!,
              ),
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed:
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EditScreen(song: song, humStart: true, humEngine: engine),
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

  _Engine notes([List<int> pitches = const [60, 62, 64]]) => _Engine()..respond = (_) async => _melody(pitches);

  HumStartScreen screen(WidgetTester tester) => tester.widget<HumStartScreen>(find.byType(HumStartScreen));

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

  Future<void> waitFor(WidgetTester tester, String key) async {
    for (var i = 0; i < 100 && k(key).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k(key), findsOneWidget);
  }

  /// Ready → the listen step, with a successful conversion.
  Future<void> recordToReview(WidgetTester tester) async {
    await start(tester);
    await countIn(tester);
    await tester.tap(k('hum-done'));
    await tester.pump();
    await waitFor(tester, 'hum-review');
  }

  /// Nothing in [of] scrolls.
  void expectNoScroll(WidgetTester tester, Finder of) {
    for (final e in find.descendant(of: of, matching: find.byType(Scrollable)).evaluate()) {
      final state = (e as StatefulElement).state as ScrollableState;
      if (state.position.axis == Axis.vertical) {
        expect(state.position.maxScrollExtent, 0, reason: 'no scrolling');
      }
    }
  }

  group('E. the record step', () {
    for (final size in [kPhone, kPhoneSmall]) {
      testWidgets('18. ${size.width.toInt()} x ${size.height.toInt()}: the title, three lines, the microphone, "start", the tempo: all in view; nothing of a keyboard or a desk', (tester) async {
        await open(tester, notes(), size: size);
        expect(find.byType(HumStartScreen), findsOneWidget);
        expect(find.byType(GuidedHumPanel), findsNothing, reason: 'not the old guide');
        expect(screen(tester).phone, isTrue);
        expect(k('hum-ready'), findsOneWidget);
        for (final text in ['허밍으로 시작', '멜로디를 흥얼거려 주세요', '조용한 곳에서, 준비 박자 네 번 뒤에 시작해요', '최대 20초까지 녹음돼요', '노트로 바꿀 때 인터넷 연결이 필요해요', '녹음 시작']) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(k('hum-ready-tempo'), findsOneWidget);
        expect(tester.widget<Text>(k('hum-mic-name')).data, '마이크');
        for (final text in ['Space', 'Esc', 'Enter']) {
          expect(find.text(text), findsNothing, reason: text);
        }
        expect(k('hum-mic-pick'), findsNothing, reason: 'no list of microphones');
        expect(k('hum-listen-mode'), findsNothing, reason: 'the phone knows how the singer listens');
        // the steps at the right of the bar
        expect(k('hum-step-1-on'), findsOneWidget);
        // everything in view
        expectNoScroll(tester, k('hum-ready'));
        expect(tester.getRect(k('hum-ready-tempo')).bottom, lessThanOrEqualTo(size.height));
        expect(tester.getSize(k('hum-start')).height, greaterThanOrEqualTo(48));
        expect(overflows, isEmpty);
        // nothing counts until the button
        await tester.pump(const Duration(seconds: 3));
        expect(k('hum-ready'), findsOneWidget);
        expect(recorder.takes, isEmpty);
      });
    }

    testWidgets('19. the speaker: "the beat is shown"; no click, the border flashes and the beat\'s number moves from the count-in on', (tester) async {
      await open(tester, notes());
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, '빠르기 120 BPM · 박자는 화면 깜빡임으로 보여요');
      expect(screen(tester).heard, isFalse);
      midi.clicks = 0;
      await start(tester);
      expect(k('vocal-ask'), findsNothing, reason: 'a phone knows: no question');
      expect(k('hum-countin'), findsOneWidget);
      expect(k('hum-beat-flash'), findsOneWidget);
      await countIn(tester);
      expect(midi.clicks, 0, reason: 'no click through the speaker');
      expect(k('hum-beat-flash'), findsOneWidget);
      expect(k('beat-count'), findsOneWidget);
      final seen = <String>{};
      for (var i = 0; i < 8; i++) {
        seen.add(tester.widget<Text>(k('beat-count-number')).data!);
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(seen.length, greaterThanOrEqualTo(2), reason: 'the number moves with the beat');
      final flash = tester.state<BeatFlashState>(k('hum-beat-flash'));
      var lit = false;
      for (var i = 0; i < 12 && !lit; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        lit = flash.level > 0;
      }
      expect(lit, isTrue);
      expect(midi.clicks, 0);
      expect(overflows, isEmpty);
      await tester.tap(k('hum-cancel'));
      await tester.pump();
      await settleIo(tester);
    });

    testWidgets('20. a headset: "sing along with the click"; the click is heard, nothing flashes; the line follows the headset', (tester) async {
      headset = 'bluetooth';
      await open(tester, notes());
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, '빠르기 120 BPM · 박자 소리에 맞춰 불러요');
      // taken off, put on again: the line follows within two seconds
      headset = null;
      await tester.pump(const Duration(milliseconds: 2100));
      await settleIo(tester);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, contains('화면 깜빡임'));
      headset = 'wired';
      await tester.pump(const Duration(milliseconds: 2100));
      await settleIo(tester);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, contains('박자 소리에 맞춰'));
      midi.clicks = 0;
      await start(tester);
      await countIn(tester);
      expect(midi.clicks, greaterThanOrEqualTo(3), reason: 'the count-in is heard');
      expect(k('hum-beat-flash'), findsNothing);
      expect(k('beat-count'), findsNothing);
      await tester.tap(k('hum-cancel'));
      await tester.pump();
      await settleIo(tester);
    });

    testWidgets('the device cannot say: the first take asks (the phone\'s window); "speaker" records with the beat on screen', (tester) async {
      headsetFails = true;
      await open(tester, notes());
      await start(tester);
      expect(k('vocal-ask'), findsOneWidget);
      expect(k('hum-countin'), findsNothing);
      expect(overflows, isEmpty);
      await tester.tap(k('vocal-ask-speakers'));
      await tester.pump();
      await settleIo(tester);
      expect(k('vocal-ask'), findsNothing);
      expect(k('hum-countin'), findsOneWidget);
      expect(k('hum-beat-flash'), findsOneWidget);
      expect(LoopPrefs.instance.vocalBackingAsked.value, isTrue);
      await tester.tap(k('hum-cancel'));
      await tester.pump();
      await settleIo(tester);
    });
  });

  group('E. the listen step and the editor', () {
    testWidgets('21. record, convert, listen: the notes, six instruments, the key, listen, "record again", "add this melody"', (tester) async {
      final engine = notes();
      await open(tester, engine);
      await recordToReview(tester);
      expect(engine.calls, 1);
      expect(k('hum-step-2-on'), findsOneWidget);
      expect(screen(tester).notes.map((n) => n.midi), [60, 62, 64]);
      expect(k('hum-review-roll'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hum-inst-')), findsNWidgets(6));
      expect(tester.widget<Text>(k('hum-review-play-label')).data, '피아노로 듣기');
      expect(find.text('키 C 메이저'), findsOneWidget);
      expect(find.text('다시 녹음'), findsOneWidget);
      expect(find.text('이 멜로디 넣기'), findsOneWidget);
      expect(find.text('Space'), findsNothing);
      // the notes have the height that is left; the buttons take a finger
      expect(tester.getSize(k('hum-review-roll')).height, greaterThan(120));
      for (final key in ['hum-review-play', 'hum-review-retake', 'hum-review-apply', 'hum-review-key']) {
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(40), reason: key);
      }
      expect(tester.getRect(k('hum-review-apply')).right, 844 - 16);
      expect(tester.getRect(k('hum-review-apply')).bottom, lessThanOrEqualTo(390));
      expect(overflows, isEmpty);
      // another instrument
      final before = screen(tester).program;
      await tester.tap(k('hum-inst-synth'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(screen(tester).program, isNot(before));
      // listen
      await tester.tap(k('hum-review-play'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(screen(tester).playing, isTrue);
      await tester.tap(k('hum-review-play'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(screen(tester).playing, isFalse);
      // record again goes back to the record step
      await tester.tap(k('hum-review-retake'));
      await tester.pump();
      await settleIo(tester);
      expect(k('hum-ready'), findsOneWidget);
    });

    testWidgets('22. nothing is saved before "add this melody"; ← asks, and leaving leaves no song', (tester) async {
      await open(tester, notes());
      await recordToReview(tester);
      expect(store.saved, isEmpty);
      await tester.tap(k('hum-back'));
      await tester.pumpAndSettle();
      expect(k('hum-discard'), findsOneWidget);
      expect(overflows, isEmpty);
      await tester.tap(k('hum-discard-stay'));
      await tester.pumpAndSettle();
      expect(k('hum-review'), findsOneWidget);
      // the system's back does the same
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(k('hum-discard'), findsOneWidget);
      await tester.tap(k('hum-discard-leave'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
      expect(find.byType(EditScreen), findsNothing);
      expect(find.text('go'), findsOneWidget);
      expect(store.saved, isEmpty, reason: 'no song was made');
    });

    testWidgets('22. ← on the record step with nothing recorded leaves at once, with no song', (tester) async {
      await open(tester, notes());
      await tester.tap(k('hum-back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
      expect(find.byType(EditScreen), findsNothing);
      expect(store.saved, isEmpty);
    });

    testWidgets('23. "add this melody": the song is saved with the melody track alone, and the editor shows its edit view', (tester) async {
      await open(tester, notes());
      await recordToReview(tester);
      await tester.tap(k('hum-review-apply'));
      await tester.pump();
      await settleIo(tester);
      expect(find.byType(HumStartScreen), findsNothing);
      expect(k('phone-top-bar'), findsOneWidget);
      expect(k('phone-tool-row'), findsOneWidget, reason: 'the edit view');
      expect(tester.widget<Text>(k('phone-track-chip-name')).data, '멜로디');
      expect(store.saved, hasLength(1));
      final saved = store.saved.single;
      expect([for (final m in saved.sections.single.trackMetas) m.id], ['melody']);
      expect([for (final n in saved.sections.single.tracks['melody']!.pitchNotes) n.midi], [60, 62, 64]);
      expect(overflows, isEmpty);
    });

    testWidgets('a hum that could not be converted: it says so; the same recording is tried again', (tester) async {
      final engine = _Engine()..respond = (_) async => throw StateError('offline');
      await open(tester, engine);
      await start(tester);
      await countIn(tester);
      await tester.tap(k('hum-done'));
      await tester.pump();
      await waitFor(tester, 'hum-failed');
      expect(find.text('허밍을 노트로 바꾸지 못했어요'), findsOneWidget);
      expect(overflows, isEmpty);
      engine.respond = (_) async => _melody([60, 62]);
      await tester.tap(k('hum-fail-retry'));
      await tester.pump();
      await waitFor(tester, 'hum-review');
      expect(recorder.takes, hasLength(1), reason: 'nothing was recorded again');
    });
  });

  group('28. nothing overflows', () {
    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('the three steps (ready, the count-in, the take, converting, listen): $name', (tester) async {
        await open(tester, notes(), size: size, locale: locale, long: long, insets: insets);
        expect(overflows, isEmpty, reason: 'ready');
        if (!long) expectNoScroll(tester, k('hum-ready'));
        await start(tester);
        expect(k('hum-countin'), findsOneWidget);
        expect(overflows, isEmpty, reason: 'the count-in');
        if (!long) expectNoScroll(tester, k('hum-countin'));
        await countIn(tester);
        expect(overflows, isEmpty, reason: 'the take');
        if (!long) expectNoScroll(tester, k('hum-recording'));
        await tester.tap(k('hum-done'));
        await tester.pump();
        expect(overflows, isEmpty, reason: 'converting');
        await waitFor(tester, 'hum-review');
        expect(tester.getRect(k('hum-review-apply')).bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(tester.getRect(k('hum-review-apply')).right, lessThanOrEqualTo(size.width - insets.right));
        expect(tester.getSize(k('hum-review-roll')).height, greaterThan(80));
        expect(overflows, isEmpty, reason: 'listen');
      });
    }
  });
}
