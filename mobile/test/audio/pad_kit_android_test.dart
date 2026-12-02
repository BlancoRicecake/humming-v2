// ui-022 A (docs/specs/ui/ui-022-phone-drums-pad.md): the Android engine
// (flutter_midi_pro: one FluidSynth per loaded soundfont) plays the kit of the
// user's recorded sounds. Before, its setPadKit / padNoteOn did nothing and a
// pad with a recorded sound was silent on Android.
//
// The plugin is a fake that writes down what it is told; the numbers in the
// test names are the spec's acceptance tests.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/sf2_writer.dart';
import 'package:humming/looptap/state/my_sound_library.dart';

class _FakeMidi implements MidiPro {
  final List<String> log = [];
  int _next = 10;

  /// Kit loads wait for this (null: they end at once).
  Completer<void>? loadGate;

  /// The next kit load fails.
  bool failLoad = false;

  /// What each loaded kit file held.
  final Map<int, int> kitBytes = {};

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async {
    log.add('asset');
    return 1;
  }

  @override
  Future<int> loadSoundfontFile({required String filePath, int bank = 0, int program = 0}) async {
    final bytes = File(filePath).lengthSync();
    final gate = loadGate;
    if (gate != null) await gate.future;
    if (failLoad) {
      failLoad = false;
      throw PlatformException(code: 'load', message: 'no such soundfont');
    }
    final id = _next++;
    kitBytes[id] = bytes;
    log.add('load sf$id bank$bank prog$program');
    return id;
  }

  @override
  Future<void> unloadSoundfont(int sfId) async => log.add('unload sf$sfId');

  @override
  Future<void> selectInstrument({required int sfId, required int program, int channel = 0, int bank = 0}) async {}

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async =>
      log.add('on sf$sfId ch$channel key$key vel$velocity');

  @override
  Future<void> stopNote({int channel = 0, required int key, int sfId = 1}) async =>
      log.add('off sf$sfId ch$channel key$key');

  @override
  Future<void> stopAllNotes({int sfId = 1}) async => log.add('stopAll sf$sfId');

  @override
  Future<void> controlChange({required int controller, required int value, int channel = 0, int sfId = 1}) async =>
      log.add('cc sf$sfId ch$channel $controller=$value');

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Future<void> _flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Int16List _knock(double seconds, {double hz = 180}) {
  final n = (seconds * 44100).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++)
      (math.sin(2 * math.pi * hz * i / 44100) * math.exp(-i / (.15 * 44100)) * 24000).round(),
  ]);
}

Uint8List _kit(int sounds) => buildSf2Kit(
  name: 'HumTrack',
  sounds: [for (var i = 0; i < sounds; i++) Sf2Sound(name: 's$i', pcm: _knock(.1 + i * .05), key: i)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // (the player makes its vocal players when it is first used)
  for (final channel in [
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ]) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
  }
  final synth = SynthEngine();
  late _FakeMidi midi;
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_padkit_');
    SynthEngine.debugPadKitDir = Directory('${root.path}/tmp')..createSync();
    midi = _FakeMidi();
    synth.debugUseMidiPro(midi, loadedSfId: 1, padKit: true);
  });
  tearDown(() async {
    synth.debugUseMidiPro(null);
    SynthEngine.debugPadKitDir = null;
    await root.delete(recursive: true);
  });

  List<String> kitFiles() => [
    for (final f in Directory('${root.path}/tmp').listSync()) f.uri.pathSegments.last,
  ];

  group('the engine (Android path)', () {
    test('every engine says it plays the kit', () {
      expect(synth.playsPadKit, isTrue);
    });

    test('1. the kit is loaded as bank 128 program 0 and a pad note goes to it', () async {
      final kit = _kit(2);
      await synth.setPadKit(kit);
      final id = synth.debugPadSfId!;
      expect(midi.log, ['load sf$id bank128 prog0']);
      expect(midi.kitBytes[id], kit.length, reason: 'the whole kit was in the file the plugin loaded');
      await synth.padNoteOn(channel: 9, key: 1, velocity: 90);
      expect(midi.log.last, 'on sf$id ch9 key1 vel90');
      expect(id, isNot(1), reason: 'not the main soundfont');
    });

    test('2. no kit: a pad note sends nothing', () async {
      await synth.padNoteOn(channel: 9, key: 0);
      synth.padNoteOff(channel: 9, key: 0);
      await _flush();
      expect(midi.log, isEmpty);
      await synth.setPadKit(null);
      expect(midi.log, isEmpty);
      expect(synth.debugPadSfId, isNull);
    });

    test('3. a new kit is loaded first, then the old one is unloaded and its file removed', () async {
      await synth.setPadKit(_kit(1));
      final first = synth.debugPadSfId!;
      expect(kitFiles(), hasLength(1));
      midi.log.clear();
      await synth.setPadKit(_kit(2));
      await _flush();
      final second = synth.debugPadSfId!;
      expect(midi.log, ['load sf$second bank128 prog0', 'unload sf$first']);
      expect(kitFiles(), hasLength(1), reason: 'only the kit in use keeps its file');
      // no kit: the last one is unloaded, nothing is left
      midi.log.clear();
      await synth.setPadKit(null);
      await _flush();
      expect(midi.log, ['unload sf$second']);
      expect(kitFiles(), isEmpty);
    });

    test('3. while a kit loads, pad notes go to the previous kit', () async {
      await synth.setPadKit(_kit(1));
      final first = synth.debugPadSfId!;
      midi.loadGate = Completer<void>();
      final swap = synth.setPadKit(_kit(2)) as Future<void>;
      await _flush();
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log.last, startsWith('on sf$first '));
      midi.loadGate!.complete();
      await swap;
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log.last, startsWith('on sf${synth.debugPadSfId} '));
      expect(synth.debugPadSfId, isNot(first));
    });

    test('3. three kits one right after another: only the last is loaded', () async {
      final a = synth.setPadKit(_kit(1)) as Future<void>;
      final b = synth.setPadKit(_kit(2)) as Future<void>;
      final last = _kit(3);
      final c = synth.setPadKit(last) as Future<void>;
      await Future.wait([a, b, c]);
      await _flush();
      expect(midi.log.where((l) => l.startsWith('load')), hasLength(1));
      expect(midi.kitBytes[synth.debugPadSfId], last.length);
      expect(midi.log.where((l) => l.startsWith('unload')), isEmpty);
      expect(kitFiles(), hasLength(1));
    });

    test('4. the track\'s pan goes to the kit once; a first note turns the room sound off', () async {
      await synth.setPadKit(_kit(1));
      final id = synth.debugPadSfId!;
      await synth.controlChange(9, 10, 20); // the drum track panned left
      midi.log.clear();
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log, [
        'cc sf$id ch9 91=0',
        'cc sf$id ch9 93=0',
        'cc sf$id ch9 10=20',
        'on sf$id ch9 key0 vel100',
      ]);
      midi.log.clear();
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log, ['on sf$id ch9 key0 vel100'], reason: 'the same pan is not sent again');
      await synth.controlChange(9, 10, 100);
      midi.log.clear();
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log, ['cc sf$id ch9 10=100', 'on sf$id ch9 key0 vel100']);
      // a centred track sends no pan at all
      midi.log.clear();
      await synth.padNoteOn(channel: 10, key: 0);
      expect(midi.log, ['cc sf$id ch10 91=0', 'cc sf$id ch10 93=0', 'on sf$id ch10 key0 vel100']);
    });

    test('5. stop reaches the kit: everything, one track, and a channel that changes its role', () async {
      await synth.setPadKit(_kit(1));
      final id = synth.debugPadSfId!;
      await synth.padNoteOn(channel: 9, key: 0);
      midi.log.clear();
      await synth.stopAll();
      expect(midi.log, contains('stopAll sf$id'));
      midi.log.clear();
      await synth.stopChannel(9);
      expect(midi.log, contains('cc sf$id ch9 120=0'), reason: 'all sound off on that channel of the kit');
      midi.log.clear();
      await synth.releaseChannel(9);
      expect(midi.log, containsAll(['cc sf$id ch9 120=0', 'cc sf$id ch9 121=0']));
      // the next note sets the channel up again
      midi.log.clear();
      await synth.padNoteOn(channel: 9, key: 0);
      expect(midi.log.first, 'cc sf$id ch9 91=0');
    });

    test('6. a kit that cannot be loaded: the previous one keeps playing, no file is left', () async {
      await synth.setPadKit(_kit(1));
      final first = synth.debugPadSfId!;
      midi.failLoad = true;
      await expectLater(synth.setPadKit(_kit(2)) as Future<void>, throwsA(isA<PlatformException>()));
      await _flush();
      expect(synth.debugPadSfId, first);
      expect(midi.log.where((l) => l.startsWith('unload')), isEmpty);
      expect(kitFiles(), hasLength(1));
      // and the next kit loads as usual
      await synth.setPadKit(_kit(2));
      expect(synth.debugPadSfId, isNot(first));
    });

    test('kit files a killed run left behind are swept before the first kit', () async {
      File('${root.path}/tmp/humtrack_padkit_99.sf2').writeAsBytesSync([1, 2, 3]);
      File('${root.path}/tmp/other.sf2').writeAsBytesSync([1]);
      await synth.setPadKit(_kit(1));
      expect(kitFiles()..sort(), hasLength(2));
      expect(kitFiles(), isNot(contains('humtrack_padkit_99.sf2')));
      expect(kitFiles(), contains('other.sf2'));
    });
  });

  group('the kit of recorded sounds (Android path)', () {
    final library = MySoundLibrary.instance;
    setUp(() {
      library.debugUseFolder(Directory('${root.path}/looptap/mysounds'));
      PadSoundNames.forgetAll();
      MySoundKit.instance.debugReset();
    });
    tearDown(() {
      library.debugUseFolder(null);
      MySoundKit.debugOnPlay = null;
      MySoundKit.instance.debugReset();
    });

    test('7. the keys change when the engine has the new kit, not before', () async {
      final a = library.add(name: 'A', pcm: _knock(.2), source: _knock(.2));
      final b = library.add(name: 'B', pcm: _knock(.3, hz: 300), source: _knock(.3));
      final kit = MySoundKit.instance;
      kit.setSounds([a.id]);
      expect(kit.has(a.kind), isFalse, reason: 'still loading');
      expect(kit.play(a.kind, channel: 9, velocity: 100), isFalse);
      await kit.debugSettled;
      expect(kit.has(a.kind), isTrue);
      final first = synth.debugPadSfId!;

      // B comes first now: A moves from key 0 to key 1
      midi.loadGate = Completer<void>();
      kit.setSounds([b.id, a.id]);
      await _flush();
      midi.log.clear();
      expect(kit.play(a.kind, channel: 9, velocity: 100), isTrue);
      await _flush();
      expect(midi.log.last, 'on sf$first ch9 key0 vel100', reason: 'the old kit, the old key');
      expect(kit.has(b.kind), isFalse);
      midi.loadGate!.complete();
      await kit.debugSettled;
      await _flush();
      final second = synth.debugPadSfId!;
      midi.log.clear();
      expect(kit.play(a.kind, channel: 9, velocity: 100), isTrue);
      expect(kit.play(b.kind, channel: 9, velocity: 100), isTrue);
      await _flush();
      expect(midi.log, containsAll(['on sf$second ch9 key1 vel100', 'on sf$second ch9 key0 vel100']));
    });

    test('7. a failed load keeps the old kit and its keys', () async {
      final a = library.add(name: 'A', pcm: _knock(.2), source: _knock(.2));
      final b = library.add(name: 'B', pcm: _knock(.3), source: _knock(.3));
      final kit = MySoundKit.instance;
      kit.setSounds([a.id]);
      await kit.debugSettled;
      midi.failLoad = true;
      kit.setSounds([b.id, a.id]);
      await kit.debugSettled;
      expect(kit.has(a.kind), isTrue);
      expect(kit.has(b.kind), isFalse);
      midi.log.clear();
      kit.play(a.kind, channel: 9, velocity: 100);
      await _flush();
      expect(midi.log.last, contains('key0'));
    });

    test('8. a drum hit of a recorded sound reaches the kit through the player', () async {
      final a = library.add(name: 'A', pcm: _knock(.2), source: _knock(.2));
      MySoundKit.instance.setSounds([a.id]);
      await MySoundKit.instance.debugSettled;
      final id = synth.debugPadSfId!;
      midi.log.clear();
      LoopAudio.instance.playDrum(a.kind, channel: 9, vol: 1);
      await _flush();
      await _flush();
      expect(midi.log.where((l) => l.startsWith('on sf$id ch9 key0')), hasLength(1));
      // a sound whose file is not on this device: silent, nothing sent
      midi.log.clear();
      LoopAudio.instance.playDrum('my_snd_gone', channel: 9, vol: 1);
      await _flush();
      expect(midi.log.where((l) => l.startsWith('on sf$id')), isEmpty);
    });
  });
}
