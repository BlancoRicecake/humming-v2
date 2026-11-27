// ui-010 D-2 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "넷째
// 회차" › "D-2 소리 바꾸기"): changing a recorded sound on the desktop editor.
// The controls of the review window (cut lines, pitch, speed, tone, level,
// reverse, fade out, reverb, reset) and what is kept; the menu of a library
// sound (change it again, rename, delete) and what it does to the song's
// pads; a sound from a file. A fake recorder, a silent synth, no file window.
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
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/mp3_encoder.dart';
import 'package:humming/looptap/music/my_sound_edit.dart';
import 'package:humming/looptap/music/my_sound_file.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

const _sr = 44100;

class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Half a second of nothing, a 0.4 s knock, a second of nothing — or, when
/// [silent], nothing at all.
class _Recorder extends RecordPlatform with MockPlatformInterfaceMixin {
  bool permission = true;
  bool silent = false;
  bool failStart = false;
  int starts = 0, stops = 0;
  String? path;
  RecordConfig? config;

  static Uint8List take({required bool silent}) {
    final pcm = Int16List((_sr * 1.9).round());
    if (!silent) {
      for (var i = 0; i < _sr * .4; i++) {
        pcm[_sr ~/ 2 + i] = (math.sin(2 * math.pi * 180 * i / _sr) * math.exp(-i / (.15 * _sr)) * 24000).round();
      }
    }
    return wavOfPcm16(pcm);
  }

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async => permission;
  @override
  Future<bool> isEncoderSupported(String id, AudioEncoder encoder) async => true;
  @override
  Future<void> start(String id, RecordConfig config, {required String path}) async {
    if (failStart) throw Exception('no device');
    starts++;
    this.path = path;
    this.config = config;
    File(path).writeAsBytesSync(take(silent: silent));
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
  final List<Song> saved = [];
  @override
  Future<void> upsert(Song song) async => saved.add(song);
  @override
  bool get loaded => true;
  @override
  Future<void> sweepVocals() async {}
}

const sixPads = ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];

void main() {
  late Directory root;
  late RecordPlatform originalRecord;
  late PathProviderPlatform originalPaths;
  late _Recorder recorder;
  late _Store store;
  final errors = <String>[];
  final plays = <String>[];
  final library = MySoundLibrary.instance;
  // the editor's audio channels: answered with nothing (the tests let the
  // real event loop run, where an unanswered channel is an error)
  final channels = <String>[
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  setUp(() async {
    useOfflineTestFonts();
    SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1);
    root = await Directory.systemTemp.createTemp('humtrack_my_sound_');
    originalRecord = RecordPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    recorder = _Recorder();
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    library.debugUseFolder(null);
    PadSoundNames.forgetAll();
    MySoundKit.instance.debugReset();
    plays.clear();
    MySoundKit.debugOnPlay = (what, channel, velocity) => plays.add(what);
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    store = _Store();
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
    MySoundKit.debugOnPlay = null;
    MySoundKit.instance.debugReset();
    library.debugUseFolder(null);
    MySoundHost.reset();
    Mp3Encoder.debugDecode = null;
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    RecordPlatform.instance = originalRecord;
    PathProviderPlatform.instance = originalPaths;
    SynthEngine().debugUseMidiPro(null);
    LoopStorage.rootOverride = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    // the preferences file may still be being written (the tests let the
    // real event loop run): wait for it instead of failing on Windows
    for (var attempt = 0; ; attempt++) {
      try {
        await root.delete(recursive: true);
        break;
      } on FileSystemException {
        if (attempt >= 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> open(
    WidgetTester tester, {
    String locale = 'en',
    Size size = const Size(1280, 720),
    List<String>? kinds,
    Map<String, String> padSounds = const {},
    String track = 'beatDec',
  }) async {
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['beatDec'] = TrackData(
        drums: [
          DrumNote(kind: (kinds ?? sixPads).first, step: 0, velocity: 100),
          DrumNote(kind: 'shaker', step: 4, velocity: 90),
        ],
        drumKinds: kinds,
      );
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(
            song: Song(
              id: 'pads',
              title: 'Desk',
              bpm: 120,
              bars: 2,
              key: 'C',
              scale: 'major',
              sections: [sec],
              padSounds: padSounds,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, track);
    await tester.pumpAndSettle();
  }

  void editorTest(String description, WidgetTesterCallback body) {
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
        // real file work (the preferences file) only moves inside runAsync:
        // let it finish, or its open file outlives the test
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump();
        }
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  DrumGrid grid(WidgetTester tester) => tester.widget<DrumGrid>(find.byType(DrumGrid));
  List<String> rows(WidgetTester tester) => [for (final s in grid(tester).specs) s.kind];
  List<String> notes(WidgetTester tester) => [for (final n in grid(tester).notes) '${n.kind}@${n.step}']..sort();
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  String textOf(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;
  List<String> textsUnder(WidgetTester tester, String key) => [
    for (final t in tester.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text))))
      if (t.data != null) t.data!,
  ];

  /// Opens the pad sound window of the first pad on its "my sounds" tab.
  Future<void> openMine(WidgetTester tester, {String pad = 'clap'}) async {
    await tester.tap(k('pad-sound-L-$pad'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-mine'));
    await tester.pumpAndSettle();
  }

  /// After a recording window has closed: the recorder package finishes its
  /// clean-up on the real event loop, not on the tester's clock, and every
  /// recorder waits behind it. Give it that turn.
  Future<void> recorderGone(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  /// "Record", [seconds] of recording, "stop": the review window is up.
  Future<void> record(WidgetTester tester, {double seconds = 1.2}) async {
    await tester.tap(k('my-sound-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200)); // the window's fade
    await tester.pump(Duration(milliseconds: (seconds * 1000).round()));
    await tester.tap(k('my-sound-recorder-stop'));
    await tester.pump();
    await tester.pumpAndSettle();
    await recorderGone(tester);
  }

  Slider slider(WidgetTester tester, String key) => tester.widget<Slider>(k(key));

  /// Moves a slider to [value] and lets go (the sound is made again).
  Future<void> slide(WidgetTester tester, String key, double value) async {
    slider(tester, key).onChanged!(value);
    await tester.pump();
    slider(tester, key).onChangeEnd!(value);
    await tester.pump();
  }

  /// Opens the menu of library sound [id] and picks [item].
  Future<void> menu(WidgetTester tester, String id, String item) async {
    await tester.tap(k('my-sound-more-$id'));
    await tester.pumpAndSettle();
    await tester.tap(k('my-sound-menu-$item'));
    await tester.pumpAndSettle();
  }

  Int16List tone(double seconds, {double hz = 300}) => Int16List.fromList([
    for (var i = 0; i < (seconds * _sr).round(); i++) (math.sin(2 * math.pi * hz * i / _sr) * 16000).round(),
  ]);

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: the controls change the sound that is kept; "reset" brings the take back', (tester) async {
      final ko = locale == 'ko';
      await open(tester, locale: locale);
      await openMine(tester);
      await record(tester);
      // the box, as the take came in
      expect(
        textsUnder(tester, 'my-sound-change'),
        ko
            ? ['소리 바꾸기', '처음으로', '음높이', '0', '빠르기', '×1.0', '톤', '보통', '크기', '0dB', '거꾸로', '끝을 서서히', '울림']
            : ['Change the sound', 'Reset', 'Pitch', '0', 'Speed', '×1.0', 'Tone', 'Normal', 'Level', '0dB', 'Reverse', 'Fade out', 'Reverb'],
      );
      expect(tester.widget<TextButton>(k('my-sound-reset')).onPressed, isNull, reason: 'nothing to reset yet');
      expect(textOf(tester, 'my-sound-review-note'), ko ? '앞뒤 조용한 부분을 잘랐어요 · 0.4초' : 'The quiet ends were cut off · 0.4 s');

      await slide(tester, 'my-sound-pitch', 3);
      expect(textOf(tester, 'my-sound-pitch-value'), '+3');
      expect(textOf(tester, 'my-sound-review-note'), ko ? '길이 · 0.4초' : 'Length · 0.4 s', reason: 'pitch alone keeps the length');
      await slide(tester, 'my-sound-speed', 15);
      expect(textOf(tester, 'my-sound-speed-value'), '×1.5');
      expect(textOf(tester, 'my-sound-review-note'), ko ? '길이 · 0.3초' : 'Length · 0.3 s');
      await slide(tester, 'my-sound-speed', 3);
      expect(textOf(tester, 'my-sound-speed-value'), '×0.65');
      await slide(tester, 'my-sound-tone', -.5);
      expect(textOf(tester, 'my-sound-tone-value'), ko ? '먹먹하게' : 'Muffled');
      await slide(tester, 'my-sound-tone', .3);
      expect(textOf(tester, 'my-sound-tone-value'), ko ? '또렷하게' : 'Clear');
      await slide(tester, 'my-sound-level', -4);
      expect(textOf(tester, 'my-sound-level-value'), '−4dB');
      for (final toggle in const ['my-sound-reverse', 'my-sound-fade-out', 'my-sound-reverb']) {
        await tester.tap(k(toggle));
        await tester.pump();
      }
      // 0.433 s at ×0.65, plus the 0.9 s of the reverb
      expect(textOf(tester, 'my-sound-review-note'), ko ? '길이 · 1.6초' : 'Length · 1.6 s');
      await tester.tap(k('my-sound-review-play'));
      await tester.pump();
      expect(plays, ['preview']);
      expect(errors, isEmpty);

      await tester.tap(k('my-sound-review-keep'));
      await tester.pumpAndSettle();
      final sound = library.sounds.single;
      const expected = MySoundEdit(pitch: 3, speed: .65, tone: .3, gainDb: -4, reverse: true, fadeOut: true, reverb: true);
      final edit = MySoundEdit.fromJson(sound.edit)!;
      expect(edit.copyWith(start: 0, end: 1), expected);
      final recording = library.readSource(sound.id)!;
      expect(recording.length, (_sr * 1.9).round(), reason: 'the whole take is kept beside it');
      expect(library.read(sound.id), renderMySound(recording, edit), reason: 'what was kept is what the values give');
      expect(sound.ms, inInclusiveRange(1550, 1600));
      expect(rows(tester).first, sound.kind);
      await tester.tap(k('pad-sound-close'));
      await tester.pumpAndSettle();
    });
  }

  editorTest('"reset" brings back the take; the cut lines are dragged, never closer than 20 ms', (tester) async {
    await open(tester);
    await openMine(tester);
    await record(tester);
    await slide(tester, 'my-sound-pitch', -5);
    await tester.tap(k('my-sound-reverb'));
    await tester.pump();
    expect(tester.widget<TextButton>(k('my-sound-reset')).onPressed, isNotNull);
    await tester.tap(k('my-sound-reset'));
    await tester.pump();
    expect(textOf(tester, 'my-sound-pitch-value'), '0');
    expect(textOf(tester, 'my-sound-review-note'), 'The quiet ends were cut off · 0.4 s');
    expect(tester.widget<TextButton>(k('my-sound-reset')).onPressed, isNull);

    // the end line, to the left: a shorter sound
    final wave = tester.getRect(k('my-sound-review-wave'));
    final perSecond = (wave.width - 24) / 1.9;
    await tester.drag(k('my-sound-cut-end'), Offset(-perSecond * .2, 0));
    await tester.pump();
    expect(textOf(tester, 'my-sound-review-note'), 'Length · 0.2 s');
    // the start line far past the end line: it stops 20 ms before it
    await tester.drag(k('my-sound-cut-start'), Offset(perSecond * 1.5, 0));
    await tester.pump();
    expect(textOf(tester, 'my-sound-review-note'), 'Length · 0.0 s');
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    final sound = library.sounds.single;
    expect(sound.ms, inInclusiveRange(18, 24));
    final edit = MySoundEdit.fromJson(sound.edit)!;
    expect((edit.end - edit.start) * 1.9, closeTo(.02, .004));
    expect(errors, isEmpty);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
  });

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: "change it again" opens on the kept values; the song\'s pads move to the new sound; one undo', (tester) async {
      final ko = locale == 'ko';
      final recording = Int16List((_sr * 1.5).round())..setAll(_sr ~/ 2, tone(.5));
      final first = firstEditOf(recording)!.copyWith(pitch: 2, reverb: true);
      final old = library.add(name: '박수', pcm: renderMySound(recording, first), source: recording, edit: first.toJson());
      final other = library.add(name: '문', pcm: tone(.2));
      await open(tester, locale: locale, kinds: [old.kind, 'shaker', other.kind], padSounds: {old.id: '박수', other.id: '문'});
      await tester.tap(k('pad-sound-L-shaker'));
      await tester.pumpAndSettle();
      await tester.tap(k('pad-sound-mine'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: k('my-sound-more-${old.id}'), matching: find.byType(PopupMenuButton<String>)), findsNothing);
      await tester.tap(k('my-sound-more-${old.id}'));
      await tester.pumpAndSettle();
      expect(
        [for (final item in const ['again', 'rename', 'delete']) textsUnder(tester, 'my-sound-menu-$item').single],
        ko ? ['다시 바꾸기', '이름 바꾸기', '지우기'] : ['Change again', 'Rename', 'Delete'],
      );
      await tester.tap(k('my-sound-menu-again'));
      await tester.pumpAndSettle();

      // the window, on the values it was made with
      expect(textOf(tester, 'my-sound-review-title'), ko ? '소리 다시 바꾸기' : 'Change the sound again');
      expect(textOf(tester, 'my-sound-pitch-value'), '+2');
      expect(k('my-sound-review-name'), findsNothing);
      expect(k('my-sound-review-again'), findsNothing);
      expect(find.descendant(of: k('my-sound-review-keep'), matching: find.text(ko ? '이대로 바꾸기' : 'Change it')), findsOneWidget);
      expect(textOf(tester, 'my-sound-review-note'), ko ? '길이 · 1.4초' : 'Length · 1.4 s');
      await slide(tester, 'my-sound-pitch', -3);
      await tester.tap(k('my-sound-reverb'));
      await tester.pump();
      await tester.tap(k('my-sound-review-keep'));
      await tester.pumpAndSettle();

      // a new sound in the old one's place, with its name and recording
      expect(library.sounds.map((s) => s.name), ['문', '박수']);
      final next = library.sounds.last;
      expect(next.id, isNot(old.id));
      expect(MySoundEdit.fromJson(next.edit), first.copyWith(pitch: -3, reverb: false));
      expect(library.readSource(next.id), recording);
      expect(library.readSource(old.id), isNull);
      expect(library.read(next.id), renderMySound(recording, MySoundEdit.fromJson(next.edit)!));
      expect(library.hasFile(old.id), isTrue, reason: 'this song played it: an undo may bring it back');
      // the song: the pad and its notes moved over
      expect(rows(tester), [next.kind, 'shaker', other.kind]);
      expect(notes(tester), ['${next.kind}@0', 'shaker@4']);
      expect(textsUnder(tester, 'my-sound-${next.id}').first, '박수');
      expect(k('my-sound-${old.id}'), findsNothing);
      // the second pad still cannot take the first pad's sound
      await tester.tap(k('my-sound-${next.id}'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(rows(tester), [next.kind, 'shaker', other.kind]);
      await tester.tap(k('pad-sound-close'));
      await tester.pumpAndSettle();
      commands(tester).save();
      await tester.pumpAndSettle();
      expect(store.saved.last.padSounds, {next.id: '박수', other.id: '문'});
      // one step back: the pad has the sound as it was
      commands(tester).undo();
      await tester.pumpAndSettle();
      expect(rows(tester), [old.kind, 'shaker', other.kind]);
      expect(notes(tester), ['${old.kind}@0', 'shaker@4']);
      expect(MySoundKit.instance.has(old.kind), isTrue);
      expect(errors, isEmpty);
    });
  }

  editorTest('a sound no song plays is replaced with nothing left behind; one without a recording starts from itself', (tester) async {
    final recording = Int16List((_sr * 1.2).round())..setAll(_sr ~/ 4, tone(.4));
    final first = firstEditOf(recording)!;
    final old = library.add(name: 'spare', pcm: renderMySound(recording, first), source: recording, edit: first.toJson());
    final bare = library.add(name: 'bare', pcm: tone(.3));
    await open(tester);
    await openMine(tester);
    await menu(tester, old.id, 'again');
    await tester.tap(k('my-sound-reverse'));
    await tester.pump();
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    expect(library.hasFile(old.id), isFalse);
    expect(library.sounds.map((s) => s.name), ['bare', 'spare']);
    expect(rows(tester), sixPads, reason: 'no pad had it');

    await menu(tester, bare.id, 'again');
    expect(textOf(tester, 'my-sound-review-note'), 'Length · 0.3 s', reason: 'the whole sound, nothing cut off');
    await slide(tester, 'my-sound-level', -6);
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    final next = library.sounds.first;
    expect(next.name, 'bare');
    expect(library.readSource(next.id), tone(.3), reason: 'what it was is its recording from here on');
    expect(library.hasFile(bare.id), isFalse);
    // cancelling changes nothing
    await menu(tester, next.id, 'again');
    await tester.tap(k('my-sound-reverb'));
    await tester.pump();
    await tester.tap(k('my-sound-review-cancel'));
    await tester.pumpAndSettle();
    expect(library.sounds.first.id, next.id);
    expect(errors, isEmpty);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
  });

  editorTest('rename: the list, the pad and the saved song; delete: the list only, the pad keeps its sound', (tester) async {
    final used = library.add(name: 'knock', pcm: tone(.3));
    final spare = library.add(name: 'spare', pcm: tone(.2));
    await open(tester, kinds: [used.kind, 'shaker'], padSounds: {used.id: 'knock'});
    await tester.tap(k('pad-sound-L-${used.kind}'));
    await tester.pumpAndSettle();
    await menu(tester, used.id, 'rename');
    expect(k('my-sound-rename'), findsOneWidget);
    expect(tester.widget<TextField>(k('my-sound-rename-name')).controller!.text, 'knock');
    await tester.enterText(k('my-sound-rename-name'), '문 두드림');
    await tester.tap(k('my-sound-rename-save'));
    await tester.pumpAndSettle();
    expect(library.byId(used.id)!.name, '문 두드림');
    expect(textsUnder(tester, 'my-sound-${used.id}').first, '문 두드림');
    expect(textsUnder(tester, 'drum-row-${used.kind}').first, '문 두드림');
    // an empty name, or cancel: as it was
    await menu(tester, spare.id, 'rename');
    await tester.enterText(k('my-sound-rename-name'), '   ');
    await tester.tap(k('my-sound-rename-save'));
    await tester.pumpAndSettle();
    await menu(tester, spare.id, 'rename');
    await tester.enterText(k('my-sound-rename-name'), 'other');
    await tester.tap(k('my-sound-rename-cancel'));
    await tester.pumpAndSettle();
    expect(library.byId(spare.id)!.name, 'spare');

    // delete: asks first
    await menu(tester, spare.id, 'delete');
    expect(
      textsUnder(tester, 'my-sound-delete').first,
      'Delete "spare" from my sounds? Songs that use it keep playing it.',
    );
    await tester.tap(k('my-sound-delete-cancel'));
    await tester.pumpAndSettle();
    expect(library.sounds, hasLength(2));
    await menu(tester, spare.id, 'delete');
    await tester.tap(k('my-sound-delete-ok'));
    await tester.pumpAndSettle();
    expect(library.sounds.single.id, used.id);
    expect(library.hasFile(spare.id), isFalse, reason: 'no song played it');
    expect(k('my-sound-${spare.id}'), findsNothing);
    // the pad's own sound: off the list, still on the pad, still playing
    await menu(tester, used.id, 'delete');
    await tester.tap(k('my-sound-delete-ok'));
    await tester.pumpAndSettle();
    expect(library.sounds, isEmpty);
    expect(library.hasFile(used.id), isTrue);
    expect(textsUnder(tester, 'my-sound-${used.id}'), ['문 두드림', 'Only in this song', 'Add to my sounds']);
    expect(k('my-sound-more-${used.id}'), findsNothing, reason: 'no menu on a sound only the song has');
    expect(rows(tester), [used.kind, 'shaker']);
    expect(MySoundKit.instance.has(used.kind), isTrue);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    commands(tester).save();
    await tester.pumpAndSettle();
    expect(store.saved.last.padSounds, {used.id: '문 두드림'});
    expect(errors, isEmpty);
  });

  editorTest('from a file: a WAV (the first five seconds, any rate, stereo), an MP3 through the decoder, a file that cannot be read', (tester) async {
    // eight seconds, 22.05 kHz, stereo
    final stereo = Float32List(22050 * 8);
    for (var i = 0; i < stereo.length; i++) {
      stereo[i] = .4 * math.sin(2 * math.pi * 330 * i / 22050);
    }
    final long = File('${root.path}/빗소리.wav')..writeAsBytesSync(encodeWavStereo16(stereo, stereo, 22050));
    final asked = <String>[];
    String? answer = long.path;
    MySoundHost.pickAudio = (label) async {
      asked.add(label);
      return answer;
    };
    await open(tester);
    await openMine(tester);
    await tester.tap(k('my-sound-file'));
    await tester.pumpAndSettle();
    expect(asked, ['Sound files']);
    expect(k('my-sound-review'), findsOneWidget);
    expect(textOf(tester, 'my-sound-review-note'), 'Only the first 5 seconds of the file were taken');
    expect(tester.widget<TextField>(k('my-sound-review-name')).controller!.text, '빗소리');
    expect(find.descendant(of: k('my-sound-review-again'), matching: find.text('Another file')), findsOneWidget);
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    final sound = library.sounds.single;
    expect(sound.name, '빗소리');
    expect(sound.ms, 5000);
    expect(library.read(sound.id)!.length, _sr * 5);
    expect(rows(tester).first, sound.kind);

    // "another file" asks again; cancelling the file window ends it
    await tester.tap(k('my-sound-file'));
    await tester.pumpAndSettle();
    answer = null;
    await tester.tap(k('my-sound-review-again'));
    await tester.pumpAndSettle();
    expect(asked, hasLength(3));
    expect(k('my-sound-review'), findsNothing);
    expect(library.sounds, hasLength(1));

    // an MP3: through the decoder (a stand-in here)
    final decoded = <String>[];
    Mp3Encoder.debugDecode = (mp3, wav, {maxSeconds = 30}) async {
      decoded.add('$mp3 $maxSeconds');
      File(wav).writeAsBytesSync(wavOfPcm16(Int16List((_sr * 1.5).round())..setAll(_sr ~/ 2, tone(.3))));
    };
    final mp3 = '${root.path}/clap.mp3';
    File(mp3).writeAsStringSync('not really an mp3');
    answer = mp3;
    await tester.tap(k('my-sound-file'));
    await tester.pumpAndSettle();
    expect(decoded, ['${root.path}/clap.mp3 6']);
    expect(textOf(tester, 'my-sound-review-note'), 'The quiet ends were cut off · 0.3 s');
    expect(tester.widget<TextField>(k('my-sound-review-name')).controller!.text, 'clap');
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    expect(library.sounds.first.name, 'clap');
    expect(Directory(root.path).listSync().where((f) => f.path.contains('humtrack_padsound_')), isEmpty, reason: 'the decoded temp file is gone');

    // a file that is not audio
    final notAudio = '${root.path}/notes.wav';
    File(notAudio).writeAsStringSync('hello');
    answer = notAudio;
    await tester.tap(k('my-sound-file'));
    await tester.pumpAndSettle();
    expect(k('my-sound-review'), findsNothing);
    expect(textOf(tester, 'my-sound-file-bad'), "This file can't be read. Pick a 16-bit WAV or an MP3.");
    expect(library.sounds, hasLength(2));
    // … and the note goes when something else is tried
    answer = null;
    await tester.tap(k('my-sound-file'));
    await tester.pumpAndSettle();
    expect(k('my-sound-file-bad'), findsNothing);
    expect(errors, isEmpty);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
  });

  for (final size in const [Size(1264, 681), Size(960, 600)]) {
    editorTest('the window with every control fits ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      for (final locale in const ['ko', 'en']) {
        await open(tester, locale: locale, size: size);
        await openMine(tester);
        await record(tester);
        final box = tester.getRect(k('my-sound-review'));
        expect(box.top, greaterThanOrEqualTo(20), reason: locale);
        if (size.height > 650) {
          expect(box.bottom, lessThanOrEqualTo(size.height - 20), reason: '$locale: no scrolling');
        }
        expect(tester.getRect(k('my-sound-change')).right, lessThanOrEqualTo(box.right + .5));
        await tester.ensureVisible(k('my-sound-review-keep'));
        await tester.pump();
        expect(tester.getRect(k('my-sound-review-keep')).bottom, lessThanOrEqualTo(size.height));
        await tester.tap(k('my-sound-review-cancel'));
        await tester.pumpAndSettle();
        await tester.tap(k('pad-sound-close'));
        await tester.pumpAndSettle();
        expect(errors, isEmpty, reason: locale);
      }
    });
  }
}
