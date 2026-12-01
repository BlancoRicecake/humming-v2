// ui-010 E-2 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "E-2 보컬
// 소리 화면"): the "sound" side of the desktop vocal screen. Sound | Record,
// eight preset cards, autotune (off / natural / strong), the effects as
// chips with "add effect", "back to the original take", the preview row and
// "go and record"; the device settings (the microphone, the backing switch).
// A sound picked before recording goes on the next take.
//
// The real editor, a recorder that writes a WAV made in code, and a renderer
// that passes the audio through and remembers what it was asked for: no
// microphone, no server.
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
import 'package:humming/looptap/music/vocal_fx.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/sheets/vocal_record_modal.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_record_surface.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_sound_surface.dart';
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
  final List<RecordConfig> configs = [];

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
    configs.add(config);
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
  Future<List<InputDevice>> listInputDevices(String id) async => const [
    InputDevice(id: 'usb', label: 'USB Mic'),
    InputDevice(id: 'built', label: 'Built-in'),
  ];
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
  final errors = <String>[];
  // what the renderer was asked to put on, one list a render
  final rendered = <List<String>>[];
  var failRender = false;
  final channels = <String>[
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_vocal_sound_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    rendered.clear();
    failRender = false;
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.humMicId.value = '';
    LoopPrefs.instance.humMicLabel.value = '';
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugVocalFxRenderer =
        (songId, sectionId) => VocalFxRenderer(
          read: (path) => File(LoopStorage.resolveVocal(path)).readAsBytes(),
          process: (audio, fx) async {
            if (failRender) throw const FormatException('offline');
            rendered.last.add(fx.type);
            return audio;
          },
          persist: (bytes) async => (await LoopStorage.saveVocalBytes(bytes, songId, sectionId, suffix: '_fx'))!,
        );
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
    EditScreen.debugVocalFxRenderer = null;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.humMicId.value = '';
    LoopPrefs.instance.humMicLabel.value = '';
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
            song: Song(id: 'vocalsound', title: 'Desk', bpm: 120, bars: 1, key: 'C', scale: 'major', sections: [Section(id: 'A', name: 'A', bars: 1)]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, 'vocal');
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
  List<VocalClip> clips(WidgetTester tester) => sections(tester).single.tracks['vocal']!.effectiveClips;
  List<String> fx(WidgetTester tester) => [for (final f in clips(tester).single.fx) f.type];
  VocalSoundSurface sound(WidgetTester tester) => tester.widget<VocalSoundSurface>(find.byType(VocalSoundSurface));
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));

  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 150 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
  }

  /// A take, from the record side.
  Future<void> record(WidgetTester tester) async {
    rendered.add([]);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await settleIo(tester);
    for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    expect(k('vocal-live'), findsOneWidget);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, () => k('vocal-take').evaluate().isNotEmpty);
  }

  Future<void> toSound(WidgetTester tester) async {
    await tester.tap(k('vocal-view-sound'));
    await tester.pumpAndSettle();
    expect(find.byType(VocalSoundSurface), findsOneWidget);
  }

  /// A change on the sound side, and the render it starts.
  Future<void> change(WidgetTester tester, Future<void> Function() act) async {
    rendered.add([]);
    await act();
    await tester.pump();
    await waitFor(tester, () => !sound(tester).busy);
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: Sound | Record; the sound side folds the track list and shows everything', (tester) async {
        await open(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        // the record side comes first
        expect(find.byType(VocalRecordSurface), findsOneWidget);
        expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).folded, isFalse);
        expect(find.descendant(of: k('vocal-view-sound'), matching: find.text(ko ? '소리' : 'Sound')), findsOneWidget);
        await toSound(tester);
        expect(find.byType(VocalRecordSurface), findsNothing);
        expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).folded, isTrue, reason: 'the sound side folds the track list');
        expect(LoopPrefs.instance.editTracksFolded.value, isFalse, reason: 'its own fold, not the saved one');
        // eight presets, autotune, effects, the preview row
        for (final id in const ['clean', 'warm', 'double', 'choral', 'phone', 'cassette', 'robot', 'underwater']) {
          expect(k('vocal-preset-$id'), findsOneWidget);
        }
        expect(find.text(ko ? '따뜻한 보컬' : 'Warm vocal'), findsOneWidget);
        for (final key in const ['vocal-autotune-off', 'vocal-autotune-natural', 'vocal-autotune-strong', 'vocal-fx-add', 'vocal-fx-amount', 'vocal-preview', 'vocal-go-record', 'vocal-device']) {
          expect(k(key), findsOneWidget, reason: key);
        }
        expect(find.text(ko ? '녹음하러 가기' : 'Go and record'), findsOneWidget);
        expect(tester.widget<Text>(k('vocal-presets-hint')).data, ko ? '녹음하면 이 소리가 걸려요' : 'The next recording gets this sound');
        // nothing recorded: no preview
        expect(tester.widget<GestureDetector>(k('vocal-preview')).onTap, isNull);
        // the range and the take tools are the record side's
        expect(k('vocal-range-section'), findsNothing);
        expect(k('vocal-clear'), findsNothing);
        if (size.height >= 720) {
          final scroll = tester.state<ScrollableState>(find.descendant(of: k('vocal-sound'), matching: find.byType(Scrollable)));
          expect(scroll.position.maxScrollExtent, 0, reason: 'everything shows without scrolling');
        }
        // "go and record" = the record side; the list is as it was
        await tester.tap(k('vocal-go-record'));
        await tester.pumpAndSettle();
        expect(find.byType(VocalRecordSurface), findsOneWidget);
        expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).folded, isFalse);
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('a sound picked before recording goes on the next take, and stays when recording again', (tester) async {
    await open(tester);
    await toSound(tester);
    await tester.tap(k('vocal-preset-warm'));
    await tester.pump();
    expect(sound(tester).presetId, 'warm');
    await tester.tap(k('vocal-autotune-natural'));
    await tester.pump();
    expect(sound(tester).autotune, 'natural');
    expect(sound(tester).effects.map((e) => e.type), ['tone', 'saturation', 'deess', 'compressor']);
    expect(rendered, isEmpty, reason: 'nothing to render yet');
    await tester.tap(k('vocal-go-record'));
    await tester.pumpAndSettle();
    await record(tester);
    expect(fx(tester), ['autotune', 'tone', 'saturation', 'deess', 'compressor']);
    expect(rendered.last, ['autotune', 'tone', 'saturation', 'deess', 'compressor']);
    expect(clips(tester).single.fx.first.params['preserveLength'], isTrue, reason: 'the take is aligned to the section');
    expect(clips(tester).single.origPath, isNotNull, reason: 'the take as it was recorded is kept');
    expect(find.descendant(of: k('vocal-sound-chip'), matching: find.text('따뜻한 보컬 · 오토튠')), findsOneWidget);
    // one undo: the take and its sound together
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(clips(tester), isEmpty);
    commands(tester).redo();
    await tester.pumpAndSettle();
    expect(fx(tester), ['autotune', 'tone', 'saturation', 'deess', 'compressor']);
    // again: the sound stays on the new take
    final first = clips(tester).single.origPath;
    await record(tester);
    expect(fx(tester), ['autotune', 'tone', 'saturation', 'deess', 'compressor']);
    expect(clips(tester).single.origPath, isNot(first));
    expect(errors, isEmpty);
  });

  uiTest('with a take: presets, autotune, effects and "back to the original take"; one undo each', (tester) async {
    await open(tester);
    await record(tester);
    expect(fx(tester), isEmpty);
    // the chip of the record side goes to the sound side
    await tester.tap(k('vocal-sound-chip'));
    await tester.pumpAndSettle();
    expect(find.byType(VocalSoundSurface), findsOneWidget);
    expect(tester.widget<Text>(k('vocal-presets-hint')).data, '하나를 고르면 효과가 한 번에 바뀌어요');
    expect(tester.widget<GestureDetector>(k('vocal-preview')).onTap, isNotNull);
    expect(k('vocal-original'), findsNothing);
    final dry = clips(tester).single.path;
    await change(tester, () => tester.tap(k('vocal-preset-clean')));
    expect(fx(tester), ['gate', 'tone', 'deess', 'compressor']);
    expect(sound(tester).presetId, 'clean');
    expect(clips(tester).single.origPath, dry);
    expect(clips(tester).single.path, isNot(dry));
    // autotune goes in front; a preset change keeps it
    await change(tester, () => tester.tap(k('vocal-autotune-strong')));
    expect(fx(tester), ['autotune', 'gate', 'tone', 'deess', 'compressor']);
    expect(clips(tester).single.fx.first.params['strength'], 1.0);
    expect(sound(tester).autotune, 'strong');
    await change(tester, () => tester.tap(k('vocal-preset-phone')));
    expect(fx(tester), ['autotune', 'telephone', 'saturation', 'compressor']);
    await change(tester, () => tester.tap(k('vocal-autotune-off')));
    expect(fx(tester), ['telephone', 'saturation', 'compressor']);
    // add an effect (with the amount), then take the first chip away
    await tester.tap(k('vocal-fx-add'));
    await tester.pumpAndSettle();
    expect(k('vocal-fx-add-list'), findsOneWidget);
    expect(tester.widget<GestureDetector>(k('vocal-fx-add-telephone')).onTap, isNull, reason: 'already on');
    await change(tester, () => tester.tap(k('vocal-fx-add-chorus')));
    expect(fx(tester), ['telephone', 'saturation', 'compressor', 'chorus']);
    expect(clips(tester).single.fx.last.params['mix'], closeTo(.7, .001));
    expect(sound(tester).presetId, isNull, reason: 'not a preset any more');
    await change(tester, () => tester.tap(k('vocal-fx-remove-0')));
    expect(fx(tester), ['saturation', 'compressor', 'chorus']);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(fx(tester), ['telephone', 'saturation', 'compressor', 'chorus'], reason: 'one step a change');
    // back to the original take
    await tester.tap(k('vocal-original'));
    await tester.pump();
    await waitFor(tester, () => clips(tester).single.fx.isEmpty);
    expect(clips(tester).single.path, dry);
    expect(clips(tester).single.origPath, isNull);
    await tester.pumpAndSettle();
    expect(errors, isEmpty);
  });

  uiTest('a sound that cannot be made: it says so and nothing changes', (tester) async {
    await open(tester);
    await record(tester);
    await toSound(tester);
    failRender = true;
    final before = clips(tester).single.path;
    await change(tester, () => tester.tap(k('vocal-preset-robot')));
    expect(fx(tester), isEmpty);
    expect(clips(tester).single.path, before);
    expect(find.text('소리를 바꾸지 못했어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  uiTest('device settings: the microphone (one setting with humming) and the backing switch', (tester) async {
    await open(tester);
    await toSound(tester);
    await tester.tap(k('vocal-device'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-device-dialog'), findsOneWidget);
    expect(find.text('USB Mic'), findsOneWidget);
    expect(find.text('이어폰으로 듣고 있어요'), findsOneWidget);
    await tester.tap(k('vocal-device-mic-0'));
    await tester.pump();
    await settleIo(tester);
    expect(LoopPrefs.instance.humMicId.value, 'usb');
    await tester.tap(k('vocal-device-backing'));
    await tester.pump();
    await settleIo(tester);
    expect(LoopPrefs.instance.vocalBackingOn.value, isTrue);
    await tester.tap(k('vocal-device-close'));
    await tester.pumpAndSettle();
    // the top bar's record on the sound side: over to the record side
    await tester.tap(k('top-record'));
    await tester.pump();
    await settleIo(tester);
    expect(k('vocal-countin'), findsOneWidget);
    final take = tester.widget<VocalTake>(find.byType(VocalTake));
    expect(take.startBacking, isNotNull, reason: 'the backing plays with the switch on');
    for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await settleIo(tester);
    }
    expect(recorder.configs.last.device?.id, 'usb');
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, () => k('vocal-take').evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(errors, isEmpty);
  });
}
