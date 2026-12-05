// ui-010 E-1 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "E-1 보컬
// 녹음 화면"): the desktop vocal screen records in place. A big record button
// (record / cancel / stop / record again), a wide waveform box with a ruler,
// and a tool row (this section | whole song, edit, to MIDI, what is on the
// take, autotune, delete). The top bar's record button does the same.
// Recording again replaces the take only once the new one is in.
//
// The real editor and the real take component, with a recorder that writes
// a real WAV made in code: no microphone.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_record_surface.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_surface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Writes four seconds of a 220 Hz tone: a take the aligner accepts.
class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static final Uint8List tone = () {
    final pcm = Float32List(44100 * 4);
    for (var i = 0; i < pcm.length; i++) {
      pcm[i] = .3 * math.sin(2 * math.pi * 220 * i / 44100);
    }
    return encodeWavMono16(pcm, 44100);
  }();
  int starts = 0, stops = 0;
  String? path;
  bool permission = true;

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async => permission;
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
  Future<Amplitude> getAmplitude(String id) async => Amplitude(current: -18, max: -18);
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
  Future<void> upsert(Song song) async {}
  @override
  Future<void> sweepVocals() async {}
}

void main() {
  // (2026-12-01) the first vocal take asks how the singer listens; the tests
  // of everything else start as if that was answered
  setUp(() => LoopPrefs.instance.vocalBackingAsked.value = true);
  late Directory root;
  late RecordPlatform originalRecord;
  late PathProviderPlatform originalPaths;
  late _Recorder recorder;
  String? headset;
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
    root = await Directory.systemTemp.createTemp('humtrack_vocal_desk_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    headset = null;
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'humming/audio' && call.method == 'headsetRoute') return headset;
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
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// Real file work and the aligner's isolate only move inside runAsync.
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

  Future<void> open(
    WidgetTester tester, {
    String locale = 'ko',
    Size size = const Size(1280, 720),
    bool desktop = true,
    bool twoSections = false,
  }) async {
    addTearDown(() => disposeUi(tester));
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(
            song: Song(
              id: 'vocaldesk',
              title: 'Desk',
              bpm: 120,
              bars: 1,
              key: 'C',
              scale: 'major',
              sections: [
                Section(id: 'A', name: 'A', bars: 1),
                if (twoSections) Section(id: 'B', name: 'B', bars: 2),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (desktop) {
      await editTrack(tester, 'vocal');
      await tester.pumpAndSettle();
    }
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

  List<Section> sections(WidgetTester tester) => (tester.state(find.byType(EditScreen)) as EditScreenDebug).debugSections;
  List<VocalClip> clips(WidgetTester tester, [int section = 0]) => sections(tester)[section].tracks['vocal']!.effectiveClips;
  String label(WidgetTester tester) => tester.widget<Text>(k('vocal-rec-label')).data!;
  bool on(WidgetTester tester, String key) => tester.widget<GestureDetector>(k(key)).onTap != null;
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));

  Future<void> waitFor(WidgetTester tester, String key) async {
    for (var i = 0; i < 150 && k(key).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k(key), findsOneWidget);
  }

  /// Press record, sit through the four count-in beats (120 BPM).
  Future<void> startTake(WidgetTester tester, {String button = 'vocal-rec'}) async {
    await tester.tap(k(button));
    await tester.pump();
    await settleIo(tester); // the headset route, the permission
    expect(k('vocal-countin'), findsOneWidget);
    for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    expect(k('vocal-live'), findsOneWidget);
  }

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: nothing recorded: the button, the empty box, the tools off, the top bar button', (tester) async {
        await open(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        expect(find.byType(VocalRecordSurface), findsOneWidget);
        expect(find.byType(VocalSurface), findsNothing);
        expect(label(tester), ko ? '녹음' : 'Record');
        expect(k('vocal-empty'), findsOneWidget);
        expect(find.text(ko ? '녹음 버튼을 누르면 준비 박자 뒤에 시작해요' : 'Press record: it starts after the count-in'), findsOneWidget);
        expect(find.text(ko ? '반주와 박자 소리 없이 녹음돼요' : 'Recorded without the backing and the click'), findsOneWidget);
        // the tool row: the range, then the tools (off), delete at the end
        for (final key in const ['vocal-view-sound', 'vocal-view-record', 'vocal-range-section', 'vocal-range-song', 'vocal-edit', 'vocal-convert', 'vocal-sound-chip', 'vocal-clear']) {
          expect(find.descendant(of: k('desktop-tool-row'), matching: k(key)), findsOneWidget, reason: key);
        }
        expect(k('vocal-autotune'), findsNothing, reason: 'autotune is on the sound side (E-2)');
        for (final key in const ['vocal-edit', 'vocal-convert', 'vocal-clear']) {
          expect(on(tester, key), isFalse, reason: key);
        }
        expect(find.descendant(of: k('vocal-sound-chip'), matching: find.text(ko ? '효과 없음' : 'No effects')), findsOneWidget);
        expect(on(tester, 'vocal-range-song'), isFalse, reason: 'one section: no whole-song take');
        expect(find.text(ko ? '이 섹션' : 'This section'), findsOneWidget);
        // the top bar's record button is there on a vocal track
        expect(k('top-record'), findsOneWidget);
        final box = tester.getRect(k('vocal-wave'));
        expect(box.right, lessThanOrEqualTo(size.width));
        expect(box.bottom, lessThanOrEqualTo(size.height));
        expect(box.width, greaterThan(400));
        expect(errors, isEmpty);
      });
    }
  }

  group('how the singer listens, asked at the first take (2026-12-01)', () {
    setUp(() {
      LoopPrefs.instance.vocalBackingAsked.value = false;
      LoopPrefs.instance.vocalBackingOn.value = false;
    });
    tearDown(() {
      LoopPrefs.instance.vocalBackingAsked.value = true;
      LoopPrefs.instance.vocalBackingOn.value = false;
    });
    Future<void> press(WidgetTester tester, String key) async {
      await tester.tap(k(key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await settleIo(tester);
    }

    uiTest('closed without an answer: nothing is recorded, and the next take asks again', (tester) async {
      await open(tester);
      await press(tester, 'vocal-rec');
      expect(tester.widget<Text>(k('vocal-ask-title')).data, '어떻게 듣고 있나요?');
      expect(k('vocal-countin'), findsNothing);
      await press(tester, 'vocal-ask-close');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsNothing);
      expect(recorder.starts, 0);
      expect(LoopPrefs.instance.vocalBackingAsked.value, isFalse);
      await press(tester, 'vocal-rec');
      expect(k('vocal-ask'), findsOneWidget);
    });

    uiTest('"through speakers": the take starts without the backing; remembered, not asked again', (tester) async {
      await open(tester);
      await press(tester, 'vocal-rec');
      await press(tester, 'vocal-ask-speakers');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsOneWidget, reason: 'the take goes on by itself');
      expect(LoopPrefs.instance.vocalBackingAsked.value, isTrue);
      expect(LoopPrefs.instance.vocalBackingOn.value, isFalse);
    });

    uiTest('"on headphones": the backing is on from this take on', (tester) async {
      await open(tester);
      await press(tester, 'vocal-rec');
      await press(tester, 'vocal-ask-earphones');
      expect(k('vocal-countin'), findsOneWidget);
      expect(LoopPrefs.instance.vocalBackingAsked.value, isTrue);
      expect(LoopPrefs.instance.vocalBackingOn.value, isTrue);
    });

    uiTest('the switch on the record screen turns it on and off, and using it is an answer', (tester) async {
      await open(tester);
      // (QA 2026-12-05: off, the switch says what is chosen)
      expect(find.descendant(of: k('vocal-backing-toggle'), matching: find.text('스피커로 듣는 중')), findsOneWidget);
      expect(find.text('반주와 박자 소리 없이 녹음돼요'), findsOneWidget);
      await press(tester, 'vocal-backing-toggle');
      expect(find.descendant(of: k('vocal-backing-toggle'), matching: find.text('이어폰으로 듣는 중')), findsOneWidget);
      expect(LoopPrefs.instance.vocalBackingOn.value, isTrue);
      expect(LoopPrefs.instance.vocalBackingAsked.value, isTrue);
      expect(find.text('반주와 박자 소리 없이 녹음돼요'), findsNothing);
      await press(tester, 'vocal-backing-toggle');
      expect(LoopPrefs.instance.vocalBackingOn.value, isFalse);
      // answered by the switch: the take starts without a question
      await press(tester, 'vocal-rec');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsOneWidget);
    });
  });

  uiTest('record: the count-in in the box, the take from the left, then the take in the track colour; one undo', (tester) async {
    await open(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await settleIo(tester);
    expect(find.byType(Dialog), findsNothing, reason: 'no record window');
    expect(k('vocal-countin'), findsOneWidget);
    expect(label(tester), '취소');
    expect(find.text('준비 박자 · 곧 시작해요'), findsOneWidget);
    // the view is locked while the take runs
    expect(on(tester, 'vocal-range-section'), isFalse);
    for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    expect(k('vocal-live'), findsOneWidget);
    expect(label(tester), '그만');
    expect(k('vocal-rec-time'), findsOneWidget);
    expect(recorder.starts, 1);
    // Space does not stop the take
    commands(tester).play();
    await tester.pump(const Duration(milliseconds: 200));
    expect(k('vocal-live'), findsOneWidget);
    // "stop": saved, aligned to the section, drawn
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
    expect(label(tester), '다시 녹음');
    expect(clips(tester), hasLength(1));
    expect(clips(tester).single.durSteps, 16, reason: 'one bar, aligned');
    for (final key in const ['vocal-edit', 'vocal-convert', 'vocal-sound-chip', 'vocal-clear']) {
      expect(on(tester, key), isTrue, reason: key);
    }
    expect(root.listSync().whereType<File>().where((f) => f.path.contains('humtrack_vocal_')), isEmpty, reason: 'the raw take is not left behind');
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(clips(tester), isEmpty);
    expect(label(tester), '녹음');
    expect(errors, isEmpty);
  });

  uiTest('record again: a cancelled count-in keeps the take; a finished one replaces it (undo brings the old one back)', (tester) async {
    await open(tester);
    await startTake(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
    final first = clips(tester).single.path;
    // again, cancelled during the count-in
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-countin'), findsOneWidget);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-take'), findsOneWidget);
    expect(clips(tester).single.path, first);
    // again, to the end of the section: it stops by itself
    await startTake(tester);
    await tester.pump(const Duration(milliseconds: 2600));
    await waitFor(tester, 'vocal-take');
    expect(clips(tester), hasLength(1), reason: 'replaced, not stacked');
    expect(clips(tester).single.path, isNot(first));
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(clips(tester).single.path, first);
    expect(errors, isEmpty);
  });

  uiTest('delete takes the take away; the top bar button and R record too', (tester) async {
    await open(tester);
    await startTake(tester, button: 'top-record');
    // the top bar button again = stop
    await tester.tap(k('top-record'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
    expect(clips(tester), hasLength(1));
    await tester.tap(k('vocal-clear'));
    await tester.pumpAndSettle();
    expect(clips(tester), isEmpty);
    expect(k('vocal-empty'), findsOneWidget);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(clips(tester), hasLength(1));
    // the record command (R)
    commands(tester).record();
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-countin'), findsOneWidget);
    commands(tester).record();
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-countin'), findsNothing);
    expect(clips(tester), hasLength(1));
  });

  uiTest('whole song: its own take, its sections on the ruler, its own delete', (tester) async {
    await open(tester, twoSections: true);
    expect(on(tester, 'vocal-range-song'), isTrue);
    await tester.tap(k('vocal-range-song'));
    await tester.pumpAndSettle();
    expect(k('vocal-empty'), findsOneWidget);
    expect(on(tester, 'vocal-edit'), isFalse, reason: 'edit and to MIDI are the section take\'s');
    await startTake(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
    expect(clips(tester, 0), isEmpty, reason: 'the section has no take of its own');
    expect(on(tester, 'vocal-clear'), isTrue);
    // the section range shows the section's (none)
    await tester.tap(k('vocal-range-section'));
    await tester.pumpAndSettle();
    expect(k('vocal-empty'), findsOneWidget);
    expect(on(tester, 'vocal-clear'), isFalse);
    await tester.tap(k('vocal-range-song'));
    await tester.pumpAndSettle();
    expect(k('vocal-take'), findsOneWidget);
    await tester.tap(k('vocal-clear'));
    await tester.pumpAndSettle();
    expect(k('vocal-empty'), findsOneWidget);
    expect(errors, isEmpty);
  });

  uiTest('with headphones the backing plays under the take', (tester) async {
    headset = 'wired';
    await open(tester);
    await startTake(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
    expect(clips(tester), hasLength(1));
    await tester.pump(const Duration(milliseconds: 400));
  });

  uiTest('no microphone permission: says so in the box; close goes back', (tester) async {
    recorder.permission = false;
    await open(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-error'), findsOneWidget);
    expect(tester.widget<Text>(k('vocal-error-text')).data, '마이크 권한이 필요해요');
    expect(k('vocal-error-settings'), findsOneWidget);
    await tester.tap(k('vocal-error-close'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-error'), findsNothing);
    expect(k('vocal-empty'), findsOneWidget);
    expect(label(tester), '녹음');
    expect(errors, isEmpty);
  });

  // (ui-023: a phone's vocal track has this screen too, in its own layout:
  // test/looptap/phone_vocal_test.dart)
  uiTest('phone: none of the tool row of the desktop', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    final state = tester.state(find.byType(EditScreen)) as EditScreenDebug;
    expect(state.debugSections.single.tracks['vocal']!.effectiveClips, isEmpty);
    expect(k('desktop-tool-row'), findsNothing);
    expect(k('vocal-range-section'), findsNothing);
    expect(k('vocal-backing-toggle'), findsNothing);
  });
}
