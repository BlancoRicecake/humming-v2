// ui-010 E-3 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "E-3 악기
// 녹음"): the desktop instrument recording screen. Sound | Record; the sound
// side has the pedal row, the selected pedal's controls and the amp, with the
// library and the output sound on the right; the tool row shows the
// connected instrument, its input level and "listen"; "device settings" has
// the devices only. The take is the record side's: a count-in, the take, then
// into the song without asking; recording again replaces it.
//
// The real editor and the real board, with an audio engine made in code: no
// device is opened.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/guitar_engine.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_record_surface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Engine extends Fake implements GuitarEngine {
  final opens = <(int, int?)>[];
  int stops = 0, records = 0;
  bool disconnected = false;
  @override
  void setDetail(GuitarDetail parameter, double value) {}
  @override
  void setAmount(GuitarEffect effect, double value) {}
  @override
  void refresh() {}
  @override
  List<String> devices({required bool output}) => [output ? 'USB phones' : 'Scarlett Solo'];
  @override
  void open(int input, int? output) => opens.add((input, output));
  @override
  void Function() get close => () {};
  @override
  void Function() get stop => () => stops++;
  @override
  void setEffects(Set<GuitarEffect> effects) {}
  @override
  double Function() get peak => () => .25;
  @override
  double Function() get outputPeak => () => .125;
  @override
  void Function(double) get volume => (_) {};
  @override
  int Function() get lost => () => disconnected ? 1 : 0;
  @override
  int Function() get frames => () => 4800;
  @override
  void record(int capacity) => records++;
  @override
  Float32List take({required bool wet}) {
    final pcm = Float32List(48000);
    for (var i = 0; i < pcm.length; i++) {
      pcm[i] = (wet ? .4 : .2) * math.sin(2 * math.pi * 110 * i / 48000);
    }
    return pcm;
  }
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
  // the instrument recording track is Windows-only (its engine is)
  if (!Platform.isWindows) return;

  late Directory root;
  late PathProviderPlatform originalPaths;
  late _Engine engine;
  final errors = <String>[];
  final track = '${kGuitarInputTrack.id}_x1';
  final channels = <String>[
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_guitar_desk_');
    originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    engine = _Engine();
    EditScreen.debugGuitarEngine = () => engine;
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.guitarInputName = 'Scarlett Solo';
    LoopPrefs.instance.guitarOutputName = 'USB phones';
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
    PathProviderPlatform.instance = originalPaths;
    EditScreen.debugGuitarEngine = null;
    EditScreen.debugDesktopOverride = null;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.guitarInputName = '';
    LoopPrefs.instance.guitarOutputName = '';
    LoopStorage.rootOverride = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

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

  Future<void> open(WidgetTester tester, {String locale = 'ko', Size size = const Size(1280, 720)}) async {
    addTearDown(() => disposeUi(tester));
    EditScreen.debugDesktopOverride = true;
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
              id: 'guitardesk',
              title: 'Desk',
              bpm: 120,
              bars: 1,
              key: 'C',
              scale: 'major',
              // (an added track has its own data, as the add-track window makes it)
              sections: [Section(id: 'A', name: 'A', bars: 1, extras: [TrackRef(track, 'audio')])..tracks[track] = TrackData()],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, track);
    await tester.pumpAndSettle();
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
  List<VocalClip> clips(WidgetTester tester) => sections(tester).single.tracks[track]?.effectiveClips ?? const [];
  String label(WidgetTester tester) => tester.widget<Text>(k('vocal-rec-label')).data!;
  bool on(WidgetTester tester, String key) => tester.widget<GestureDetector>(k(key)).onTap != null;
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));

  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 150 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
  }

  Future<void> toRecord(WidgetTester tester) async {
    await tester.tap(k('guitar-go-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(VocalRecordSurface), findsOneWidget);
  }

  /// The four count-in beats (120 BPM), then the take runs.
  Future<void> countIn(WidgetTester tester) async {
    expect(k('vocal-countin'), findsOneWidget);
    for (var i = 0; i < 5 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(k('vocal-live'), findsOneWidget);
  }

  Future<void> stopAndSave(WidgetTester tester) async {
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, () => k('vocal-take').evaluate().isNotEmpty);
  }

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: the sound side: pedals, controls, amp, library, output sound; the tool row', (tester) async {
        await open(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        expect(k('guitar-sound'), findsOneWidget);
        expect(k('guitar-instrument'), findsNothing, reason: 'the old "instrument" button is the tool row\'s "device settings"');
        // the tool row: Sound | Record, the instrument, its level, listen, device settings
        for (final key in const ['guitar-view-sound', 'guitar-view-record', 'guitar-device-name', 'guitar-input-level', 'guitar-listen', 'guitar-device']) {
          expect(find.descendant(of: k('desktop-tool-row'), matching: k(key)), findsOneWidget, reason: key);
        }
        expect(tester.widget<Text>(k('guitar-device-name')).data, 'Scarlett Solo', reason: 'the device chosen last time');
        expect(find.descendant(of: k('desktop-tool-row'), matching: find.text(ko ? '연결한 악기' : 'Instrument')), findsOneWidget);
        expect(find.descendant(of: k('guitar-device'), matching: find.text(ko ? '장치 설정' : 'Device settings')), findsOneWidget);
        expect(engine.opens, isEmpty, reason: 'nothing is opened by showing the screen');
        // the board's parts
        for (final key in const ['board-drop', 'select-amp', 'library-reverb', 'guitar-output-sound', 'guitar-go-record']) {
          expect(k(key), findsOneWidget, reason: key);
        }
        expect(find.text(ko ? '나올 소리' : 'Output sound'), findsOneWidget);
        expect(find.text(ko ? '기타 앰프' : 'Guitar amp'), findsOneWidget);
        expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).folded, isTrue);
        if (size.height >= 720) {
          expect(k('guitar-rig'), findsOneWidget, reason: 'no scrolling: the amp takes the height that is left');
          expect(tester.getRect(k('select-amp')).bottom, lessThanOrEqualTo(size.height));
          expect(tester.getRect(k('guitar-go-record')).bottom, lessThanOrEqualTo(size.height));
          expect(tester.getRect(k('select-amp')).height, greaterThan(80));
        }
        // the output sound: the amp, the others coming later
        await tester.tap(k('guitar-output-sound'));
        await tester.pumpAndSettle();
        expect(k('guitar-output-list'), findsOneWidget);
        expect(find.text(ko ? '바이올린' : 'Violin'), findsOneWidget);
        expect(find.text(ko ? '준비 중' : 'Coming later'), findsNWidgets(3));
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('"listen" turns the engine on and off; the level moves while it is on', (tester) async {
    await open(tester);
    double level() => tester.widget<FractionallySizedBox>(find.descendant(of: k('guitar-input-level'), matching: find.byType(FractionallySizedBox))).widthFactor!;
    expect(level(), 0);
    await tester.tap(k('guitar-listen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(engine.opens, [(0, 0)], reason: 'the chosen input, to the chosen output');
    expect(find.descendant(of: k('guitar-listen'), matching: find.text('듣는 중')), findsOneWidget);
    expect(level(), greaterThan(0));
    await tester.tap(k('guitar-listen'));
    await tester.pump();
    expect(engine.stops, 1);
    expect(level(), 0);
    expect(find.descendant(of: k('guitar-listen'), matching: find.text('듣기')), findsOneWidget);
  });

  uiTest('device settings: the devices, listening and the levels; no recording there', (tester) async {
    LoopPrefs.instance.guitarInputName = '';
    LoopPrefs.instance.guitarOutputName = '';
    await open(tester);
    expect(tester.widget<Text>(k('guitar-device-name')).data, '악기를 골라 주세요');
    await tester.tap(k('guitar-device'));
    await tester.pumpAndSettle();
    expect(k('guitar-settings'), findsOneWidget);
    expect(find.descendant(of: k('guitar-settings'), matching: find.text('장치 설정')), findsOneWidget);
    expect(find.text('이 구간 녹음'), findsNothing);
    expect(find.text('입력 확인'), findsOneWidget);
    expect(find.text('선택한 출력으로 듣기'), findsOneWidget);
    // pick the input: it is remembered
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scarlett Solo').last);
    await tester.pumpAndSettle();
    await settleIo(tester);
    expect(LoopPrefs.instance.guitarInputName, 'Scarlett Solo');
    await tester.tap(k('return-guitar-board'));
    await tester.pumpAndSettle();
    expect(k('guitar-settings'), findsNothing);
    expect(tester.widget<Text>(k('guitar-device-name')).data, 'Scarlett Solo');
    expect(errors, isEmpty);
  });

  uiTest('record: count-in, the take, into the song at once; again replaces it; one undo', (tester) async {
    await open(tester);
    await toRecord(tester);
    expect(label(tester), '녹음');
    // the record side's tools: no autotune, no MIDI; the whole song is off
    for (final key in const ['guitar-range-section', 'guitar-range-song', 'guitar-edit', 'guitar-sound-chip', 'guitar-clear']) {
      expect(find.descendant(of: k('desktop-tool-row'), matching: k(key)), findsOneWidget, reason: key);
    }
    expect(k('vocal-convert'), findsNothing);
    expect(k('vocal-autotune'), findsNothing);
    expect(on(tester, 'guitar-range-song'), isFalse);
    expect(on(tester, 'guitar-edit'), isFalse);
    expect(on(tester, 'guitar-clear'), isFalse);
    expect(find.descendant(of: k('guitar-sound-chip'), matching: find.text('기타 앰프 · 페달 0개')), findsOneWidget);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    expect(engine.opens, hasLength(1), reason: 'the take turns the engine on');
    expect(label(tester), '취소');
    expect(engine.records, 0);
    await countIn(tester);
    expect(engine.records, 1);
    expect(label(tester), '그만');
    commands(tester).play();
    await tester.pump(const Duration(milliseconds: 200));
    expect(k('vocal-live'), findsOneWidget, reason: 'Space does not stop the take');
    await stopAndSave(tester);
    expect(find.byType(Dialog), findsNothing, reason: 'no "save to song" question');
    expect(clips(tester), hasLength(1));
    expect(clips(tester).single.origPath, isNotNull, reason: 'the dry take is kept beside the processed one');
    expect(label(tester), '다시 녹음');
    expect(on(tester, 'guitar-edit'), isTrue);
    expect(on(tester, 'guitar-clear'), isTrue);
    expect(engine.opens, hasLength(2), reason: 'listening goes on after the take');
    final first = clips(tester).single.path;
    // again
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await countIn(tester);
    await stopAndSave(tester);
    expect(clips(tester), hasLength(1), reason: 'replaced, not stacked');
    expect(clips(tester).single.path, isNot(first));
    commands(tester).undo();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(clips(tester).single.path, first);
    // delete
    await tester.tap(k('guitar-clear'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(clips(tester), isEmpty);
    expect(errors, isEmpty);
  });

  uiTest('the top bar button and R record from the sound side; a cancelled count-in changes nothing', (tester) async {
    await open(tester);
    expect(k('top-record'), findsOneWidget);
    await tester.tap(k('top-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(VocalRecordSurface), findsOneWidget, reason: 'over to the record side');
    expect(k('vocal-countin'), findsOneWidget);
    expect(on(tester, 'guitar-view-sound'), isFalse, reason: 'locked while the take runs');
    commands(tester).record();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(k('vocal-countin'), findsNothing);
    expect(engine.records, 0);
    expect(clips(tester), isEmpty);
    await tester.pump(const Duration(seconds: 3));
    expect(engine.records, 0, reason: 'the cancelled count-in never starts a take');
  });

  uiTest('no instrument chosen: record opens the device settings and says why', (tester) async {
    LoopPrefs.instance.guitarInputName = '';
    LoopPrefs.instance.guitarOutputName = '';
    await open(tester);
    await toRecord(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pumpAndSettle();
    expect(k('guitar-settings'), findsOneWidget);
    expect(find.text('연결한 악기를 먼저 골라 주세요.'), findsOneWidget);
    expect(engine.opens, isEmpty);
    expect(k('vocal-countin'), findsNothing);
  });

  uiTest('the audio connection is lost during a take: the take is dropped and the box says so', (tester) async {
    await open(tester);
    await toRecord(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await countIn(tester);
    engine.disconnected = true;
    await tester.pump(const Duration(milliseconds: 200));
    expect(k('vocal-error'), findsOneWidget);
    expect(tester.widget<Text>(k('vocal-error-text')).data, '오디오 연결이 끊겨서 녹음을 멈췄어요');
    expect(clips(tester), isEmpty);
    engine.disconnected = false;
    await tester.tap(k('vocal-error-close'));
    await tester.pump();
    expect(k('vocal-error'), findsNothing);
    expect(label(tester), '녹음');
  });
}
