// A small Standard MIDI File writer for tests (480 ticks a beat): tracks of
// (tick, bytes) events, so a test can say "a note at bar 9" in plain numbers.
import 'dart:typed_data';

const int kSmfPpq = 480, kSmfBar = kSmfPpq * 4, kSmfStep = kSmfPpq ~/ 4;

typedef SmfEvent = (int tick, List<int> bytes);

List<int> _vlq(int v) {
  final out = [v & 127];
  v >>= 7;
  while (v > 0) {
    out.insert(0, (v & 127) | 128);
    v >>= 7;
  }
  return out;
}

/// A tempo meta event at [tick] (microseconds a beat from [bpm]).
SmfEvent smfTempo(num bpm, {int tick = 0}) {
  final us = (60000000 / bpm).round();
  return (tick, [0xff, 0x51, 3, (us >> 16) & 255, (us >> 8) & 255, us & 255]);
}

/// A time signature ([beats] over a quarter note) at [tick].
SmfEvent smfMeter(int beats, {int tick = 0}) => (tick, [0xff, 0x58, 4, beats, 2, 24, 8]);

SmfEvent smfProgram(int channel, int program) => (0, [0xc0 | channel, program]);

SmfEvent smfName(String name) => (0, [0xff, 3, name.length, ...name.codeUnits]);

/// A note-on and its note-off ([start] and [length] in ticks).
List<SmfEvent> smfNote(int channel, int pitch, int start, int length, {int velocity = 100}) => [
  (start, [0x90 | channel, pitch, velocity]),
  (start + length, [0x80 | channel, pitch, 0]),
];

/// One track chunk's bytes: the events in time order, then the end of track.
List<int> smfTrack(Iterable<SmfEvent> events) {
  final sorted = events.toList();
  // a stable sort by tick (note-offs first at the same tick)
  final indexed = [for (var i = 0; i < sorted.length; i++) (i, sorted[i])]..sort((a, b) {
    final t = a.$2.$1.compareTo(b.$2.$1);
    if (t != 0) return t;
    final aOff = a.$2.$2.first & 0xf0 == 0x80 ? 0 : 1, bOff = b.$2.$2.first & 0xf0 == 0x80 ? 0 : 1;
    return aOff != bOff ? aOff.compareTo(bOff) : a.$1.compareTo(b.$1);
  });
  final out = <int>[];
  var last = 0;
  for (final (_, e) in indexed) {
    out
      ..addAll(_vlq(e.$1 - last))
      ..addAll(e.$2);
    last = e.$1;
  }
  return out..addAll([0, 0xff, 0x2f, 0]);
}

/// The file: a format-1 header and the [tracks].
Uint8List smfFile(List<List<int>> tracks) => Uint8List.fromList([
  ...'MThd'.codeUnits,
  0, 0, 0, 6,
  0, 1,
  0, tracks.length,
  kSmfPpq >> 8, kSmfPpq & 255,
  for (final t in tracks) ...[
    ...'MTrk'.codeUnits,
    (t.length >> 24) & 255,
    (t.length >> 16) & 255,
    (t.length >> 8) & 255,
    t.length & 255,
    ...t,
  ],
]);

/// A plain song: a conductor track (tempo, 4/4) and one track for each part.
Uint8List smfSong({num bpm = 120, int beats = 4, required List<List<SmfEvent>> parts, List<SmfEvent> conductor = const []}) => smfFile([
  smfTrack([smfTempo(bpm), smfMeter(beats), ...conductor]),
  for (final p in parts) smfTrack(p),
]);
