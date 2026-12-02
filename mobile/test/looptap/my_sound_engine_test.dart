// ui-010 D-1 ("내 소리"): what is under the screens. The library keeps a
// recorded sound; the live kit plays it through the real synth engine (no
// audio device: blocks are rendered to memory); the WAV and stem exports
// carry it; a song remembers the sounds its pads use.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/melty_synth_backend.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/music/wav_export.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/state/project_backup.dart';

const _sr = 44100;

/// A main synth that is silent: what the engine mixes is the kit alone.
class _SilentSynth implements Synthesizer {
  @override
  void render(Float32List left, Float32List right) {
    left.fillRange(0, left.length, 0);
    right.fillRange(0, right.length, 0);
  }

  @override
  void noteOffAll({int? channel, bool immediate = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A live Android engine that does nothing.
class _NoMidi implements MidiPro {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A knock: a tone that dies away, [seconds] long.
Int16List _knock(double seconds, {double hz = 180}) {
  final n = (seconds * _sr).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++)
      (math.sin(2 * math.pi * hz * i / _sr) * math.exp(-i / (.15 * _sr)) * 24000).round(),
  ]);
}

/// A sound that is as loud at its end as at its start.
Int16List _sweep(double seconds) {
  final n = (seconds * _sr).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++) (math.sin(2 * math.pi * (220 + 440 * i / n) * i / _sr) * 16000).round(),
  ]);
}

double _rms(List<num> x, [int from = 0, int? to]) {
  final end = to ?? x.length;
  var sum = 0.0;
  for (var i = from; i < end; i++) {
    sum += x[i] * x[i];
  }
  return math.sqrt(sum / math.max(1, end - from));
}

/// How well [out] is "[src] times one gain".
double _correlation(List<num> out, Int16List src) {
  var dot = 0.0, ss = 0.0, oo = 0.0;
  final n = math.min(out.length, src.length);
  for (var i = 0; i < n; i++) {
    dot += out[i] * src[i];
    ss += src[i] * src[i].toDouble();
    oo += out[i] * out[i].toDouble();
  }
  return oo == 0 ? 0 : dot / math.sqrt(ss * oo);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  final library = MySoundLibrary.instance;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_mysound_');
    library.debugUseFolder(Directory('${root.path}/looptap/mysounds'));
    PadSoundNames.forgetAll();
    MySoundKit.instance.debugReset();
  });
  tearDown(() async {
    library.debugUseFolder(null);
    MySoundKit.debugOnPlay = null;
    MySoundKit.instance.debugReset();
    await root.delete(recursive: true);
  });

  group('the library', () {
    test('keeps a sound and its recording, and still has them after a restart', () {
      final knock = _knock(.4);
      final sound = library.add(name: '문 두드림', pcm: knock, source: _knock(1));
      expect(isMySoundId(sound.id), isTrue);
      expect(sound.kind, 'my_${sound.id}');
      expect(sound.ms, 400);
      expect(library.sounds.single.name, '문 두드림');
      expect(library.read(sound.id), knock);
      expect(File('${root.path}/looptap/mysounds/${sound.id}.src.wav').existsSync(), isTrue);
      expect(PadSoundNames.of(sound.kind), '문 두드림');

      library.debugUseFolder(Directory('${root.path}/looptap/mysounds')); // "restart"
      PadSoundNames.forgetAll();
      expect(library.sounds.single.id, sound.id);
      expect(library.sounds.single.ms, 400);
      expect(PadSoundNames.of(sound.kind), '문 두드림');
    });

    test('the newest is first; names count up', () {
      expect(library.nextName('내 소리'), '내 소리 1');
      library.add(name: '내 소리 1', pcm: _knock(.1));
      final second = library.add(name: library.nextName('내 소리'), pcm: _knock(.1));
      expect(second.name, '내 소리 2');
      expect(library.sounds.map((s) => s.name), ['내 소리 2', '내 소리 1']);
    });

    test('removing takes it off the list; the audio stays while a song plays it', () {
      final kept = library.add(name: 'kept', pcm: _knock(.2), source: _knock(.3));
      final gone = library.add(name: 'gone', pcm: _knock(.2));
      library.remove(kept.id, keepFile: true);
      library.remove(gone.id, keepFile: false);
      expect(library.sounds, isEmpty);
      expect(library.hasFile(kept.id), isTrue);
      expect(File('${root.path}/looptap/mysounds/${kept.id}.src.wav').existsSync(), isFalse);
      expect(library.hasFile(gone.id), isFalse);
      // a sound that only a song has can be listed again
      expect(library.adopt(kept.id, 'back'), isTrue);
      expect(library.sounds.single.name, 'back');
      expect(library.adopt(kept.id, 'twice'), isFalse);
      expect(library.adopt('nosuchsound', 'x'), isFalse);
    });

    test('rename; "change it again" puts a new sound in the old one\'s place', () {
      final recording = _knock(1);
      final old = library.add(name: 'knock', pcm: _knock(.4), source: recording, edit: {'start': 0.0, 'end': .4});
      final other = library.add(name: 'other', pcm: _knock(.2));
      library.rename(old.id, '문 두드림');
      library.rename(other.id, '  ');
      expect(library.sounds.map((s) => s.name), ['other', '문 두드림']);
      expect(PadSoundNames.of(old.kind), '문 두드림');
      expect(library.byId(old.id)!.edit, {'start': 0.0, 'end': .4});
      expect(library.readSource(old.id), recording);

      final next = library.replace(old.id, pcm: _knock(.3), edit: {'start': 0.0, 'end': .3, 'pitch': 2}, keepOldFile: true);
      expect(next.id, isNot(old.id));
      expect(library.sounds.map((s) => s.id), [other.id, next.id], reason: 'the same place in the list');
      expect(next.name, '문 두드림');
      expect(next.ms, 300);
      expect(library.readSource(next.id), recording, reason: 'the recording moved over');
      expect(library.readSource(old.id), isNull);
      expect(library.hasFile(old.id), isTrue, reason: 'a song still plays it');
      final again = library.replace(next.id, pcm: _knock(.25), edit: const {}, keepOldFile: false);
      expect(library.hasFile(next.id), isFalse);
      expect(library.readSource(again.id), recording);

      library.debugUseFolder(Directory('${root.path}/looptap/mysounds')); // "restart"
      expect(library.sounds.map((s) => s.id), [other.id, again.id]);
      expect(library.sounds.last.edit, isEmpty);
      expect(() => library.replace('nosuchsound', pcm: _knock(.1), edit: const {}, keepOldFile: true), throwsA(isA<MySoundException>()));
    });

    test('a hundred sounds is full', () {
      final tiny = _knock(.02);
      for (var i = 0; i < kMySoundLibraryMax; i++) {
        library.add(name: 's$i', pcm: tiny);
      }
      expect(library.full, isTrue);
      expect(
        () => library.add(name: 'one more', pcm: tiny),
        throwsA(isA<MySoundException>().having((e) => e.problem, 'problem', MySoundProblem.full)),
      );
    });

    test('an unreadable index hides the list, not the sounds', () {
      final sound = library.add(name: 'a', pcm: _knock(.2));
      File('${root.path}/looptap/mysounds/index.json').writeAsStringSync('{ not json');
      library.debugUseFolder(Directory('${root.path}/looptap/mysounds'));
      expect(library.sounds, isEmpty);
      expect(library.read(sound.id), isNotNull);
    });
  });

  group('cutting the quiet ends off', () {
    test('finds the sound inside a recording', () {
      final pcm = Int16List(_sr * 2);
      final knock = _knock(.3);
      pcm.setAll(_sr ~/ 2, knock); // half a second of silence first
      final bounds = soundBounds(pcm)!;
      expect(bounds.start / _sr, inInclusiveRange(.4965, .5), reason: '3 ms kept before the sound: a pad must answer at once');
      // the attack is not faded: the first loud samples are as recorded
      final loud = bounds.start + (_sr * .004).round();
      expect(cutSound(pcm, bounds.start, bounds.end)[loud - bounds.start], pcm[loud]);
      expect(bounds.end / _sr, inInclusiveRange(.6, .85));
      final cut = cutSound(pcm, bounds.start, bounds.end);
      expect(cut.length, bounds.end - bounds.start);
      expect(cut.first, 0);
      expect(cut.last, 0);
    });

    test('a recording of nothing is not a sound', () {
      expect(soundBounds(Int16List(_sr)), isNull);
      expect(soundBounds(Int16List.fromList(List.filled(_sr, 200))), isNull, reason: 'a hum far below a sound');
    });
  });

  group('the live kit', () {
    final engine = MeltyEngine();
    final silent = _SilentSynth();
    setUp(() {
      SynthEngine().debugUseMelty();
      engine
        ..debugReset()
        ..debugInstallMain(silent);
    });
    tearDown(() {
      engine.debugReset();
      SynthEngine().debugUseMidiPro(null);
    });

    List<int> blocks(int n) => [for (var b = 0; b < n; b++) ...engine.debugRenderBlock(silent)];
    List<int> left(List<int> stereo) => [for (var i = 0; i < stereo.length; i += 2) stereo[i]];
    List<int> right(List<int> stereo) => [for (var i = 1; i < stereo.length; i += 2) stereo[i]];

    test('a pad with a recorded sound plays that sound through the engine', () async {
      final knock = _knock(.4), other = _knock(.4, hz: 900);
      final a = library.add(name: 'knock', pcm: knock);
      final b = library.add(name: 'other', pcm: other);
      MySoundKit.instance.setSounds([a.id, b.id]);
      expect(engine.debugHasPadKit, isTrue);
      expect(MySoundKit.instance.has(a.kind), isTrue);

      expect(MySoundKit.instance.play(a.kind, channel: 10, velocity: 127), isTrue);
      await pumpEventQueue();
      final out = left(blocks(20));
      expect(_correlation(out, knock), greaterThan(.99));
      expect(_correlation(out, other).abs(), lessThan(.2));
      // it ends with the sample
      expect(_rms(left(blocks(4))), 0);
    });

    test('the track\'s pan applies; a sound the kit does not hold is silent', () async {
      final a = library.add(name: 'knock', pcm: _knock(.3));
      MySoundKit.instance.setSounds([a.id]);
      engine.controlChange(10, 10, 0); // hard left
      MySoundKit.instance.play(a.kind, channel: 10, velocity: 127);
      await pumpEventQueue();
      final out = blocks(8);
      expect(_rms(left(out)), greaterThan(500));
      expect(_rms(right(out)), lessThan(_rms(left(out)) / 50));

      expect(MySoundKit.instance.play('my_nosuchsound', channel: 10, velocity: 127), isFalse);
      library.remove(a.id, keepFile: false);
      MySoundKit.instance.setSounds(const []);
      expect(engine.debugHasPadKit, isFalse);
    });

    test('a sound added later joins without a restart; stop silences it', () async {
      final first = library.add(name: 'first', pcm: _knock(.3));
      MySoundKit.instance.setSounds([first.id]);
      final long = _knock(2, hz: 300);
      final second = library.add(name: 'second', pcm: long);
      MySoundKit.instance.setSounds([first.id, second.id]);
      MySoundKit.instance.play(second.kind, channel: 11, velocity: 127);
      await pumpEventQueue();
      expect(_correlation(left(blocks(10)), long), greaterThan(.99));
      await engine.stopAll();
      expect(_rms(left(blocks(4))), 0);
    });

    test('the sound being made is heard before it is kept', () async {
      final take = _knock(.3, hz: 500);
      MySoundKit.instance.setPreview(take);
      MySoundKit.instance.playPreview(velocity: 127);
      await pumpEventQueue();
      expect(_correlation(left(blocks(12)), take), greaterThan(.99));
      MySoundKit.instance.setPreview(null);
      expect(engine.debugHasPadKit, isFalse);
    });
  });

  group('exports', () {
    setUp(() async {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes));
        final file = File(path);
        return SynchronousFuture(file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null);
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => root.path,
      );
      addTearDown(() {
        messenger.setMockMessageHandler('flutter/assets', null);
        messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
      });
      LoopStorage.rootOverride = root;
      await LoopStorage.ensureDirs();
      addTearDown(() => LoopStorage.rootOverride = null);
    });

    /// One bar at 120 BPM (2 s): the sample pad track hits the recorded
    /// sound on beat 2 (0.5 s) and a built-in clap on beat 3.
    List<Section> song(String kind) => [
      Section(id: 'A', name: 'A', bars: 1)
        ..tracks['beatDec'] = TrackData(
          drums: [DrumNote(kind: kind, step: 4, velocity: 127), DrumNote(kind: 'clap', step: 8, velocity: 100)],
          drumKinds: [kind, 'clap'],
        ),
    ];

    test('the WAV has the recorded sound where the pad hits it', () async {
      final long = _sweep(3);
      final sound = library.add(name: 'long', pcm: long);
      final res = await renderWavSong(song(sound.kind), 120, 0, const {'beatDec': 1.0});
      final wav = parseWav(res.wav)!;
      final at = (.5 * _sr).round();
      // nothing before beat 2
      expect(_rms(wav.samples, 0, at - 200), lessThan(1e-4));
      // from beat 2 to beat 3 the recorded sound alone
      final heard = wav.samples.sublist(at, at + _sr ~/ 2 - 400);
      var best = 0.0;
      for (var lag = 0; lag < 96; lag++) {
        best = math.max(best, _correlation(heard.sublist(lag), long));
      }
      expect(best, greaterThan(.99));
      // the song is 2 s, the sound starts at 0.5 s and lasts 3 s: it is not
      // cut at the end of the song
      expect(wav.samples.length / _sr, greaterThan(3.5));
      expect(_rms(wav.samples, (3.2 * _sr).round(), (3.4 * _sr).round()), greaterThan(1e-5));
      // the kit of the render is not left behind
      final cache = Directory('${root.path}/looptap/sf2');
      expect(cache.listSync().where((f) => f.path.contains('padkit_')), isEmpty);
    });

    test('ui-022: the export does not depend on the live engine (the Android engine in place)', () async {
      // the render is MeltySynth in an isolate on every platform; the live
      // engine (flutter_midi_pro on Android) has no part in it
      SynthEngine().debugUseMidiPro(_NoMidi(), loadedSfId: 1, padKit: true);
      addTearDown(() => SynthEngine().debugUseMidiPro(null));
      final sound = library.add(name: 'k', pcm: _knock(.5));
      final res = await renderWavSong(song(sound.kind), 120, 0, const {'beatDec': 1.0});
      final wav = parseWav(res.wav)!;
      final at = (.5 * _sr).round();
      expect(_rms(wav.samples, 0, at - 200), lessThan(1e-4));
      expect(_rms(wav.samples, at, at + _sr ~/ 4), greaterThan(.01), reason: 'the recorded sound is in the WAV');
    });

    test('a muted pad track adds nothing; a missing sound leaves the rest', () async {
      final sound = library.add(name: 'k', pcm: _knock(.5));
      final muted = await renderWavSong(song(sound.kind), 120, 0, const {'beatDec': 0.0});
      expect(_rms(parseWav(muted.wav)!.samples), 0);

      library.remove(sound.id, keepFile: false);
      final res = await renderWavSong(song(sound.kind), 120, 0, const {'beatDec': 1.0});
      final wav = parseWav(res.wav)!;
      expect(_rms(wav.samples, 0, (.95 * _sr).round()), lessThan(1e-4), reason: 'the pad is silent');
      expect(_rms(wav.samples, _sr, (1.2 * _sr).round()), greaterThan(1e-3), reason: 'the clap is there');
    });

    test('the pad track\'s stem carries both its built-in and its recorded sound', () async {
      final knock = _knock(.4, hz: 240);
      final sound = library.add(name: 'k', pcm: knock);
      final out = Directory('${root.path}/stems')..createSync();
      final files = await exportStems(
        song(sound.kind),
        120,
        0,
        const {'beatDec': 1.0},
        'song',
        folder: out,
        labels: const {'beatDec': '샘플 패드'},
      );
      expect(files.map((f) => f.uri.pathSegments.last), ['song - 샘플 패드.wav']);
      final wav = parseWav(files.single.readAsBytesSync())!;
      final at = (.5 * _sr).round();
      final heard = wav.samples.sublist(at, at + knock.length);
      var best = 0.0;
      for (var lag = 0; lag < 96; lag++) {
        best = math.max(best, _correlation(heard.sublist(lag), knock));
      }
      expect(best, greaterThan(.99));
      expect(_rms(wav.samples, _sr, (1.2 * _sr).round()), greaterThan(1e-3), reason: 'the clap');
    });
  });

  group('a backup file', () {
    late Directory deviceB;
    Future<void> use(Directory device) async {
      LoopStorage.rootOverride = device;
      await LoopStorage.ensureDirs();
      await LoopStorage.load();
    }

    setUp(() async {
      deviceB = await Directory.systemTemp.createTemp('humtrack_mysound_b_');
      library.debugUseFolder(null); // the real place, under the storage root
      await use(root);
      addTearDown(() async {
        LoopStorage.rootOverride = null;
        await deviceB.delete(recursive: true);
      });
    });

    Song songWith(MySound sound) => Song(
      id: 'lt77',
      title: '박수 곡',
      padSounds: {sound.id: sound.name},
      sections: [
        Section(id: 'A', name: 'A', bars: 1)
          ..tracks['beatDec'] = TrackData(
            drums: [DrumNote(kind: sound.kind, step: 4)],
            drumKinds: [sound.kind, 'clap'],
          ),
      ],
    );

    test('carries the recorded sounds of the pads to another PC and lists them there', () async {
      final knock = _knock(.4);
      final sound = library.add(name: '내 박수', pcm: knock);
      final original = songWith(sound);
      final built = await buildProjectBackup(original);
      expect(built.takes, 1);
      expect(built.missing, 0);
      final contents = decodeProjectBackup(built.bytes);
      expect(contents.audio.keys, ['my_${sound.id}.wav']);

      await use(deviceB);
      expect(library.sounds, isEmpty, reason: 'another PC');
      final store = LoopStore();
      final result = await importProjectBackup(store, built.bytes);
      expect(result.missing, 0);
      expect(result.song.padSounds, {sound.id: '내 박수'});
      expect(result.song.sections.single.tracks['beatDec']!.drumKinds, [sound.kind, 'clap']);
      expect(library.read(sound.id), knock, reason: 'the same audio under the same id');
      expect(library.sounds.single.name, '내 박수');
      final vocals = Directory('${deviceB.path}/looptap/vocals');
      expect(vocals.listSync(), isEmpty, reason: 'not among the takes, where an older build would sweep it');

      // a second copy of the song: the sound is there already, once
      await importProjectBackup(store, built.bytes);
      expect(store.songs, hasLength(2));
      expect(library.sounds, hasLength(1));
      expect(library.read(sound.id), knock);
    });

    test('a sound that was gone when the backup was made is recorded as missing', () async {
      final sound = library.add(name: 'gone', pcm: _knock(.2));
      final song = songWith(sound);
      library.remove(sound.id, keepFile: false);
      final built = await buildProjectBackup(song);
      expect(built.missing, 1);
      await use(deviceB);
      final result = await importProjectBackup(LoopStore(), built.bytes);
      expect(result.missing, 1);
      expect(result.song.padSounds, {sound.id: 'gone'}, reason: 'the pad keeps its name');
      expect(library.sounds, isEmpty);
    });

    // ui-022 B: before, "notes only" left the pad sounds behind too, and the
    // pads were silent on the device that got the copy
    test('"notes only" leaves the recordings out, not the sounds of the pads', () async {
      final knock = _knock(.2);
      final sound = library.add(name: 'k', pcm: knock);
      final song = songWith(sound);
      // a vocal take the song points at
      const take = 'take_lt77.wav';
      File('${root.path}/looptap/vocals/$take')
        ..createSync(recursive: true)
        ..writeAsBytesSync(encodeWavMono16(Float32List.fromList([for (final v in _knock(.3)) v / 32768]), _sr));
      song.sections.single.tracks['vocal'] = TrackData()..vocalPath = take;
      expect(LoopStorage.audioNamesOf(song), [take]);

      final built = await buildProjectBackup(song, includeAudio: false);
      final contents = decodeProjectBackup(built.bytes);
      expect(contents.audio.keys, ['my_${sound.id}.wav'], reason: 'the pad sound, not the take');
      expect(contents.missing, {take});
      expect(built.missing, 1, reason: 'only the take was left out');

      // another device: the pad has its sound, the take is silent
      await use(deviceB);
      expect(library.sounds, isEmpty);
      final result = await importProjectBackup(LoopStore(), built.bytes);
      expect(library.read(sound.id), knock);
      expect(library.sounds.single.name, 'k');
      expect(result.song.padSounds, {sound.id: 'k'});
    });
  });

  group('the song', () {
    test('remembers the sounds its pads use; an older file has none', () {
      final song = Song(id: 'lt1', title: 't', padSounds: {'abcd1234': '내 박수'});
      final again = Song.fromJson((jsonDecode(jsonEncode(song.toJson())) as Map).cast<String, dynamic>());
      expect(again.padSounds, {'abcd1234': '내 박수'});
      final old = Song(id: 'lt2', title: 't');
      expect(old.toJson().containsKey('padSounds'), isFalse);
      expect(Song.fromJson((jsonDecode(jsonEncode(old.toJson())) as Map).cast<String, dynamic>()).padSounds, isEmpty);
      // a kind of a recorded sound is not a GM sound: an older build skips it
      expect(isMySoundKind('my_abcd1234'), isTrue);
      expect(isMySoundKind('midi_45'), isFalse);
      expect(kTracks, isNotEmpty);
    });
  });
}
