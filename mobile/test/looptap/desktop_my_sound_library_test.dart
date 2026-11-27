// ui-010 D-3 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "넷째
// 회차" › "D-3 보관함과 내보내기"): the Track tab's "my sounds" row and the
// library window; the library as a .sf2 (read back with the synth: every
// sound on its key, as kept); a .mid that goes out with the kit of the
// song's recorded sounds (played back through that kit). A fake recorder, a
// silent synth, no save window.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:dart_melty_soundfont/soundfont.dart' show SoundFont;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/export_job.dart';
import 'package:humming/looptap/music/midi_export.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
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
    ExportHost.reset();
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

  Int16List tone(double seconds, {double hz = 300}) => Int16List.fromList([
    for (var i = 0; i < (seconds * _sr).round(); i++)
      (math.sin(2 * math.pi * hz * i / _sr) * math.exp(-i / (.2 * _sr)) * 16000).round(),
  ]);

  double correlation(List<num> out, Int16List sound) {
    var dot = 0.0, ss = 0.0, oo = 0.0;
    for (var i = 0; i < sound.length && i < out.length; i++) {
      dot += out[i] * sound[i];
      ss += sound[i] * sound[i].toDouble();
      oo += out[i] * out[i].toDouble();
    }
    return oo == 0 ? 0 : dot / math.sqrt(ss * oo);
  }

  /// [frames] of what [font] plays for [key] on [channel].
  Float32List played(Uint8List font, int key, int frames, {int channel = 0}) {
    final synth = Synthesizer.loadByteData(
      ByteData.sublistView(font),
      SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false),
    )..noteOn(channel: channel, key: key, velocity: 127);
    final l = Float32List(frames), r = Float32List(frames);
    synth.render(l, r);
    return l;
  }

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: the Track tab has "my sounds" on a sample pad track; its window lists, plays and records without touching the pads', (tester) async {
      final ko = locale == 'ko';
      final a = library.add(name: '박수', pcm: tone(.3));
      library.add(name: '문', pcm: tone(.2, hz: 500));
      await open(tester, locale: locale);
      expect(textsUnder(tester, 'inspector-my-sounds'), ko ? ['내 소리 보관함', '2개'] : ['My sounds', '2']);
      // above the kit row, which stays
      expect(tester.getRect(k('inspector-my-sounds')).bottom, lessThanOrEqualTo(tester.getRect(k('inspector-instrument')).top));
      await tester.tap(k('inspector-my-sounds'));
      await tester.pumpAndSettle();
      expect(k('my-sound-library'), findsOneWidget);
      expect(textOf(tester, 'pad-sound-title'), ko ? '내 소리 보관함' : 'My sounds');
      expect(k('pad-sound-mine'), findsNothing, reason: 'no tabs');
      expect(k('pad-sound-basic'), findsNothing);
      expect(k('pad-remove'), findsNothing);
      expect(k('pad-sound-kick'), findsNothing);
      expect(k('my-sound-more-${a.id}'), findsOneWidget);
      // a click plays it and gives it to no pad
      plays.clear();
      await tester.tap(k('my-sound-${a.id}'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(plays, [a.kind]);
      expect(rows(tester), sixPads);
      // a recording goes into the library only
      await record(tester);
      await tester.tap(k('my-sound-review-keep'));
      await tester.pumpAndSettle();
      expect(library.sounds, hasLength(3));
      expect(rows(tester), sixPads);
      expect(notes(tester), ['clap@0', 'shaker@4']);
      await tester.tap(k('pad-sound-close'));
      await tester.pumpAndSettle();
      expect(textsUnder(tester, 'inspector-my-sounds').last, ko ? '3개' : '3');
      // a drum track has no such row
      await editTrack(tester, 'drums');
      await tester.pumpAndSettle();
      expect(k('inspector-my-sounds'), findsNothing);
      expect(k('inspector-instrument'), findsOneWidget);
      expect(errors, isEmpty);
    });
  }

  editorTest('"change it again" from the library window moves the song\'s pads too; one undo', (tester) async {
    final recording = Int16List((_sr * 1.2).round())..setAll(_sr ~/ 4, tone(.4));
    final old = library.add(name: 'knock', pcm: tone(.4), source: recording, edit: const {'start': 0.2, 'end': 0.6});
    await open(tester, kinds: [old.kind, 'shaker'], padSounds: {old.id: 'knock'});
    await tester.tap(k('inspector-my-sounds'));
    await tester.pumpAndSettle();
    await tester.tap(k('my-sound-more-${old.id}'));
    await tester.pumpAndSettle();
    await tester.tap(k('my-sound-menu-again'));
    await tester.pumpAndSettle();
    await tester.tap(k('my-sound-reverse'));
    await tester.pump();
    await tester.tap(k('my-sound-review-keep'));
    await tester.pumpAndSettle();
    final next = library.sounds.single;
    expect(next.id, isNot(old.id));
    expect(rows(tester), [next.kind, 'shaker']);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(rows(tester), [old.kind, 'shaker']);
    expect(errors, isEmpty);
  });

  editorTest('the library as a .sf2: where the save window says, every sound on its key, as kept', (tester) async {
    final first = tone(.3), second = tone(.2, hz: 700);
    library.add(name: '문 두드림', pcm: second);
    library.add(name: '박수', pcm: first); // the newest is first in the list
    final out = Directory('${root.path}/chosen')..createSync();
    final asked = <Map<String, Object?>>[];
    final revealed = <String>[];
    String? answer;
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
      asked.add({'name': suggestedName, 'type': typeLabel, 'ext': extension});
      return answer;
    };
    ExportHost.reveal = (path, {required isFolder}) async => revealed.add(path);
    await open(tester);
    await tester.tap(k('inspector-my-sounds'));
    await tester.pumpAndSettle();
    // cancelled: nothing
    await tester.tap(k('my-sound-export'));
    await tester.pumpAndSettle();
    expect(asked.single, {'name': 'HumTrack my sounds', 'type': 'SoundFont', 'ext': 'sf2'});
    expect(k('my-sound-export-done'), findsNothing);
    // a place that cannot be written
    answer = '${root.path}/no-such-folder/kit.sf2';
    await tester.tap(k('my-sound-export'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'my-sound-export-failed'), 'The export failed. Check the place you are saving to.');
    // the real thing
    answer = '${out.path}/my kit.sf2';
    await tester.tap(k('my-sound-export'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    expect(k('my-sound-export-failed'), findsNothing);
    expect(textsUnder(tester, 'my-sound-export-done'), ['Exported · my kit.sf2', 'Open folder']);
    expect(out.listSync().map((f) => f.uri.pathSegments.last), ['my kit.sf2'], reason: 'no .part left');
    await tester.tap(k('my-sound-export-open'));
    await tester.pump();
    expect(revealed, [answer]);

    // read back with the synth: one instrument, the sounds on the keys from C1
    final bytes = File('${out.path}/my kit.sf2').readAsBytesSync();
    final font = SoundFont.fromByteData(ByteData.sublistView(bytes));
    expect(font.presets.single.bankNumber, 0);
    expect(font.presets.single.patchNumber, 0);
    expect(font.info.bankName, 'HumTrack My Sounds', reason: 'plain ASCII inside the file, whatever the language');
    expect(font.instruments.single.regions.map((r) => r.keyRangeStart()), [24, 25]);
    expect(correlation(played(bytes, 24, first.length), first), greaterThan(.99999));
    expect(correlation(played(bytes, 25, second.length), second), greaterThan(.99999));
    expect(played(bytes, 26, 4000).every((v) => v == 0), isTrue);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    expect(errors, isEmpty);
  });

  editorTest('an empty library cannot be exported; the pad sound window exports too', (tester) async {
    await open(tester);
    await openMine(tester);
    expect(tester.widget<TextButton>(k('my-sound-export')).onPressed, isNull);
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    library.add(name: 'one', pcm: tone(.2));
    final target = '${root.path}/pad.sf2';
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async => target;
    await openMine(tester);
    await tester.tap(k('my-sound-export'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    expect(File(target).existsSync(), isTrue);
    expect(textsUnder(tester, 'my-sound-export-done').first, 'Exported · pad.sf2');
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
  });

  group('a .mid with the kit of the song\'s recorded sounds', () {
    // one bar at 120 BPM: the recorded sound on beats 2 and 4, a clap on beat 3
    List<Section> sections(String kind) => [
      Section(id: 'A', name: 'A', bars: 1)
        ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.6, step: 0, dur: 4, velocity: 100)])
        ..tracks['beatDec'] = TrackData(
          drums: [
            DrumNote(kind: kind, step: 4, velocity: 110),
            DrumNote(kind: 'clap', step: 8, velocity: 100),
            DrumNote(kind: kind, step: 12, velocity: 90),
          ],
          drumKinds: [kind, 'clap'],
        ),
    ];

    testWidgets('the hits go on a channel of their own, the .sf2 lands beside the .mid, and together they play the sound', (tester) async {
      final sound = tone(.3);
      final kept = library.add(name: '박수', pcm: sound);
      final gone = library.add(name: 'gone', pcm: tone(.1));
      library.remove(gone.id, keepFile: false);
      final song = sections(kept.kind);
      song.single.tracks['beatDec']!.drumNotes.add(DrumNote(kind: gone.kind, step: 14));
      final target = '${root.path}/봄.mid';
      late ExportResult result;
      await tester.runAsync(() async {
        result = await makeExport(
          ExportRequest(
            song: ExportSong(title: '봄', songId: 'lt1', sections: song, activeSection: 0, bpm: 120),
            sectionOnly: false,
            format: ExportFormat.midi,
            audioType: ExportAudioType.wav,
            target: target,
          ),
          ExportJob(),
        );
      });
      expect(result.files.map((f) => f.uri.pathSegments.last), ['봄.mid', '봄.sf2']);
      expect(Directory(root.path).listSync().where((f) => f.path.endsWith('.part')), isEmpty);

      // the kit: the one sound that could be read, on C1
      final kit = File('${root.path}/봄.sf2').readAsBytesSync();
      final font = SoundFont.fromByteData(ByteData.sublistView(kit));
      expect(font.info.bankName, 'HumTrack My Sounds');
      expect(font.instruments.single.regions.map((r) => r.keyRangeStart()), [kExportPadFirstKey]);
      expect(font.sampleHeaders.single.name, isNotEmpty);

      // the .mid: channel 3 is the first no track uses
      expect(companionPadChannel(const []), 3);
      final midi = MidiFile.fromByteData(ByteData.sublistView(File(target).readAsBytesSync()));
      // played through the kit alone, the way another program would with the
      // .sf2 on that channel: the sound at beat 2 (0.5 s) and beat 4 (1.5 s)
      final synth = Synthesizer.loadByteData(
        ByteData.sublistView(kit),
        SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false),
      );
      final sequencer = MidiFileSequencer(synth)..play(midi, loop: false);
      final l = Float32List(_sr * 2), r = Float32List(_sr * 2);
      sequencer.render(l, r);
      // (the kit answers on every channel and key: only the kit's channel
      // may have the kit's key, so silence the others by looking at it alone)
      double best(int from) {
        var top = 0.0;
        for (var lag = 0; lag < 128; lag++) {
          top = math.max(top, correlation(l.sublist(from + lag), sound));
        }
        return top;
      }

      expect(best((.5 * _sr).round() - 64), greaterThan(.99));
      expect(best((1.5 * _sr).round() - 64), greaterThan(.99));
    });

    testWidgets('a song without recorded sounds: the same .mid as ever, no .sf2', (tester) async {
      final song = sections('shaker');
      final target = '${root.path}/plain.mid';
      late ExportResult result;
      await tester.runAsync(() async {
        result = await makeExport(
          ExportRequest(
            song: ExportSong(title: 'plain', songId: 'lt2', sections: song, activeSection: 0, bpm: 120),
            sectionOnly: false,
            format: ExportFormat.midi,
            audioType: ExportAudioType.wav,
            target: target,
          ),
          ExportJob(),
        );
      });
      expect(result.files.map((f) => f.uri.pathSegments.last), ['plain.mid']);
      expect(File('${root.path}/plain.sf2').existsSync(), isFalse);
      expect(File(target).readAsBytesSync(), buildMidiSongBytes(song, 120));
      // … and a recorded sound whose keys are not asked for is left out as before
      final kept = library.add(name: 'k', pcm: tone(.2));
      final mine = sections(kept.kind);
      final without = buildMidiSongBytes(mine, 120);
      final withKit = buildMidiSongBytes(mine, 120, padKeys: {kept.kind: kExportPadFirstKey});
      expect(withKit.length, greaterThan(without.length));
      expect(mySoundKindsOf(mine), [kept.kind]);
    });
  });
}
