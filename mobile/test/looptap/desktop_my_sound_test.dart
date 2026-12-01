// ui-010 D-1 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "넷째
// 회차"): recording a sound and putting it on a sample pad, on the desktop
// editor. The "my sounds" tab of the pad sound window, the recording window
// (a fake recorder: no microphone), the review window (the quiet ends cut
// off, a name), the pad and its row afterwards, undo, and what the song
// saves. No sound: a silent synth, and the kit's plays are counted.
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
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/services/app_log.dart';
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

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: record → review → on the pad: the pad, its row and its notes are the sound', (tester) async {
      final ko = locale == 'ko';
      await open(tester, locale: locale);
      await openMine(tester);
      // the tab: nothing yet, record, and what comes later is dimmed
      expect(textOf(tester, 'my-sound-empty'), ko ? '아직 없어요. 박수나 목소리를 녹음해 보세요.' : 'Nothing here yet. Record a clap or your voice.');
      expect(find.descendant(of: k('my-sound-record'), matching: find.text(ko ? '녹음하기' : 'Record')), findsOneWidget);
      expect(tester.widget<OutlinedButton>(k('my-sound-file')).onPressed, isNotNull);
      expect(tester.widget<TextButton>(k('my-sound-export')).onPressed, isNull, reason: 'D-3');
      expect(k('pad-sound-kick'), findsNothing, reason: 'the built-in sounds are on the other tab');

      // recording starts at once
      await tester.tap(k('my-sound-record'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(recorder.starts, 1);
      expect(recorder.config!.numChannels, 1);
      expect(textOf(tester, 'my-sound-recorder-title'), ko ? '녹음 중' : 'Recording');
      expect(
        textOf(tester, 'my-sound-recorder-hint'),
        ko ? '패드에 올릴 소리를 내세요. 5초까지 녹음돼요.' : 'Make the sound for the pad. It records up to 5 seconds.',
      );
      await tester.pump(const Duration(milliseconds: 1200));
      final clock = tester.widget<Text>(k('my-sound-recorder-clock')).textSpan!.toPlainText();
      expect(clock, startsWith('0:01.'));
      expect(clock, endsWith(' / 0:05'));
      expect(tester.takeException(), isNull);
      await tester.tap(k('my-sound-recorder-stop'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(recorder.stops, 1);
      expect(File(recorder.path!).existsSync(), isFalse, reason: 'the temp take is gone');
      await recorderGone(tester);

      // the review: the quiet ends are cut off, a default name
      expect(k('my-sound-recorder'), findsNothing);
      expect(k('my-sound-review'), findsOneWidget);
      expect(
        textOf(tester, 'my-sound-review-title'),
        ko ? '들어 보고, 바꾸고, 패드에 올리기' : 'Listen, change it, put it on the pad',
      );
      expect(
        textOf(tester, 'my-sound-review-note'),
        ko ? '앞뒤 조용한 부분을 잘랐어요 · 0.4초' : 'The quiet ends were cut off · 0.4 s',
      );
      final name = tester.widget<TextField>(k('my-sound-review-name')).controller!;
      expect(name.text, ko ? '내 소리 1' : 'My sound 1');
      await tester.tap(k('my-sound-review-play'));
      await tester.pump();
      expect(plays, ['preview']);
      await tester.enterText(k('my-sound-review-name'), '박수');
      await tester.tap(k('my-sound-review-keep'));
      await tester.pumpAndSettle();

      // kept, and on the pad: the pad sound window is still open on it
      final sound = library.sounds.single;
      expect(sound.name, '박수');
      expect(sound.ms, inInclusiveRange(400, 450));
      expect(k('my-sound-review'), findsNothing);
      expect(k('pad-sound-dialog'), findsOneWidget);
      expect(k('my-sound-${sound.id}'), findsOneWidget);
      expect(textsUnder(tester, 'my-sound-${sound.id}'), ['박수', ko ? '0.4초' : '0.4 s']);
      expect(rows(tester), [sound.kind, ...sixPads.sublist(1)]);
      expect(notes(tester), ['${sound.kind}@0', 'shaker@4'], reason: 'the notes of the pad follow');
      expect(plays.last, sound.kind, reason: 'picking it plays it');
      expect(MySoundKit.instance.has(sound.kind), isTrue);
      await tester.tap(k('pad-sound-close'));
      await tester.pumpAndSettle();

      // the pad: the name large, "my sound" under it; the row the same
      expect(textsUnder(tester, 'drum-pad-L-${sound.kind}'), containsAll(['박수', ko ? '내 소리' : 'My sounds']));
      expect(textsUnder(tester, 'drum-row-${sound.kind}'), ['박수', ko ? '내 소리' : 'My sounds']);
      expect(grid(tester).specs.first.color, kMySoundColor);
      plays.clear();
      await tester.tap(k('drum-pad-L-${sound.kind}'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(plays, [sound.kind]);
      expect(errors, isEmpty);

      // one step back: the pad is the clap again; the sound stays in the library
      commands(tester).undo();
      await tester.pumpAndSettle();
      expect(rows(tester), sixPads);
      expect(notes(tester), ['clap@0', 'shaker@4']);
      expect(library.sounds, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
    });
  }

  editorTest('the song saves the sounds its pads use, and only those', (tester) async {
    await open(tester);
    await openMine(tester);
    await record(tester);
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    final first = library.sounds.single;
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    commands(tester).save();
    await tester.pumpAndSettle();
    expect(store.saved.last.padSounds, {first.id: 'My sound 1'});
    expect(store.saved.last.sections.single.tracks['beatDec']!.drumKinds, [first.kind, ...sixPads.sublist(1)]);

    // back to a built-in sound: the song no longer names it
    await tester.tap(k('pad-sound-L-${first.kind}'));
    await tester.pumpAndSettle();
    expect(k('my-sound-${first.id}'), findsOneWidget, reason: 'it opens on the tab of the pad\'s sound');
    await tester.tap(k('pad-sound-basic'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-kick'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    commands(tester).save();
    await tester.pumpAndSettle();
    expect(store.saved.last.padSounds, isEmpty);
    expect(library.sounds, hasLength(1), reason: 'the library keeps it');
    expect(errors, isEmpty);
  });

  editorTest('a song opens with its recorded sounds: names, the kit, listening, another pad cannot take the same sound', (tester) async {
    final knock = Int16List.fromList([for (var i = 0; i < 9000; i++) (math.sin(i / 20) * 9000).round()]);
    final a = library.add(name: '문 두드림', pcm: knock);
    final b = library.add(name: '손뼉', pcm: knock);
    library.remove(a.id, keepFile: true); // only the song has it now
    PadSoundNames.forgetAll();
    await open(tester, kinds: [a.kind, 'shaker', 'kick'], padSounds: {a.id: '문 두드림'});
    expect(MySoundKit.instance.debugIds, {a.id, b.id});
    expect(textsUnder(tester, 'drum-row-${a.kind}'), ['문 두드림', 'My sounds']);
    // the window opens on "my sounds"; the song's own sound is listed too
    await tester.tap(k('pad-sound-L-${a.kind}'));
    await tester.pumpAndSettle();
    expect(textsUnder(tester, 'my-sound-${b.id}'), ['손뼉', '0.2 s']);
    expect(textsUnder(tester, 'my-sound-${a.id}'), ['문 두드림', 'Only in this song', 'Add to my sounds']);
    // listening does not pick
    plays.clear();
    await tester.tap(k('my-sound-play-${b.id}'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(plays, [b.kind]);
    expect(rows(tester).first, a.kind);
    // back into the library
    await tester.tap(k('my-sound-adopt-${a.id}'));
    await tester.pumpAndSettle();
    expect(library.sounds.map((s) => s.name), ['문 두드림', '손뼉']);
    expect(textsUnder(tester, 'my-sound-${a.id}'), ['문 두드림', '0.2 s']);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    // the second pad cannot take the first pad's sound
    await tester.tap(k('pad-sound-L-shaker'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-mine'));
    await tester.pumpAndSettle();
    await tester.tap(k('my-sound-${a.id}'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(rows(tester), [a.kind, 'shaker', 'kick']);
    await tester.tap(k('my-sound-${b.id}'));
    await tester.pumpAndSettle();
    expect(rows(tester), [a.kind, b.kind, 'kick']);
    expect(errors, isEmpty);
    await tester.pump(const Duration(seconds: 1));
  });

  editorTest('a sound whose file is gone is listed as missing and cannot be picked', (tester) async {
    final sound = library.add(name: 'gone', pcm: Int16List.fromList(List.filled(4000, 9000)));
    File(library.pathOf(sound.id)!).deleteSync();
    await open(tester);
    await openMine(tester);
    expect(textsUnder(tester, 'my-sound-${sound.id}'), ['gone', 'The sound is missing']);
    await tester.tap(k('my-sound-${sound.id}'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(rows(tester), sixPads);
    expect(tester.widget<IconButton>(find.descendant(of: k('my-sound-play-${sound.id}'), matching: find.byType(IconButton))).onPressed, isNull);
  });

  editorTest('recording stops by itself at five seconds; "record again" starts over; cancel keeps nothing', (tester) async {
    await open(tester);
    await openMine(tester);
    await tester.tap(k('my-sound-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 4900));
    expect(k('my-sound-recorder'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(recorder.stops, 1);
    expect(k('my-sound-review'), findsOneWidget);
    await recorderGone(tester);
    await tester.tap(k('my-sound-review-again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(recorder.starts, 2);
    expect(k('my-sound-recorder'), findsOneWidget);
    await tester.tap(k('my-sound-recorder-cancel'));
    await tester.pumpAndSettle();
    await recorderGone(tester);
    expect(recorder.stops, 2, reason: 'the microphone is released');
    expect(k('my-sound-recorder'), findsNothing);
    expect(k('pad-sound-dialog'), findsOneWidget);
    expect(library.sounds, isEmpty);
    expect(rows(tester), sixPads);
    expect(plays.where((p) => p != 'preview'), isEmpty);
    await tester.pump(const Duration(seconds: 1));
  });

  editorTest('a take of nothing cannot go on a pad; no microphone says so and can be tried again', (tester) async {
    recorder.silent = true;
    await open(tester);
    await openMine(tester);
    await record(tester);
    expect(textOf(tester, 'my-sound-too-quiet'), 'That was too quiet. Please record it again.');
    expect(k('my-sound-review-keep'), findsNothing);
    expect(k('my-sound-review-play'), findsNothing);
    await tester.tap(k('my-sound-review-cancel'));
    await tester.pumpAndSettle();
    expect(library.sounds, isEmpty);

    recorder.permission = false;
    await tester.tap(k('my-sound-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      textOf(tester, 'my-sound-recorder-hint'),
      'The microphone can\'t be used. Allow microphone access in Windows settings.',
    );
    expect(k('my-sound-recorder-stop'), findsNothing);
    recorder
      ..permission = true
      ..silent = false;
    await tester.tap(k('my-sound-recorder-retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'my-sound-recorder-title'), 'Recording');
    await tester.tap(k('my-sound-recorder-cancel'));
    await tester.pumpAndSettle();
    await recorderGone(tester);

    // ops-001: a recording that would not start also leaves a line in the
    // record on the PC
    final logs = Directory.systemTemp.createTempSync('humtrack_mysound_log_');
    addTearDown(() {
      AppLog.instance.stop();
      if (logs.existsSync()) logs.deleteSync(recursive: true);
    });
    AppLog.instance.start(logs, header: 'test');
    recorder.failStart = true;
    await tester.tap(k('my-sound-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'my-sound-recorder-hint'), 'The recording failed. Check that a microphone is connected.');
    final line = File('${logs.path}/humtrack.log').readAsLinesSync().last;
    expect(line, contains('[record] my sound start'));
    expect(line, contains('no device'));
    AppLog.instance.stop();
    await tester.tap(k('my-sound-recorder-cancel'));
    await tester.pumpAndSettle();
    await recorderGone(tester);
    expect(errors, isEmpty);
  });

  editorTest('a full library cannot record; a drum track has no "my sounds"', (tester) async {
    final tiny = Int16List.fromList(List.filled(900, 5000));
    for (var i = 0; i < kMySoundLibraryMax; i++) {
      library.add(name: 's$i', pcm: tiny);
    }
    await open(tester);
    await openMine(tester);
    expect(tester.widget<OutlinedButton>(k('my-sound-record')).onPressed, isNull);
    expect(textOf(tester, 'my-sound-full'), 'My sounds are full (100)');
    expect(tester.getSize(k('my-sound-list')).height, lessThanOrEqualTo(5 * 40 + 4 * 6), reason: 'five rows, the rest scrolls');
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    await editTrack(tester, 'drums');
    await tester.pumpAndSettle();
    expect(k('pad-sound-L-kick'), findsNothing);
    expect(errors, isEmpty);
  });

  for (final size in const [Size(1264, 681), Size(960, 600)]) {
    editorTest('the windows fit ${size.width.toInt()}×${size.height.toInt()} without scrolling', (tester) async {
      for (var i = 0; i < 7; i++) {
        library.add(name: '긴 이름의 소리 $i 입니다', pcm: Int16List.fromList(List.filled(900, 5000)));
      }
      await open(tester, locale: 'ko', size: size);
      await openMine(tester);
      Rect box(String key) => tester.getRect(k(key));
      expect(box('pad-sound-dialog').top, greaterThanOrEqualTo(0));
      expect(box('pad-sound-dialog').bottom, lessThanOrEqualTo(size.height));
      expect(tester.getRect(k('pad-remove')).bottom, lessThanOrEqualTo(size.height - 20));
      await tester.tap(k('my-sound-record'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(box('my-sound-recorder').bottom, lessThanOrEqualTo(size.height - 20));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(k('my-sound-recorder-stop'));
      await tester.pump();
      await tester.pumpAndSettle();
      await recorderGone(tester);
      expect(box('my-sound-review').bottom, lessThanOrEqualTo(size.height - 20));
      expect(box('my-sound-review').top, greaterThanOrEqualTo(20));
      await tester.tap(k('my-sound-review-cancel'));
      await tester.pumpAndSettle();
      expect(errors, isEmpty);
    });
  }
}
