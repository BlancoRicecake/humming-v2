// ui-028 (docs/specs/ui/ui-028-hum-beat-flash.md, WO-11): a hum take on the
// desktop is heard (headphones) or shown (speakers). Through speakers the
// click and, in the editor's hum window, the backing would get into the
// recording: nothing sounds, the border flashes on the beat and a number
// says which beat it is. "Listening on headphones" is the vocal screen's
// value (LoopPrefs.vocalBackingOn), asked once before the first take.
//
// The real screens and the real editor. The recorder writes a small file,
// and the sound plugin is a fake that writes down every note it is told.
// The numbers in the test names are the spec's acceptance tests.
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
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/atoms.dart';
import 'package:humming/looptap/widgets/beat_flash.dart';
import 'package:humming/looptap/widgets/listen_mode_switch.dart';
import 'package:humming/looptap/widgets/sheets/hum_modal.dart';
import 'package:humming/models/models.dart' as eng;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/desktop_view.dart';
import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';

/// Every note the editor sounds: the click (its own channel) and the rest.
class _Midi implements MidiPro {
  final List<int> clicks = [];
  final List<int> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    (channel == SynthEngine.clickChannel ? clicks : notes).add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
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
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
  @override
  List<Song> get songs => const [];
  @override
  Future<void> upsert(Song song) async {}
  @override
  Future<void> sweepVocals() async {}
}

class _Engine extends EngineApi {
  _Engine() : super(baseUrl: 'http://test.invalid');
  @override
  Future<eng.AnalyzeResponse> analyze(String path, eng.AnalyzeOptions options, {CancelToken? cancelToken}) =>
      Completer<eng.AnalyzeResponse>().future; // never answers: the tests stop before
}

void main() {
  late Directory root;
  late RecordPlatform originalRecord;
  late PathProviderPlatform originalPaths;
  late _Recorder recorder;
  late _Midi midi;
  final overflows = <String>[];
  final prefs = LoopPrefs.instance;
  const channels = [
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_hum_beat_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    prefs.metro.value = false;
    prefs.resetGridLayout();
    prefs.humMicId.value = '';
    prefs.humMicLabel.value = '';
    prefs.vocalBackingAsked.value = false;
    prefs.vocalBackingOn.value = false;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'xyz.luan/audioplayers' && call.method == 'create') {
          final name = 'xyz.luan/audioplayers/events/${(call.arguments as Map)['playerId']}';
          messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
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
    prefs.resetGridLayout();
    prefs.metro.value = false;
    prefs.vocalBackingAsked.value = false;
    prefs.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));
  Finder window() => find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HumModal');

  /// "How are you listening?" was answered: headphones or speakers.
  void answered({required bool headphones}) {
    prefs.vocalBackingAsked.value = true;
    prefs.vocalBackingOn.value = headphones;
  }

  /// Real file work only moves inside runAsync. Half a second of the test
  /// clock passes too.
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The take that is up (if any) is left the way its "cancel" does, then
  /// the screen goes: nothing of a take is left ticking when a test ends.
  Future<void> disposeUi(WidgetTester tester) async {
    for (final e in find.byWidgetPredicate((w) => w is HumTake).evaluate().toList()) {
      final take = (e as StatefulElement).state as HumTakeState;
      if (take.phase != 'ready') unawaited(take.leave());
    }
    await tester.pump();
    await settleIo(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await settleIo(tester);
  }

  PitchNote note(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2);

  /// Four bars at 120 BPM (a beat is 500 ms; a take of the hum window is
  /// one pass, 8 s), a melody and a bass that play on every beat, and a
  /// drum track with a kick on every beat.
  Song song() => Song(
    id: 'beat',
    title: 'Beat',
    key: 'C',
    scale: 'major',
    bpm: 120,
    bars: 4,
    sections: [
      Section(id: 'A', name: 'A', bars: 4)
        ..tracks['melody'] = TrackData(notes: [for (var i = 0; i < 16; i++) note(60 + i % 4, i * 4)])
        ..tracks['bass'] = TrackData(notes: [for (var i = 0; i < 16; i++) note(36, i * 4)])
        ..tracks['drums'] = TrackData(drums: [for (var i = 0; i < 16; i++) DrumNote(kind: 'kick', step: i * 4)]),
    ],
  );

  Future<void> pumpEditor(
    WidgetTester tester, {
    bool humStart = false,
    bool desktop = true,
    String locale = 'ko',
    Size size = const Size(1280, 720),
    bool long = false,
  }) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = humStart
        ? Song(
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
        )
        : song();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: s, humStart: humStart, humEngine: _Engine()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleIo(tester);
    // (opening the editor sounds a few notes of its own)
    midi.notes.clear();
    midi.clicks.clear();
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      overflows.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.toString());
        } else {
          onError?.call(d);
        }
      };
      try {
        await body(tester);
      } finally {
        // (also after a failure: a take left running would spill into the
        // next test)
        await disposeUi(tester);
        FlutterError.onError = onError;
      }
    });
  }

  BeatFlashState flash(WidgetTester tester) => tester.state<BeatFlashState>(k('hum-beat-flash'));

  /// One beat (500 ms) at a time: whether the border lit up on it, and the
  /// beat number on the screen after it ('' when there is none).
  Future<List<(bool, String)>> beats(WidgetTester tester, int n) async {
    final seen = <(bool, String)>[];
    for (var i = 0; i < n; i++) {
      var lit = false;
      for (var t = 0; t < 10; t++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (k('hum-beat-flash').evaluate().isNotEmpty && flash(tester).level > 0) lit = true;
      }
      final number = k('beat-count-number').evaluate().isEmpty ? '' : tester.widget<Text>(k('beat-count-number')).data!;
      seen.add((lit, number));
    }
    return seen;
  }

  // ── "start with a hum" ────────────────────────────────────────────
  Future<void> startTake(WidgetTester tester) async {
    await tester.tap(k('hum-start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// The rest of the four count-in beats, then the recorder starts.
  Future<void> countInToRecording(WidgetTester tester) async {
    expect(k('hum-countin'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await settleIo(tester);
    expect(k('hum-recording'), findsOneWidget);
  }

  group('start with a hum', () {
    uiTest('4. speakers: no click in the count-in or the take; the border and the number show the beat', (tester) async {
      answered(headphones: false);
      await pumpEditor(tester, humStart: true);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, '빠르기 120 BPM · 박자는 화면 깜빡임으로 보여요');
      expect(k('hum-beat-flash'), findsNothing, reason: 'nothing flashes on the ready screen');

      await startTake(tester);
      expect(k('vocal-ask'), findsNothing, reason: 'answered before');
      expect(k('hum-countin'), findsOneWidget);
      expect(tester.widget<Text>(k('hum-countin-number')).data, '4');
      expect(flash(tester).level, greaterThan(0), reason: 'the first count-in beat lit the border');
      expect(flash(tester).strokeWidth, 3, reason: 'the first beat: thicker');
      expect(k('beat-count'), findsNothing, reason: 'the count-in has its own number');
      // the three beats that are left
      for (final left in ['3', '2', '1']) {
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.widget<Text>(k('hum-countin-number')).data, left);
        expect(flash(tester).level, greaterThan(0), reason: 'beat $left lit the border');
        expect(flash(tester).strokeWidth, 2);
      }
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
      expect(k('hum-recording'), findsOneWidget);
      expect(recorder.takes, hasLength(1));

      // the take: a number 1..4 that moves with the beat, the border too
      final seen = await beats(tester, 4);
      expect({for (final b in seen) b.$2}, {'1', '2', '3', '4'});
      expect([for (final b in seen) b.$1], everyElement(isTrue), reason: 'every beat lit the border');
      expect(midi.clicks, isEmpty, reason: 'not one click, in the count-in or in the take');
      expect(midi.notes, isEmpty);
      expect(overflows, isEmpty);
    });

    uiTest('5. headphones: the count-in and the take click as before; no number, no border', (tester) async {
      answered(headphones: true);
      await pumpEditor(tester, humStart: true);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, '빠르기 120 BPM · 박자 소리에 맞춰 불러요');
      await startTake(tester);
      expect(k('hum-beat-flash'), findsNothing);
      await countInToRecording(tester);
      expect(midi.clicks, hasLength(greaterThanOrEqualTo(4)), reason: 'four count-in clicks');
      final before = midi.clicks.length;
      final seen = await beats(tester, 4);
      expect(midi.clicks.length, greaterThanOrEqualTo(before + 3), reason: 'a click on every beat of the take');
      expect([for (final b in seen) b.$2], everyElement(''), reason: 'no beat number');
      expect(k('hum-beat-flash'), findsNothing);
      expect(k('beat-count'), findsNothing);
    });

    uiTest('6. not answered yet: "start recording" asks first; closing it starts nothing; the answer is kept', (tester) async {
      await pumpEditor(tester, humStart: true);
      await startTake(tester);
      await tester.pumpAndSettle();
      expect(k('vocal-ask'), findsOneWidget);
      expect(tester.widget<Text>(k('vocal-ask-title')).data, '어떻게 듣고 있나요?');
      expect(k('hum-ready'), findsOneWidget);
      // closed without an answer
      await tester.tap(k('vocal-ask-close'));
      await tester.pumpAndSettle();
      expect(k('vocal-ask'), findsNothing);
      expect(k('hum-ready'), findsOneWidget, reason: 'no count-in');
      expect(k('hum-countin'), findsNothing);
      expect(prefs.vocalBackingAsked.value, isFalse);
      expect(prefs.vocalBackingOn.value, isFalse);
      expect(recorder.takes, isEmpty);
      // asked again, answered: speakers
      await startTake(tester);
      await tester.pumpAndSettle();
      expect(k('vocal-ask'), findsOneWidget);
      await tester.tap(k('vocal-ask-speakers'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('vocal-ask'), findsNothing);
      expect(prefs.vocalBackingAsked.value, isTrue);
      expect(prefs.vocalBackingOn.value, isFalse);
      expect(k('hum-countin'), findsOneWidget, reason: 'the count-in started');
      expect(midi.clicks, isEmpty);
      // back to the ready screen: not asked again
      await tester.tap(k('hum-cancel'));
      await tester.pump();
      await settleIo(tester);
      expect(k('hum-ready'), findsOneWidget);
      await startTake(tester);
      expect(k('vocal-ask'), findsNothing);
      expect(k('hum-countin'), findsOneWidget);
    });

    uiTest('6. not answered yet: "I listen on headphones" starts a take that clicks', (tester) async {
      await pumpEditor(tester, humStart: true);
      await startTake(tester);
      await tester.pumpAndSettle();
      await tester.tap(k('vocal-ask-earphones'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(prefs.vocalBackingAsked.value, isTrue);
      expect(prefs.vocalBackingOn.value, isTrue);
      expect(k('hum-countin'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      expect(midi.clicks, isNotEmpty);
      expect(k('hum-beat-flash'), findsNothing);
    });

    uiTest('7. the ready screen\'s switch changes the tempo line and the saved value', (tester) async {
      answered(headphones: false);
      await pumpEditor(tester, humStart: true);
      // (QA 2026-12-05: off, the switch says what is chosen)
      expect(find.descendant(of: k('hum-listen-mode'), matching: find.text('스피커로 듣는 중')), findsOneWidget);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, contains('화면 깜빡임'));
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(find.descendant(of: k('hum-listen-mode'), matching: find.text('이어폰으로 듣는 중')), findsOneWidget);
      expect(prefs.vocalBackingOn.value, isTrue);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, '빠르기 120 BPM · 박자 소리에 맞춰 불러요');
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(prefs.vocalBackingOn.value, isFalse);
      expect(tester.widget<Text>(k('hum-ready-tempo')).data, contains('화면 깜빡임'));
      // the switch is the ready screen's only
      await startTake(tester);
      expect(k('hum-countin'), findsOneWidget);
      expect(k('hum-listen-mode'), findsNothing);
    });

    uiTest('7. using the switch is an answer: the first take does not ask', (tester) async {
      await pumpEditor(tester, humStart: true);
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(prefs.vocalBackingAsked.value, isTrue);
      expect(prefs.vocalBackingOn.value, isTrue);
      await startTake(tester);
      expect(k('vocal-ask'), findsNothing);
      expect(k('hum-countin'), findsOneWidget);
    });

    for (final (name, locale, long) in const [('en', 'en', false), ('long texts', 'ko', true)]) {
      uiTest('15. speakers, 960 x 600, $name: ready, count-in and recording fit', (tester) async {
        answered(headphones: false);
        await pumpEditor(tester, humStart: true, locale: locale, size: const Size(960, 600), long: long);
        expect(k('hum-listen-mode'), findsOneWidget);
        expect(tester.getRect(k('hum-start')).bottom, lessThanOrEqualTo(600));
        await startTake(tester);
        expect(k('hum-countin'), findsOneWidget);
        await countInToRecording(tester);
        await beats(tester, 2);
        expect(k('beat-count'), findsOneWidget);
        expect(tester.getRect(k('hum-done')).bottom, lessThanOrEqualTo(600), reason: 'the buttons are on the screen');
        expect(overflows, isEmpty);
      });
    }
  });

  // ── the editor's hum window ───────────────────────────────────────
  /// Opens the editor on [track]'s editing screen and presses the hum
  /// (drum track: beatbox) button.
  Future<void> openHum(WidgetTester tester, {String track = 'melody', String locale = 'ko', Size size = const Size(1280, 720), bool long = false}) async {
    await pumpEditor(tester, locale: locale, size: size, long: long);
    await editTrack(tester, track);
    await tester.pumpAndSettle();
    midi.notes.clear();
    midi.clicks.clear();
    await tester.tap(k('desktop-hum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// The four count-in beats of the window, then the take is being recorded.
  Future<void> windowToRecording(WidgetTester tester) async {
    expect(window(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250)); // the window's own fade-in
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await settleIo(tester);
    expect(recorder.takes, hasLength(1), reason: 'the take is being recorded');
  }

  group('the hum window', () {
    for (final track in const ['melody', 'drums']) {
      final what = track == 'drums' ? 'beatbox' : 'hum';
      uiTest('${track == 'drums' ? 12 : 8}. $what, speakers: no click, no backing; the window shows the beat (the metronome off)', (tester) async {
        answered(headphones: false);
        await openHum(tester, track: track);
        expect(k('vocal-ask'), findsNothing);
        expect(window(), findsOneWidget);
        expect((tester.widget(window()) as dynamic).beatbox, track == 'drums');
        // ui-027 B: the window's title is the phone's ("허밍 · 멜로디")
        expect(find.textContaining('to MIDI'), findsNothing);
        expect(find.text(track == 'drums' ? '비트박스로 넣기' : '허밍 · 멜로디'), findsOneWidget);
        expect(k('hum-listen-mode'), findsOneWidget, reason: 'the switch is in the window');
        expect(k('hum-beat-flash'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 100));
        expect(flash(tester).level, greaterThan(0), reason: 'the first count-in beat');
        await windowToRecording(tester);
        final seen = await beats(tester, 4);
        expect({for (final b in seen) b.$2}, {'1', '2', '3', '4'});
        expect([for (final b in seen) b.$1], everyElement(isTrue));
        expect(midi.clicks, isEmpty, reason: 'no click');
        expect(midi.notes, isEmpty, reason: 'no backing: not a note of the section');
        expect(overflows, isEmpty);
      });

      uiTest('${track == 'drums' ? 12 : 9}. $what, headphones: as before (the count-in clicks, the section plays along)', (tester) async {
        answered(headphones: true);
        await openHum(tester, track: track);
        expect(window(), findsOneWidget);
        await windowToRecording(tester);
        expect(midi.clicks, hasLength(4), reason: 'the four count-in clicks; the metronome is off');
        final seen = await beats(tester, 4);
        expect(midi.notes, isNotEmpty, reason: 'the section plays along');
        expect(midi.clicks, hasLength(4), reason: 'the metronome is off: no click in the take');
        expect([for (final b in seen) b.$2], everyElement(''), reason: 'no beat number');
        expect([for (final b in seen) b.$1], everyElement(isFalse), reason: 'no border');
      });
    }

    uiTest('9. headphones with the metronome on: the take clicks too', (tester) async {
      answered(headphones: true);
      prefs.metro.value = true;
      await openHum(tester);
      await windowToRecording(tester);
      await beats(tester, 4);
      expect(midi.clicks.length, greaterThanOrEqualTo(7), reason: 'four count-in clicks and the take\'s');
    });

    uiTest('8. speakers with the metronome on: still no click', (tester) async {
      answered(headphones: false);
      prefs.metro.value = true;
      await openHum(tester);
      await windowToRecording(tester);
      await beats(tester, 4);
      expect(midi.clicks, isEmpty);
      expect(midi.notes, isEmpty);
    });

    uiTest('10. not answered yet: the hum button asks first; closed without an answer, no window', (tester) async {
      await openHum(tester);
      await tester.pumpAndSettle();
      expect(k('vocal-ask'), findsOneWidget);
      expect(window(), findsNothing);
      await tester.tap(k('vocal-ask-close'));
      await tester.pumpAndSettle();
      expect(window(), findsNothing);
      expect(prefs.vocalBackingAsked.value, isFalse);
      expect(recorder.takes, isEmpty);
      // again, answered: the window
      await tester.tap(k('desktop-hum'));
      await tester.pumpAndSettle();
      expect(k('vocal-ask'), findsOneWidget);
      await tester.tap(k('vocal-ask-speakers'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(window(), findsOneWidget);
      expect(prefs.vocalBackingAsked.value, isTrue);
      expect(prefs.vocalBackingOn.value, isFalse);
      expect(midi.clicks, isEmpty);
    });

    uiTest('11. the window\'s switch during the take: sound and flash change places from the next beat', (tester) async {
      answered(headphones: false);
      await openHum(tester);
      await windowToRecording(tester);
      await beats(tester, 2);
      expect(midi.notes, isEmpty);
      expect(k('beat-count'), findsOneWidget);
      // → headphones: the section is heard, the number goes
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(prefs.vocalBackingOn.value, isTrue);
      await tester.pump(const Duration(milliseconds: 300)); // what was fading runs out
      var seen = await beats(tester, 2);
      expect(midi.notes, isNotEmpty, reason: 'the backing came in');
      expect([for (final b in seen) b.$2], everyElement(''));
      expect([for (final b in seen) b.$1], everyElement(isFalse));
      // → speakers again: quiet from the next beat, the number is back
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(prefs.vocalBackingOn.value, isFalse);
      await tester.pump(const Duration(milliseconds: 100));
      final heard = midi.notes.length;
      seen = await beats(tester, 2);
      expect(midi.notes, hasLength(heard), reason: 'not a note more');
      expect([for (final b in seen) b.$2], everyElement(isNot('')));
      expect([for (final b in seen) b.$1], everyElement(isTrue));
      expect(midi.clicks, isEmpty);
    });

    uiTest('closing the window: the beat is gone, the section plays again as it was', (tester) async {
      answered(headphones: false);
      await openHum(tester);
      await windowToRecording(tester);
      await beats(tester, 1);
      unawaited(tester.state<HumTakeState>(window()).leave()); // "cancel"
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await settleIo(tester);
      expect(window(), findsNothing);
      expect(tester.takeException(), isNull);
      // the editor's own playback is not quiet
      midi.notes.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(midi.notes, isNotEmpty, reason: 'Space plays the section with its notes');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
    });

    for (final (name, locale, long) in const [('en', 'en', false), ('long texts', 'ko', true)]) {
      uiTest('15. speakers, 960 x 600, $name: the window fits', (tester) async {
        answered(headphones: false);
        await openHum(tester, locale: locale, size: const Size(960, 600), long: long);
        expect(window(), findsOneWidget);
        await windowToRecording(tester);
        await beats(tester, 2);
        expect(k('beat-count'), findsOneWidget);
        final frame = tester.getRect(k('hum-beat-flash'));
        expect(frame.top, greaterThanOrEqualTo(0));
        expect(frame.bottom, lessThanOrEqualTo(600));
        expect(overflows, isEmpty);
      });
    }
  });

  group('the phone', () {
    // ui-030 A: the phone has its own small hum window (the device says
    // whether a headset is on). Its tests: phone_hum_window_test.dart.
    uiTest('13. the phone has its own hum window: it does not ask, has no switch, and waits for "start"', (tester) async {
      await pumpEditor(tester, desktop: false, size: const Size(844, 390));
      await phoneEditTrack(tester, 'melody');
      midi.clicks.clear();
      midi.notes.clear();
      await tester.tap(k('phone-hum'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await settleIo(tester);
      expect(k('vocal-ask'), findsNothing, reason: 'not asked');
      expect(window(), findsNothing, reason: 'not the desktop window');
      expect(k('hum-window'), findsOneWidget);
      expect(k('hum-ready'), findsOneWidget);
      expect(k('hum-listen-mode'), findsNothing);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      await settleIo(tester);
      expect(midi.clicks, isEmpty, reason: 'nothing starts before "start"');
      expect(prefs.vocalBackingAsked.value, isFalse);
      await tester.tap(k('phone-sheet-close'));
      await tester.pump();
      await settleIo(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(k('hum-window'), findsNothing);
    });
  });

  group('one switch', () {
    testWidgets('7. two switches show one value: pressing one changes both, and "asked" is kept', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const Scaffold(
            body: Column(
              children: [
                // (the vocal screen's and a hum screen's)
                ListenModeSwitch(id: 'vocal-backing-toggle'),
                ListenModeSwitch(id: 'hum-listen-mode'),
              ],
            ),
          ),
        ),
      );
      // on: the headphones icon; off: the crossed-out one
      bool toggled(String id) {
        final on = find.descendant(of: k(id), matching: find.byIcon(LtIcons.headphones)).evaluate().isNotEmpty;
        final off = find.descendant(of: k(id), matching: find.byIcon(LtIcons.headsetOff)).evaluate().isNotEmpty;
        expect(on != off, isTrue, reason: 'one of the two icons');
        return on;
      }

      expect(toggled('vocal-backing-toggle'), isFalse);
      expect(toggled('hum-listen-mode'), isFalse);
      await tester.tap(k('hum-listen-mode'));
      await tester.pump();
      expect(prefs.vocalBackingOn.value, isTrue);
      expect(prefs.vocalBackingAsked.value, isTrue);
      expect(toggled('vocal-backing-toggle'), isTrue);
      expect(toggled('hum-listen-mode'), isTrue);
      await tester.tap(k('vocal-backing-toggle'));
      await tester.pump();
      expect(prefs.vocalBackingOn.value, isFalse);
      expect(toggled('vocal-backing-toggle'), isFalse);
      expect(toggled('hum-listen-mode'), isFalse);
    });
  });
}
