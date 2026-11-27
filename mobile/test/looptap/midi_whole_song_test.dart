// ui-006 C (docs/specs/ui/ui-006-new-song-start.md): a whole MIDI file as a
// new song. Sections of 8 bars (the last one 1 / 2 / 4 / 8), a part gets its
// track once for the whole file, the base tracks no part uses are hidden,
// and the files that cannot be opened say why.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/midi_import.dart';
import 'package:humming/looptap/music/song_util.dart';

import '../support/smf_builder.dart';

Song whole(Uint8List bytes, {String title = 'demo'}) => MidiReference.parse(bytes).wholeSong(title: title);

MidiFailReason? failure(Uint8List bytes) {
  try {
    whole(bytes);
  } on MidiOpenFailure catch (e) {
    return e.reason;
  }
  return null;
}

/// One short note in each of the bars [from]..[to] (1-based), on [channel].
List<SmfEvent> everyBar(int channel, int pitch, int from, int to) => [
  for (var b = from; b <= to; b++) ...smfNote(channel, pitch, (b - 1) * kSmfBar, kSmfStep * 2),
];

void main() {
  test('20 bars, two pitched parts and a drum part: A (8), B (8), C (4); only the tracks of the file', () {
    final song = whole(
      smfSong(
        bpm: 96,
        parts: [
          [smfName('Lead'), smfProgram(0, 80), ...everyBar(0, 72, 1, 20)],
          [smfProgram(1, 33), ...everyBar(1, 40, 1, 20)],
          [...everyBar(9, 36, 1, 20), ...smfNote(9, 38, kSmfBar * 8 + kSmfPpq, kSmfStep)],
        ],
      ),
      title: 'my tune',
    );
    expect(song.title, 'my tune');
    expect(song.bpm, 96);
    expect([for (final s in song.sections) '${s.name}:${s.bars}'], ['A:8', 'B:8', 'C:4']);
    expect(song.sections.map((s) => s.autoName), everyElement(isTrue));
    expect(song.sections.map((s) => s.id).toSet(), hasLength(3));
    for (final s in song.sections) {
      expect([for (final m in s.trackMetas) m.id], unorderedEquals(['melody', 'melodyDec', 'drums']), reason: 'section ${s.name}');
      expect(s.removedBaseTracks, {'bass', 'beatDec', 'vocal'});
      expect(s.tracks.keys, unorderedEquals(['melody', 'melodyDec', 'drums']));
      expect(s.tracks['melody']!.pitchNotes, hasLength(s.bars));
      expect([for (final n in s.tracks['melody']!.pitchNotes) n.step], [for (var b = 0; b < s.bars; b++) b * 16]);
      expect(s.tracks['melody']!.pitchNotes.first.midi, 72);
      expect(s.tracks['melody']!.pitchNotes.first.durationSteps, 2);
      expect(s.tracks['melodyDec']!.pitchNotes.first.midi, 40);
      expect(s.tracks['melody']!.label, startsWith('Lead'));
      // the same drum rows in every section (the snare plays only in B)
      expect(s.tracks['drums']!.drumKinds, song.sections.first.tracks['drums']!.drumKinds);
      expect(s.tracks['drums']!.drumKinds, hasLength(2));
    }
    expect(song.sections[1].tracks['drums']!.drumNotes, hasLength(9));
    expect(song.sections[1].tracks['drums']!.drumNotes.where((n) => n.step == 4), hasLength(1));
    expect(song.instruments, {'melody': 80, 'melodyDec': 33, 'drums': 0});
    // it saves and loads as it is
    final back = Song.fromJson(jsonDecode(jsonEncode(song.toJson())) as Map<String, dynamic>);
    expect([for (final s in back.sections) '${s.name}:${s.bars}:${s.trackMetas.length}'], ['A:8:3', 'B:8:3', 'C:4:3']);
    // and plays only the tracks it has
    final flat = flattenSong(song.sections);
    expect(flat.steps, 20 * 16);
    expect(flat.melody, hasLength(20));
    expect(flat.melodyDec, hasLength(20));
    expect(flat.drums, hasLength(21));
    expect(flat.bass, isEmpty);
    expect(flat.beatDec, isEmpty);
    expect(flat.extraPitched, isEmpty);
  });

  test('the last section is the smallest of 1 / 2 / 4 / 8 bars the rest fits in', () {
    List<int> bars(int fileBars) => [for (final s in whole(smfSong(parts: [everyBar(0, 60, 1, fileBars)])).sections) s.bars];
    expect(bars(1), [1]);
    expect(bars(2), [2]);
    expect(bars(3), [4]);
    expect(bars(5), [8]);
    expect(bars(8), [8]);
    expect(bars(9), [8, 1]);
    expect(bars(11), [8, 4]);
    expect(bars(13), [8, 8]);
    expect(bars(16), [8, 8]);
    expect(bars(17), [8, 8, 1]);
    final names = [for (final s in whole(smfSong(parts: [everyBar(0, 60, 1, 128)])).sections) s.name];
    expect(names.join(), 'ABCDEFGHIJKLMNOP', reason: '128 bars = 16 sections');
  });

  test('the empty bars before the first note stay; the silence after the last note is not a bar', () {
    final song = whole(
      smfSong(
        parts: [smfNote(0, 60, kSmfBar * 2 + kSmfPpq, kSmfPpq)],
        // a tempo-track marker long after the last note
        conductor: [(kSmfBar * 40, [0xff, 6, 1, 0x41])],
      ),
    );
    expect([for (final s in song.sections) s.bars], [4], reason: 'the note ends in bar 3');
    final n = song.sections.single.tracks['melody']!.pitchNotes.single;
    expect(n.step, 32 + 4);
    expect(n.durationSteps, 4);
  });

  test('a note over the end of a section is cut there and goes on in the next; a short overlap does not', () {
    final song = whole(
      smfSong(
        parts: [
          [
            // from the last beat of bar 8 to the end of the first beat of bar 9
            ...smfNote(0, 60, kSmfBar * 8 - kSmfPpq, kSmfPpq * 2),
            // a legato overlap: 30 ticks into bar 9
            ...smfNote(0, 64, kSmfBar * 8 - kSmfPpq, kSmfPpq + 30),
            ...smfNote(0, 67, kSmfBar * 9, kSmfPpq),
          ],
          // a drum hit that rings over the end of bar 8: once, in A
          [...smfNote(9, 49, kSmfBar * 8 - kSmfStep, kSmfPpq), ...smfNote(9, 36, kSmfBar * 9, kSmfStep)],
        ],
      ),
    );
    final a = song.sections[0], b = song.sections[1];
    expect([a.bars, b.bars], [8, 2]);
    final aNotes = {for (final n in a.tracks['melody']!.pitchNotes) n.midi: n};
    expect(aNotes[60]!.step, 124);
    expect(aNotes[60]!.durationSteps, 4, reason: 'cut at the end of the section');
    expect(aNotes[64]!.durationSteps, 4);
    final bNotes = b.tracks['melody']!.pitchNotes;
    expect([for (final n in bNotes) '${n.midi}@${n.step}'], unorderedEquals(['60@0', '67@16']), reason: 'the rest of 60 goes on; the 30 ticks of 64 do not');
    expect(bNotes.firstWhere((n) => n.midi == 60).durationSteps, 4);
    expect(a.tracks['drums']!.drumNotes, hasLength(1));
    expect(a.tracks['drums']!.drumNotes.single.step, 127);
    expect(b.tracks['drums']!.drumNotes, hasLength(1), reason: 'the crash is not hit again in B');
    expect(b.tracks['drums']!.drumNotes.single.step, 16);
  });

  test('a part keeps one track for the whole file: a part that starts late, the fourth pitched part', () {
    final song = whole(
      smfSong(
        parts: [
          everyBar(0, 60, 1, 16),
          everyBar(1, 48, 9, 16), // silent in A
          everyBar(2, 36, 1, 16),
          [smfProgram(3, 48), ...everyBar(3, 67, 9, 16)], // the fourth: an added track
          everyBar(9, 36, 1, 16),
        ],
      ),
    );
    expect(song.sections, hasLength(2));
    for (final s in song.sections) {
      expect([for (final m in s.trackMetas) m.id], unorderedEquals(['melody', 'melodyDec', 'bass', 'drums', 'midi_lane_0']), reason: s.name);
      expect([for (final e in s.extras) '${e.id}:${e.type}'], ['midi_lane_0:melody']);
      expect(s.removedBaseTracks, {'beatDec', 'vocal'});
    }
    // the parts take their tracks in the order they are first heard (the
    // passage import's rule): the part that starts in bar 9 is the third
    expect(song.sections[0].tracks['melodyDec']!.pitchNotes.first.midi, 36);
    expect(song.sections[0].tracks['bass']!.pitchNotes, isEmpty);
    expect(song.sections[1].tracks['bass']!.pitchNotes.first.midi, 48);
    expect(song.sections[0].tracks['midi_lane_0']!.pitchNotes, isEmpty);
    expect(song.sections[1].tracks['midi_lane_0']!.pitchNotes, hasLength(8));
    expect(song.instruments['midi_lane_0'], 48);
    // the two lists are not one object shared by the sections
    expect(identical(song.sections[0].extras, song.sections[1].extras), isFalse);
  });

  test('only drums in the file: a song with only the drum track', () {
    final song = whole(smfSong(parts: [everyBar(9, 36, 1, 4)]));
    expect([for (final m in song.sections.single.trackMetas) m.id], ['drums']);
    expect(song.sections.single.tracks['drums']!.drumNotes, hasLength(4));
  });

  group('files that cannot be opened say why', () {
    test('the tempo changes', () {
      expect(failure(smfSong(parts: [everyBar(0, 60, 1, 4)], conductor: [smfTempo(90, tick: kSmfBar * 2)])), MidiFailReason.tempo);
    });
    test('not in 4/4', () {
      expect(failure(smfSong(beats: 3, parts: [everyBar(0, 60, 1, 4)])), MidiFailReason.meter);
    });
    test('the tempo is not a whole number from 40 to 240', () {
      expect(failure(smfSong(bpm: 300, parts: [everyBar(0, 60, 1, 4)])), MidiFailReason.bpm);
      expect(failure(smfSong(bpm: 30, parts: [everyBar(0, 60, 1, 4)])), MidiFailReason.bpm);
      expect(failure(smfSong(bpm: 120.5, parts: [everyBar(0, 60, 1, 4)])), MidiFailReason.bpm);
      expect(failure(smfSong(bpm: 240, parts: [everyBar(0, 60, 1, 4)])), isNull);
      expect(failure(smfSong(bpm: 40, parts: [everyBar(0, 60, 1, 4)])), isNull);
    });
    test('longer than 128 bars', () {
      expect(failure(smfSong(parts: [everyBar(0, 60, 1, 129)])), MidiFailReason.tooLong);
      expect(failure(smfSong(parts: [everyBar(0, 60, 1, 128)])), isNull);
    });
    test('too many parts', () {
      // three base pitched tracks and ten added ones: thirteen is the most
      List<List<SmfEvent>> parts(int n) => [for (var i = 0; i < n; i++) everyBar(0, 60 + i, 1, 2)];
      expect(failure(smfSong(parts: parts(13))), isNull);
      expect(failure(smfSong(parts: parts(14))), MidiFailReason.tooManyParts);
    });
    test('no notes at all', () {
      expect(failure(smfSong(parts: [[smfProgram(0, 5)]])), MidiFailReason.empty);
    });
    test('not a MIDI file: an error without a reason', () {
      expect(() => whole(Uint8List.fromList(List.filled(64, 7))), throwsA(isA<FormatException>().having((e) => e is MidiOpenFailure, 'has a reason', isFalse)));
    });
  });
}
