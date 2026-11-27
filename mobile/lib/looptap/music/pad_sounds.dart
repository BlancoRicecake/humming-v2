// ui-010 D ("내 소리"): a sound the user recorded, as a sample pad's kind.
//
// A pad's kind is a string. The built-in sounds are names ('clap') or GM
// keys ('midi_45'); a recorded sound is `my_<id>`, and its audio is the file
// `<id>.wav` of the sound library (state/my_sound_library.dart). A sound
// never changes once written ("change it again" writes a new id), so a kind
// always means the same audio.
import 'dart:math' as math;
import 'dart:typed_data';

const String kMySoundPrefix = 'my_';

/// Recording stops by itself here.
const int kMySoundMaxMs = 5000;

/// The library holds at most this many sounds (one kit, one key each).
const int kMySoundLibraryMax = 100;

/// Every sound of the library is this: mono, 16 bit.
const int kMySoundRate = 44100;

bool isMySoundKind(String kind) => kind.startsWith(kMySoundPrefix);

/// The first key of a kit that leaves the app (C1): the sounds sit on the
/// keys from here up, in the order they are given.
const int kExportPadFirstKey = 24;

/// The key of each sound of a kit that leaves the app (an exported .sf2 and
/// the .mid that goes with it use the same ones). At most 104 sounds.
Map<String, int> exportPadKeys(Iterable<String> kinds) {
  final keys = <String, int>{};
  for (final kind in kinds) {
    if (keys.length >= 128 - kExportPadFirstKey) break;
    keys.putIfAbsent(kind, () => kExportPadFirstKey + keys.length);
  }
  return keys;
}

String mySoundKind(String id) => '$kMySoundPrefix$id';

/// The sound id of a `my_<id>` kind.
String mySoundIdOf(String kind) => kind.substring(kMySoundPrefix.length);

/// An id is lower-case letters and digits only (it is a file name and part
/// of widget keys).
bool isMySoundId(String id) => RegExp(r'^[a-z0-9]{4,32}$').hasMatch(id);

/// The names of the recorded sounds the screen may have to draw (the open
/// song's and the library's), by kind. Drawing code (`drumLabel`,
/// `drumSpecsFor`) has no song at hand, so the editor and the library keep
/// this current.
class PadSoundNames {
  PadSoundNames._();
  static final Map<String, String> _names = {};

  static String? of(String kind) => _names[kind];

  /// Add or replace names (kind → name); nothing is forgotten, so a sound
  /// deleted from the library still reads by its name on a pad.
  static void learn(Map<String, String> names) => _names.addAll(names);

  static void forgetAll() => _names.clear();
}

/// Where a recording starts and ends being sound: the first and last sample
/// within [dropDb] of the loudest one, with [leadMs] kept before the start.
/// Null when it holds nothing loud enough to be a sound ([floor] of full
/// scale at its loudest).
///
/// The lead is short on purpose: whatever is kept before the sound is how
/// late the pad answers a hit.
({int start, int end})? soundBounds(
  Int16List pcm, {
  int rate = kMySoundRate,
  double dropDb = 40,
  int leadMs = 3,
  double floor = 0.02,
}) {
  var peak = 0;
  for (final v in pcm) {
    final a = v < 0 ? -v : v;
    if (a > peak) peak = a;
  }
  if (peak < floor * 32768) return null;
  final gate = peak * math.pow(10, -dropDb / 20);
  var first = 0, last = pcm.length - 1;
  while (first < pcm.length && pcm[first].abs() < gate) {
    first++;
  }
  while (last > first && pcm[last].abs() < gate) {
    last--;
  }
  final lead = rate * leadMs ~/ 1000;
  final start = math.max(0, first - lead);
  // the tail of a sound dies away under the gate: keep a little of it
  final end = math.min(pcm.length, last + 1 + rate * 30 ~/ 1000);
  return (start: start, end: end);
}

/// [pcm] from [start] to [end], smoothed at both cuts so a cut in the middle
/// of a wave does not click: [fadeInMs] at the start (shorter than the lead
/// [soundBounds] keeps, so the attack itself is untouched) and [fadeOutMs]
/// at the end.
Int16List cutSound(
  Int16List pcm,
  int start,
  int end, {
  int rate = kMySoundRate,
  int fadeInMs = 2,
  int fadeOutMs = 5,
}) {
  final a = start.clamp(0, pcm.length), b = end.clamp(a, pcm.length);
  final out = Int16List.fromList(pcm.sublist(a, b));
  final fadeIn = math.min(rate * fadeInMs ~/ 1000, out.length ~/ 2);
  for (var i = 0; i < fadeIn; i++) {
    out[i] = (out[i] * i / fadeIn).round();
  }
  final fadeOut = math.min(rate * fadeOutMs ~/ 1000, out.length ~/ 2);
  for (var i = 0; i < fadeOut; i++) {
    final at = out.length - 1 - i;
    out[at] = (out[at] * i / fadeOut).round();
  }
  return out;
}

/// Float samples (−1…1) as 16-bit PCM: the inverse of [floatOf] and of
/// `parseWav`, so a sound read back from its file is the same numbers.
Int16List pcm16Of(Float32List samples) {
  final out = Int16List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    out[i] = (samples[i] * 32768).round().clamp(-32768, 32767);
  }
  return out;
}

/// [pcm] as a mono 16-bit WAV file, sample for sample.
Uint8List wavOfPcm16(Int16List pcm, {int rate = kMySoundRate}) {
  final data = ByteData(44 + pcm.length * 2);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + pcm.length * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, pcm.length * 2, Endian.little);
  for (var i = 0; i < pcm.length; i++) {
    data.setInt16(44 + i * 2, pcm[i], Endian.little);
  }
  return data.buffer.asUint8List();
}

/// 16-bit PCM as float samples.
Float32List floatOf(Int16List pcm) {
  final out = Float32List(pcm.length);
  for (var i = 0; i < pcm.length; i++) {
    out[i] = pcm[i] / 32768;
  }
  return out;
}

/// The length of [samples] at [rate], in milliseconds.
int soundMs(int samples, {int rate = kMySoundRate}) => (samples * 1000 / rate).round();
