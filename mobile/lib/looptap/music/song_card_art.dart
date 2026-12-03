// ui-031 (WO-12): what a song's card draws, worked out from the song.
//
// The song list holds every song whole, so nothing is stored: the art is
// made the first time a card needs it and kept on the song object (made
// again when the song's "edited" time changes). The song's saved form is
// not changed.
//
// What is drawn, in this order of choice: the first melody track that has
// notes (a line), else the first bass track (a line), else an instrument
// recording (its waveform), else a drum / sample pad track (its beats),
// else a vocal take (its waveform), else nothing.
import 'dart:math' as math;
import 'dart:ui' show Color, Offset;

import '../models/loop_models.dart';
import 'theory.dart';
import 'track_names.dart';

enum SongCardArtKind { line, beats, wave, none }

/// A note of the line: from [x0] to [x1] (0..1 of the song's length) at
/// height [y] (0 = the track's lowest note, 1 = its highest).
typedef SongCardNote = ({double x0, double x1, double y});

/// A row of beats: a drum sound and where its hits are (0..1 of the song).
typedef SongCardBeatRow = ({String kind, List<double> at});

class SongCardArt {
  const SongCardArt({
    required this.kind,
    required this.seconds,
    required this.tracks,
    this.track,
    this.color,
    this.notes = const [],
    this.ramp = 0,
    this.rows = const [],
    this.peaks = const [],
  });

  final SongCardArtKind kind;

  /// The kind of the track that is drawn (null: nothing is).
  final TrackNameKind? track;

  /// That track's colour (null: nothing is drawn).
  final Color? color;

  /// [SongCardArtKind.line]: the top voice, in time order.
  final List<SongCardNote> notes;

  /// The width (0..1 of the song) of the slope from one note to the next.
  final double ramp;

  /// [SongCardArtKind.beats]: up to three rows, top first.
  final List<SongCardBeatRow> rows;

  /// [SongCardArtKind.wave]: the take's peaks (0..1).
  final List<double> peaks;

  /// How long the song plays (every section, with its repeats).
  final int seconds;

  /// The tracks of the first section.
  final int tracks;

  static final Expando<({int? at, SongCardArt art})> _kept = Expando('song card art');

  /// How often the art was worked out (tests).
  static int debugBuilt = 0;

  /// The art of [song]: worked out once for a song as it is now.
  static SongCardArt of(Song song) {
    final at = song.updatedAt?.millisecondsSinceEpoch;
    final kept = _kept[song];
    if (kept != null && kept.at == at) return kept.art;
    final art = build(song);
    _kept[song] = (at: at, art: art);
    return art;
  }

  /// The track's metas of [section] in the order the track list shows.
  static List<TrackMeta> _ordered(Section section) {
    final metas = section.trackMetas;
    if (section.order.isEmpty) return metas;
    int rank(TrackMeta m) {
      final i = section.order.indexOf(m.id);
      return i < 0 ? section.order.length + metas.indexOf(m) : i;
    }

    return [...metas]..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  static SongCardArt build(Song song) {
    debugBuilt++;
    final sections = song.sections;
    // every section, with its repeats, at the song's tempo
    final bars = sections.fold<int>(0, (n, s) => n + s.bars * math.max(1, s.repeats));
    final seconds = song.bpm <= 0 ? 0 : (bars * kBeatsPerBar * 60 / song.bpm).round();
    if (sections.isEmpty) {
      return SongCardArt(kind: SongCardArtKind.none, seconds: seconds, tracks: 0);
    }
    final metas = _ordered(sections.first);
    final tracks = metas.length;
    // the sections once each, in order: where each starts, in steps
    final starts = <int>[];
    var total = 0;
    for (final s in sections) {
      starts.add(total);
      total += stepsForBars(s.bars);
    }
    total = math.max(1, total);

    bool hasNotes(TrackMeta m) => sections.any((s) => s.tracks[m.id]?.pitchNotes.isNotEmpty ?? false);
    bool hasHits(TrackMeta m) => sections.any((s) => s.tracks[m.id]?.drumNotes.isNotEmpty ?? false);
    List<double>? peaksOf(TrackMeta m) {
      for (final s in sections) {
        final t = s.tracks[m.id];
        if (t == null) continue;
        final clip = t.clip;
        if (clip != null && clip.isNotEmpty) return clip;
        for (final c in t.effectiveClips) {
          if (c.peaks.isNotEmpty) return c.peaks;
        }
      }
      return null;
    }

    TrackMeta? first(TrackNameKind kind, bool Function(TrackMeta) has) {
      for (final m in metas) {
        if (trackNameKind(m) == kind && has(m)) return m;
      }
      return null;
    }

    // ── a line: melody, then bass ──
    final lined = first(TrackNameKind.melody, hasNotes) ?? first(TrackNameKind.bass, hasNotes);
    if (lined != null) {
      // the top voice: of the notes that start together, the highest
      final top = <int, ({int midi, double end})>{};
      for (final (i, s) in sections.indexed) {
        final steps = stepsForBars(s.bars);
        for (final n in s.tracks[lined.id]?.pitchNotes ?? const <PitchNote>[]) {
          if (n.step < 0 || n.step >= steps) continue;
          final at = starts[i] + n.step;
          final length = math.max(.25, n.durationSteps ?? n.dur.toDouble());
          final end = math.min(starts[i] + steps.toDouble(), at + length);
          final was = top[at];
          if (was == null || n.midi > was.midi) top[at] = (midi: n.midi, end: end);
        }
      }
      final at = top.keys.toList()..sort();
      var low = 127, high = 0;
      for (final v in top.values) {
        low = math.min(low, v.midi);
        high = math.max(high, v.midi);
      }
      final span = high - low;
      return SongCardArt(
        kind: SongCardArtKind.line,
        track: trackNameKind(lined),
        color: lined.color,
        seconds: seconds,
        tracks: tracks,
        // the slope from a note to the next: a step wide at most
        ramp: 1 / total,
        notes: [
          for (final a in at)
            (
              x0: a / total,
              x1: top[a]!.end / total,
              y: span == 0 ? .5 : (top[a]!.midi - low) / span,
            ),
        ],
      );
    }

    // ── a waveform: an instrument recording ──
    SongCardArt? wave(TrackNameKind kind, Color Function(TrackMeta) color) {
      for (final m in metas) {
        if (trackNameKind(m) != kind) continue;
        final peaks = peaksOf(m);
        if (peaks == null) continue;
        return SongCardArt(
          kind: SongCardArtKind.wave,
          track: kind,
          color: color(m),
          seconds: seconds,
          tracks: tracks,
          peaks: [for (final p in peaks) p.abs().clamp(0.0, 1.0)],
        );
      }
      return null;
    }

    final recorded = wave(TrackNameKind.instrument, (_) => kAudioTrack.color);
    if (recorded != null) return recorded;

    // ── beats: drums, then a sample pad ──
    final beat = first(TrackNameKind.drums, hasHits) ?? first(TrackNameKind.samplePad, hasHits);
    if (beat != null) {
      final hits = <String, Set<int>>{};
      for (final (i, s) in sections.indexed) {
        final steps = stepsForBars(s.bars);
        for (final n in s.tracks[beat.id]?.drumNotes ?? const <DrumNote>[]) {
          if (n.step < 0 || n.step >= steps) continue;
          (hits[n.kind] ??= <int>{}).add(starts[i] + n.step);
        }
      }
      // hi-hat, snare, kick; without them the track's first three sounds
      const kit = ['hihat', 'snare', 'kick'];
      var kinds = [
        for (final k in kit)
          if (hits.containsKey(k)) k,
      ];
      if (kinds.isEmpty || trackNameKind(beat) == TrackNameKind.samplePad) {
        final own =
            sections.first.tracks[beat.id]?.drumKinds ??
            (trackNameKind(beat) == TrackNameKind.samplePad ? sections.first.fillKinds : beat.drumKinds) ??
            const <String>[];
        kinds = [
          for (final k in own)
            if (hits.containsKey(k)) k,
          for (final k in hits.keys)
            if (!own.contains(k)) k,
        ].take(3).toList();
      }
      return SongCardArt(
        kind: SongCardArtKind.beats,
        track: trackNameKind(beat),
        color: beat.color,
        seconds: seconds,
        tracks: tracks,
        rows: [
          for (final k in kinds) (kind: k, at: [for (final s in hits[k]!.toList()..sort()) s / total]),
        ],
      );
    }

    // ── a waveform: a vocal take ──
    final sung = wave(TrackNameKind.vocal, (m) => m.color);
    if (sung != null) return sung;
    return SongCardArt(kind: SongCardArtKind.none, seconds: seconds, tracks: tracks);
  }

  /// The line's corners for a box [width] px wide: x and y in 0..1 (y: 1 is
  /// the highest note). A note is a level stretch; the line slopes to the
  /// next note just before it starts; a rest keeps the height of the note
  /// before it, and the song's start has the first note's. A track of more
  /// than 400 notes is read once every 2 px instead.
  List<Offset> line(double width) {
    if (notes.isEmpty) return const [];
    if (notes.length > 400 && width > 0) {
      final count = math.max(2, (width / 2).floor());
      final out = <Offset>[];
      var i = 0;
      for (var p = 0; p < count; p++) {
        final x = p / (count - 1);
        while (i + 1 < notes.length && notes[i + 1].x0 <= x) {
          i++;
        }
        out.add(Offset(x, notes[i].y));
      }
      return out;
    }
    final out = <Offset>[Offset(0, notes.first.y)];
    for (var i = 1; i < notes.length; i++) {
      final before = notes[i - 1], n = notes[i];
      // (never back past the middle of the note before)
      final slope = math.min(ramp, (n.x0 - before.x0) / 2);
      out
        ..add(Offset(n.x0 - slope, before.y))
        ..add(Offset(n.x0, n.y));
    }
    out.add(Offset(1, notes.last.y));
    return out;
  }
}

/// "0:35": [seconds] as minutes and seconds.
String songCardLength(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// How long ago [at] was, as the card says it. One of: now (under a minute),
/// minutes, hours (today), yesterday, days (up to six), or a date.
enum SongEditedUnit { now, minutes, hours, yesterday, days, date }

({SongEditedUnit unit, int n}) songEditedAgo(DateTime at, DateTime now) {
  final gone = now.difference(at);
  if (gone.inSeconds < 60) return (unit: SongEditedUnit.now, n: 0);
  if (gone.inMinutes < 60) return (unit: SongEditedUnit.minutes, n: gone.inMinutes);
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inHours ~/ 24 + (today.difference(day).inHours % 24 >= 12 ? 1 : 0);
  if (days <= 0) return (unit: SongEditedUnit.hours, n: gone.inHours);
  if (days == 1) return (unit: SongEditedUnit.yesterday, n: 1);
  if (days <= 6) return (unit: SongEditedUnit.days, n: days);
  return (unit: SongEditedUnit.date, n: days);
}
