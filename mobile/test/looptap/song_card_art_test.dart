// ui-031 (docs/specs/ui/ui-031-song-card-melody-line.md, WO-12): what a
// song's card draws, worked out from the song: which track, the line's
// corners, the beats, the waveform, the song's length, "edited" as words.
// No screen here. The numbers in the test names are the spec's acceptance
// tests.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/song_card_art.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/track_names.dart';
import 'package:humming/looptap/theme/tokens.dart';

PitchNote note(int midi, int step, [int dur = 1]) => PitchNote(midi: midi, freq: 440, step: step, dur: dur);

/// A section with the tracks [tracks] (base track ids) and what is in them.
Section section(
  String id, {
  int bars = 2,
  int repeats = 1,
  List<String> tracks = const ['melody', 'bass', 'drums', 'vocal'],
  List<PitchNote> melody = const [],
  List<PitchNote> bass = const [],
  List<DrumNote> drums = const [],
  List<double>? vocal,
  List<TrackRef> extras = const [],
}) {
  final s = Section(
    id: id,
    name: id,
    bars: bars,
    repeats: repeats,
    extras: extras,
    removedBaseTracks: {
      for (final t in kTracks)
        if (!tracks.contains(t.id)) t.id,
    },
  );
  if (tracks.contains('melody')) s.tracks['melody'] = TrackData(notes: List.of(melody));
  if (tracks.contains('bass')) s.tracks['bass'] = TrackData(notes: List.of(bass));
  if (tracks.contains('drums')) s.tracks['drums'] = TrackData(drums: List.of(drums));
  if (tracks.contains('vocal')) s.tracks['vocal'] = TrackData(clip: vocal);
  return s;
}

Song song(List<Section> sections, {int bpm = 120, String id = 's'}) =>
    Song(id: id, title: 'Song', bpm: bpm, sections: sections);

void main() {
  group('the line', () {
    test('1. two melodies give two lines; the same song gives the same line every time', () {
      final a = SongCardArt.build(song([section('A', melody: [note(60, 0, 4), note(64, 4, 4), note(67, 8, 8)])]));
      final b = SongCardArt.build(song([section('A', melody: [note(67, 0, 4), note(62, 4, 4), note(60, 8, 8)])]));
      expect(a.kind, SongCardArtKind.line);
      expect(a.line(200), isNot(b.line(200)));
      final again = SongCardArt.build(song([section('A', melody: [note(60, 0, 4), note(64, 4, 4), note(67, 8, 8)])]));
      expect(again.line(200), a.line(200));
    });

    test('2. a note is a level stretch of its length; the highest note is at the top, the lowest at the bottom', () {
      // 2 bars = 32 steps: C4 for 8, G4 for 8, a rest of 8, E4 for 8
      final art = SongCardArt.build(song([section('A', melody: [note(60, 0, 8), note(67, 8, 8), note(64, 24, 8)])]));
      expect(art.track, TrackNameKind.melody);
      expect(art.color, LT.lime);
      expect([for (final n in art.notes) n.x0], [0, .25, .75]);
      expect([for (final n in art.notes) n.x1], [.25, .5, 1]);
      expect(art.notes[0].y, 0, reason: 'the lowest');
      expect(art.notes[1].y, 1, reason: 'the highest');
      expect(art.notes[2].y, closeTo(4 / 7, 1e-9));
      final line = art.line(300);
      expect(line.first, const Offset(0, 0));
      expect(line.last, Offset(1, art.notes[2].y));
      // level until just before the next note, then the slope to it
      expect(line[1].dy, 0);
      expect(line[1].dx, closeTo(.25 - 1 / 32, 1e-9));
      expect(line[2], const Offset(.25, 1));
      // the rest (0.5 to 0.75) keeps the height of the note before it
      expect(line[3].dy, 1);
      expect(line[3].dx, closeTo(.75 - 1 / 32, 1e-9));
      expect(line[4].dx, .75);
    });

    test('2. one pitch only: a level line in the middle; a rest at the start has the first note\'s height', () {
      final art = SongCardArt.build(song([section('A', melody: [note(62, 8, 4), note(62, 16, 4)])]));
      expect({for (final p in art.line(200)) p.dy}, {.5});
      expect(art.line(200).first.dx, 0);
    });

    test('2. notes that start together: the highest one', () {
      final art = SongCardArt.build(song([section('A', melody: [note(60, 0, 4), note(64, 0, 4), note(67, 0, 4), note(60, 16, 4)])]));
      expect(art.notes, hasLength(2));
      expect(art.notes.first.y, 1, reason: 'G4 of the chord');
      expect(art.notes.last.y, 0);
    });

    test('3. two sections follow each other; a repeat does not make the line longer', () {
      final once = SongCardArt.build(
        song([
          section('A', bars: 2, melody: [note(60, 0, 4)]),
          section('B', bars: 2, melody: [note(72, 0, 4)]),
        ]),
      );
      expect([for (final n in once.notes) n.x0], [0, .5]);
      expect([for (final n in once.notes) n.y], [0, 1]);
      final repeated = SongCardArt.build(
        song([
          section('A', bars: 2, repeats: 3, melody: [note(60, 0, 4)]),
          section('B', bars: 2, melody: [note(72, 0, 4)]),
        ]),
      );
      expect([for (final n in repeated.notes) n.x0], [0, .5]);
      expect(repeated.seconds, greaterThan(once.seconds), reason: 'the length counts the repeats');
    });

    test('4. more than 400 notes: a corner every 2 px at most', () {
      final many = [for (var i = 0; i < 512; i++) note(60 + i % 12, i)];
      final art = SongCardArt.build(song([section('A', bars: 32, melody: many)]));
      expect(art.notes.length, 512);
      expect(art.line(196).length, lessThanOrEqualTo(98));
      expect(art.line(196).first.dx, 0);
      expect(art.line(196).last.dx, 1);
      // 400 notes or fewer keep every corner
      final some = SongCardArt.build(song([section('A', bars: 8, melody: [for (var i = 0; i < 100; i++) note(60 + i % 5, i)])]));
      expect(some.line(196).length, 2 + 99 * 2);
    });
  });

  group('5. what is drawn', () {
    final kick = [DrumNote(kind: 'kick', step: 0)];
    test('a melody first; a melody track without notes is passed over', () {
      final art = SongCardArt.build(song([section('A', melody: [note(60, 0)], bass: [note(40, 0)], drums: kick, vocal: [.5, .6])]));
      expect((art.kind, art.track, art.color), (SongCardArtKind.line, TrackNameKind.melody, LT.lime));
      // the melody is empty, a second melody track (an added one) has notes
      final second = section('A', extras: const [TrackRef('melody_x1', 'melody')], bass: [note(40, 0)]);
      second.tracks['melody_x1'] = TrackData(notes: [note(72, 4)]);
      final other = SongCardArt.build(song([second]));
      expect((other.kind, other.track), (SongCardArtKind.line, TrackNameKind.melody));
      expect(other.notes.single.x0, 4 / 32);
    });

    test('then the bass', () {
      final art = SongCardArt.build(song([section('A', bass: [note(40, 0), note(43, 8)], drums: kick, vocal: [.5])]));
      expect((art.kind, art.track, art.color), (SongCardArtKind.line, TrackNameKind.bass, LT.blue));
    });

    test('then an instrument recording (its waveform, violet)', () {
      final s = section('A', drums: kick, vocal: [.2, .3], extras: [TrackRef('${kGuitarInputTrack.id}_x1', 'audio')]);
      s.tracks['${kGuitarInputTrack.id}_x1'] = TrackData(clip: [.4, .8, .1]);
      final art = SongCardArt.build(song([s]));
      expect((art.kind, art.track, art.color), (SongCardArtKind.wave, TrackNameKind.instrument, kAudioTrack.color));
      expect(art.peaks, [.4, .8, .1]);
    });

    test('then the drums, then a vocal take (pink), then nothing', () {
      final drums = SongCardArt.build(song([section('A', drums: kick, vocal: [.5, .9])]));
      expect((drums.kind, drums.track), (SongCardArtKind.beats, TrackNameKind.drums));
      final vocal = SongCardArt.build(song([section('A', vocal: [.5, .9])]));
      expect((vocal.kind, vocal.track, vocal.color), (SongCardArtKind.wave, TrackNameKind.vocal, LT.pink));
      expect(vocal.peaks, [.5, .9]);
      final none = SongCardArt.build(song([section('A')]));
      expect((none.kind, none.track, none.color), (SongCardArtKind.none, null, null));
      expect(none.tracks, 4);
      final noTracks = SongCardArt.build(song([section('A', tracks: const [])]));
      expect((noTracks.kind, noTracks.tracks), (SongCardArtKind.none, 0));
    });
  });

  group('6. the beats', () {
    test('hi-hat, snare, kick: three rows, a hit where its note is', () {
      final art = SongCardArt.build(
        song([
          section(
            'A',
            drums: [
              DrumNote(kind: 'kick', step: 0),
              DrumNote(kind: 'kick', step: 16),
              DrumNote(kind: 'snare', step: 8),
              DrumNote(kind: 'hihat', step: 4),
              DrumNote(kind: 'crash', step: 0),
            ],
          ),
        ]),
      );
      expect([for (final r in art.rows) r.kind], ['hihat', 'snare', 'kick']);
      expect(art.rows[2].at, [0, .5]);
      expect(art.rows[1].at, [.25]);
      expect(art.rows[0].at, [.125]);
    });

    test('a sample pad: its first three sounds', () {
      final s = section('A', tracks: const ['beatDec']);
      s.tracks['beatDec'] = TrackData(
        drumKinds: ['clap', 'shaker', 'tambourine', 'cowbell'],
        drums: [
          DrumNote(kind: 'cowbell', step: 0),
          DrumNote(kind: 'shaker', step: 2),
          DrumNote(kind: 'clap', step: 4),
          DrumNote(kind: 'tambourine', step: 6),
        ],
      );
      final art = SongCardArt.build(song([s]));
      expect((art.kind, art.track), (SongCardArtKind.beats, TrackNameKind.samplePad));
      expect([for (final r in art.rows) r.kind], ['clap', 'shaker', 'tambourine']);
    });

    test('drums with none of the three: the sounds it has', () {
      final art = SongCardArt.build(song([section('A', drums: [DrumNote(kind: 'crash', step: 0), DrumNote(kind: 'ride', step: 8)])]));
      expect({for (final r in art.rows) r.kind}, {'crash', 'ride'});
    });
  });

  group('7, 8. the words under the title', () {
    test('7. the length counts every section with its repeats', () {
      // 2 bars x 2 and 4 bars at 120 BPM: 8 bars = 32 beats = 16 s
      final art = SongCardArt.build(song([section('A', bars: 2, repeats: 2), section('B', bars: 4)]));
      expect(art.seconds, 16);
      expect(songCardLength(art.seconds), '0:16');
      expect(songCardLength(75), '1:15');
      expect(songCardLength(0), '0:00');
    });

    test('8. how long ago: now, minutes, hours today, yesterday, days, then a date', () {
      final now = DateTime(2026, 12, 3, 15, 0);
      ({SongEditedUnit unit, int n}) ago(Duration d) => songEditedAgo(now.subtract(d), now);
      expect(ago(const Duration(seconds: 30)).unit, SongEditedUnit.now);
      expect(ago(const Duration(minutes: 5)), (unit: SongEditedUnit.minutes, n: 5));
      expect(ago(const Duration(hours: 3)), (unit: SongEditedUnit.hours, n: 3));
      expect(ago(const Duration(hours: 16)).unit, SongEditedUnit.yesterday, reason: '23:00 the day before');
      expect(ago(const Duration(days: 1, hours: 2)).unit, SongEditedUnit.yesterday);
      expect(ago(const Duration(days: 3)), (unit: SongEditedUnit.days, n: 3));
      expect(ago(const Duration(days: 6)), (unit: SongEditedUnit.days, n: 6));
      expect(ago(const Duration(days: 7)).unit, SongEditedUnit.date);
      expect(ago(const Duration(days: 20)).unit, SongEditedUnit.date);
      // just after midnight, edited twenty minutes ago: still minutes
      expect(songEditedAgo(DateTime(2026, 12, 2, 23, 50), DateTime(2026, 12, 3, 0, 10)), (unit: SongEditedUnit.minutes, n: 20));
      // a clock that ran ahead: "now"
      expect(songEditedAgo(now.add(const Duration(minutes: 3)), now).unit, SongEditedUnit.now);
    });
  });

  group('14, 15. worked out once, nothing stored', () {
    test('14. a song is worked out once; again when it was edited; a hundred songs take little time', () {
      final songs = [
        for (var i = 0; i < 100; i++)
          song(
            [
              section('A', bars: 8, melody: [for (var n = 0; n < 100; n++) note(60 + (n * (i + 3)) % 14, n)]),
              section('B', bars: 8, melody: [for (var n = 0; n < 100; n++) note(60 + (n * (i + 5)) % 11, n)]),
            ],
            id: 's$i',
          )..updatedAt = DateTime(2026, 12, 1),
      ];
      SongCardArt.debugBuilt = 0;
      final watch = Stopwatch()..start();
      for (final s in songs) {
        SongCardArt.of(s).line(280);
      }
      final first = watch.elapsedMicroseconds;
      expect(SongCardArt.debugBuilt, 100);
      watch.reset();
      for (final s in songs) {
        SongCardArt.of(s).line(280);
      }
      final second = watch.elapsedMicroseconds;
      expect(SongCardArt.debugBuilt, 100, reason: 'not worked out again');
      // ignore: avoid_print
      print('[song card art] 100 songs x 200 notes: first ${(first / 1000).toStringAsFixed(1)} ms, again ${(second / 1000).toStringAsFixed(1)} ms');
      expect(first, lessThan(500000), reason: 'well under half a second');
      // edited: once more for that song
      songs.first.updatedAt = DateTime(2026, 12, 2);
      SongCardArt.of(songs.first);
      expect(SongCardArt.debugBuilt, 101);
    });

    test('15. the song\'s saved form is as it was (no new value; the old thumbnail is still there)', () {
      final s = song([section('A', melody: [note(60, 0, 4)])])..updatedAt = DateTime(2026, 12, 1);
      final before = jsonEncode(s.toJson());
      SongCardArt.of(s);
      expect(jsonEncode(s.toJson()), before);
      expect(s.toJson().keys, contains('wave'));
    });
  });
}
