// ui-006 D (docs/specs/ui/ui-006-new-song-start.md): the track model behind
// "start with an empty editor". A song keeps "base tracks taken away" in the
// optional Section.removedBaseTracks. A song saved before has none (all six
// tracks show); a blank song has all six taken away; a taken-away track holds
// no data, so nothing of it reaches playback or an export.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/midi_export.dart';
import 'package:humming/looptap/music/song_util.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/state/loop_store.dart';

PitchNote _n(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2, velocity: 90);

Song _roundTrip(Song s) => Song.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

void main() {
  final baseIds = [for (final t in kTracks) t.id];

  test('a song saved before: no field in the file, all six tracks, the same file after a round trip', () {
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [_n(60, 0)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100)]);
    final song = Song(id: 'old', title: 'Old', bpm: 100, bars: 2, sections: [sec], updatedAt: DateTime.utc(2026, 11, 1));
    final json = song.toJson();
    expect(jsonEncode(json).contains('removedBaseTracks'), isFalse, reason: 'an optional field: absent when nothing is taken away');
    final back = _roundTrip(song);
    expect([for (final m in back.sections.single.trackMetas) m.id], baseIds);
    expect(jsonEncode(back.toJson()), jsonEncode(json), reason: 'read and saved again: the same content');
    // a file from a build that never knew the field
    final legacy = (jsonDecode(jsonEncode(json)) as Map<String, dynamic>);
    for (final s in legacy['sections'] as List) {
      (s as Map<String, dynamic>).remove('removedBaseTracks');
    }
    expect([for (final m in Song.fromJson(legacy).sections.single.trackMetas) m.id], baseIds);
  });

  test('a blank song: no tracks, and it stays that way through the file format', () {
    final blank = LoopStore().createBlank();
    final sec = blank.sections.single;
    expect(sec.trackMetas, isEmpty);
    expect(sec.tracks, isEmpty);
    expect(sec.removedBaseTracks, baseIds.toSet());
    final back = _roundTrip(blank);
    expect(back.sections.single.trackMetas, isEmpty);
    expect(back.sections.single.tracks, isEmpty);
    expect(jsonEncode(back.toJson()), jsonEncode(blank.toJson()));
    // a copy of the section (a new section made from it) has no tracks either
    expect(sec.deepCopy().trackMetas, isEmpty);
  });

  test('taking a base track away drops its notes; bringing it back gives an empty one', () {
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [_n(60, 0)])
      ..tracks['bass'] = TrackData(notes: [_n(36, 0)]);
    sec.removeTrack('bass');
    expect([for (final m in sec.trackMetas) m.id], baseIds.where((id) => id != 'bass'));
    expect(sec.tracks.containsKey('bass'), isFalse);
    final back = _roundTrip(Song(id: 's', title: 's', sections: [sec])).sections.single;
    expect(back.removedBaseTracks, {'bass'});
    expect(back.tracks.containsKey('bass'), isFalse);
    // the editor's add-track: out of the set, a fresh lane
    back.removedBaseTracks.remove('bass');
    back.tracks.putIfAbsent('bass', TrackData.new);
    expect([for (final m in back.trackMetas) m.id], baseIds);
    expect(back.tracks['bass']!.pitchNotes, isEmpty);
  });

  test('nothing of a taken-away track reaches playback or the MIDI export', () {
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [_n(60, 0), _n(64, 8)])
      ..tracks['bass'] = TrackData(notes: [_n(36, 0)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100)]);
    final before = flattenSong([sec]);
    expect([before.melody.length, before.bass.length, before.drums.length], [2, 1, 1]);
    sec
      ..removeTrack('bass')
      ..removeTrack('drums');
    final flat = flattenSong([sec]);
    expect(flat.melody, hasLength(2));
    expect(flat.bass, isEmpty);
    expect(flat.drums, isEmpty);
    // the blank song: nothing at all, and its MIDI file has no note-on
    final blank = LoopStore().createBlank();
    final empty = flattenSong(blank.sections);
    expect(empty.melody.isEmpty && empty.bass.isEmpty && empty.drums.isEmpty && empty.melodyDec.isEmpty && empty.beatDec.isEmpty, isTrue);
    expect(empty.extraPitched.values.every((n) => n.isEmpty) && empty.extraDrums.values.every((n) => n.isEmpty), isTrue);
    final bytes = buildMidi(empty, blank.bpm);
    var noteOns = 0;
    for (var i = 0; i + 2 < bytes.length; i++) {
      if (bytes[i] & 0xF0 == 0x90 && bytes[i + 2] > 0 && bytes[i + 1] < 128) noteOns++;
    }
    final withNotes = buildMidi(flat, 92);
    expect(withNotes.length, greaterThan(bytes.length), reason: 'the song with a melody has more in it than the blank one');
    expect(noteOns, 0);
  });
}
