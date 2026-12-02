// dr-002 C (docs/specs/drums/dr-002-open-hihat-tom.md): what the open
// hi-hat and the tom sound like through the engine the export (and the
// Windows / iOS playback) uses, with the app's own sound file.
//
// - the open hi-hat rings on after the note-off the app sends 0.22 s after
//   a drum hit (a closed hi-hat is over by then);
// - a closed hi-hat cuts a ringing open one (the sound file puts both in one
//   exclusive class);
// - a song's rows of the two sounds go out as GM 46 and 50 on the drum
//   channel, and the tom is heard.
import 'dart:io';
import 'dart:math' as math;

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/midi_export.dart';
import 'package:humming/looptap/music/percussion.dart';
import 'package:humming/looptap/music/song_util.dart';

const _sr = 44100;
const _drums = 9;

/// The app's drum hit: a note-on, and the note-off 0.22 s later
/// (LoopAudio._fireDrum).
typedef _Hit = ({double at, int key});

/// Renders [hits] on the drum channel for [seconds]; the level (RMS) of
/// [from]..[to] seconds.
double _level(Uint8List sf2, List<_Hit> hits, {double seconds = 1.4, required double from, required double to, int kit = 0}) {
  final synth = Synthesizer.loadByteData(
    ByteData.sublistView(sf2),
    SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false),
  );
  synth.processMidiMessage(channel: _drums, command: 0xC0, data1: kit, data2: 0);
  final events = <({double at, bool on, int key})>[
    for (final h in hits) ...[(at: h.at, on: true, key: h.key), (at: h.at + .22, on: false, key: h.key)],
  ]..sort((a, b) => a.at.compareTo(b.at));
  final total = (seconds * _sr).round();
  final l = Float32List(total), r = Float32List(total);
  var pos = 0;
  void renderTo(int end) {
    if (end <= pos) return;
    final bl = Float32List(end - pos), br = Float32List(end - pos);
    synth.render(bl, br);
    l.setRange(pos, end, bl);
    r.setRange(pos, end, br);
    pos = end;
  }

  for (final e in events) {
    renderTo((e.at * _sr).round().clamp(0, total));
    if (e.on) {
      synth.noteOn(channel: _drums, key: e.key, velocity: 100);
    } else {
      synth.noteOff(channel: _drums, key: e.key);
    }
  }
  renderTo(total);
  var sum = 0.0;
  final a = (from * _sr).round(), b = (to * _sr).round();
  for (var i = a; i < b; i++) {
    sum += l[i] * l[i];
  }
  return math.sqrt(sum / (b - a));
}

void main() {
  late Uint8List gm;
  setUpAll(() => gm = File('assets/sounds/GeneralUser-GS.sf2').readAsBytesSync());

  // every GM kit of the app's list (instruments.dart kDrumKits)
  const kits = {'Standard': 0, 'Room': 8, 'Power': 16, 'Electronic': 24, 'TR-808': 25, 'Jazz': 32, 'Brush': 40, 'Orchestra': 48};

  // The Orchestra kit has timpani where the other kits have their hi-hats
  // and toms (keys 41 to 53): its "hi-hat" row was a timpani note before
  // this too. The hi-hat tests leave it out; it only has to sound.
  final hatKits = Map.of(kits)..remove('Orchestra');

  test('8. the open hi-hat is heard and rings longer than the closed one (after the 0.22 s note-off)', () {
    for (final MapEntry(key: name, value: kit) in hatKits.entries) {
      final openHit = _level(gm, [(at: 0, key: 46)], from: 0, to: .2, kit: kit);
      final open = _level(gm, [(at: 0, key: 46)], from: .3, to: .6, kit: kit);
      final closed = _level(gm, [(at: 0, key: 42)], from: .3, to: .6, kit: kit);
      // ignore: avoid_print
      print('[dr-002] $name: open hit ${openHit.toStringAsFixed(4)}, ringing ${open.toStringAsFixed(4)}, closed by then ${closed.toStringAsFixed(4)}');
      expect(openHit, greaterThan(.003), reason: '$name: the open hi-hat sounds');
      expect(open, greaterThan(closed * 2), reason: '$name: it is still ringing when a closed one is over');
    }
  });

  test('8. a closed hi-hat cuts the ringing open hi-hat', () {
    for (final MapEntry(key: name, value: kit) in hatKits.entries) {
      // (after the closed hi-hat's own short sound is over)
      final alone = _level(gm, [(at: 0, key: 46)], from: .45, to: .7, kit: kit);
      final cut = _level(gm, [(at: 0, key: 46), (at: .15, key: 42)], from: .45, to: .7, kit: kit);
      // ignore: avoid_print
      print('[dr-002] $name: open alone ${alone.toStringAsFixed(4)}, after a closed one ${cut.toStringAsFixed(4)}');
      expect(cut, lessThan(alone * .6), reason: '$name: the open hi-hat stopped');
    }
  });

  test('the tom is heard in every GM kit, and the key of the open hi-hat in the Orchestra kit too', () {
    for (final MapEntry(key: name, value: kit) in kits.entries) {
      final tom = _level(gm, [(at: 0, key: 50)], from: 0, to: .3, kit: kit);
      expect(tom, greaterThan(.003), reason: name);
    }
    expect(_level(gm, [(at: 0, key: 46)], from: 0, to: .3, kit: kits['Orchestra']!), greaterThan(.003));
  });

  test('the hip-hop kit: an open hi-hat, no tom (a known limit, as its crash and ride)', () {
    final file = File('assets/sounds/hiphop_kit.sf2').readAsBytesSync();
    final synth = Synthesizer.loadByteData(ByteData.sublistView(file), SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false));
    double hit(int key) {
      synth.noteOffAll(immediate: true);
      // (the kit is the file's first preset, on an ordinary channel, as the app loads it)
      synth.noteOn(channel: 0, key: key, velocity: 100);
      final l = Float32List(_sr ~/ 4), r = Float32List(_sr ~/ 4);
      synth.render(l, r);
      var sum = 0.0;
      for (final v in l) {
        sum += v * v;
      }
      return math.sqrt(sum / l.length);
    }

    expect(hit(46), greaterThan(.003), reason: 'the open hi-hat is in the kit');
    expect(hit(50), lessThan(.0005), reason: 'no tom in the kit');
    expect(hit(57), lessThan(.0005), reason: 'nor a crash (as before)');
  });

  test('7. a song\'s open hi-hat and tom rows go out as GM 46 and 50 on the drum channel', () {
    final flat = FlatSong(
      const [],
      const [],
      [
        DrumNote(kind: kOpenHihatKind, step: 0, velocity: 100),
        DrumNote(kind: kTomKind, step: 8, velocity: 100),
        DrumNote(kind: 'kick', step: 16, velocity: 100),
      ],
      32,
    );
    final midi = buildMidi(flat, 120, tracks: const {'drums'});
    final file = MidiFile.fromByteData(ByteData.sublistView(midi));
    expect(file.length.inMilliseconds, greaterThan(500));
    // the bytes of the note-ons: status 0x99 (channel 10), the key, a velocity
    bool noteOn(int key) {
      for (var i = 0; i + 2 < midi.length; i++) {
        if (midi[i] == 0x99 && midi[i + 1] == key && midi[i + 2] > 0) return true;
      }
      return false;
    }

    expect(noteOn(46), isTrue, reason: 'the open hi-hat');
    expect(noteOn(50), isTrue, reason: 'the tom');
    expect(noteOn(36), isTrue, reason: 'the kick');
  });
}
