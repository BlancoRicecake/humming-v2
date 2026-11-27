// ui-010 (05d, "내 소리"): writes a SoundFont 2 (.sf2) file from plain PCM, so
// a sound the user recorded is played by the same synth that plays every
// other instrument (MeltySynth live + in the export render) and can be handed
// to another program as a normal .sf2.
//
// One file is one percussion kit (bank 128): every sound sits on its own key
// and plays at its recorded pitch and length, whatever note length the caller
// sends (no loop; a release long enough to let the sample finish).
import 'dart:convert';
import 'dart:typed_data';

/// One sound of a kit: mono 16-bit PCM on a single key.
class Sf2Sound {
  const Sf2Sound({
    required this.name,
    required this.pcm,
    required this.key,
    this.sampleRate = 44100,
  });

  /// Shown by other programs (cut to 19 bytes of UTF-8).
  final String name;

  /// Mono samples.
  final Int16List pcm;

  /// The MIDI key (0…127) that plays this sound.
  final int key;

  final int sampleRate;
}

/// The release written for every sound, in timecents: a note-off sent while
/// the sample is still playing must not fade it. SoundFont 2.04 stops at
/// 8000 (≈ 101.6 s, which still loses 3.7 dB over five seconds); players
/// that follow it clamp a larger value to that, MeltySynth takes it as it is
/// (≈ 2.9 hours: no audible fade).
const int kSf2ReleaseTimecents = 16000;

/// "No delay / instantaneous attack / no hold" (§8.1.2): the first sample
/// sounds at full level instead of after the default 1 ms delay and 1 ms
/// attack, which soften a clap.
const int kSf2Instant = 0x8000; // -32768

/// A filter cutoff above half the sample rate, which MeltySynth takes as
/// "no filter" (the default 13500 cents is a low-pass at 19.9 kHz; players
/// that follow the spec clamp this to 13500).
const int kSf2OpenFilterCents = 14000;

// SoundFont 2.04 §7.10: at least 46 zero sample points after every sample.
const int _pad = 46;

// Generator ids (§8.1.2).
const int _genInstrument = 41;
const int _genKeyRange = 43;
const int _genInitialFilterFc = 8;
const int _genDelayVolEnv = 33;
const int _genAttackVolEnv = 34;
const int _genHoldVolEnv = 35;
const int _genReleaseVolEnv = 38;
const int _genSampleId = 53;
const int _genSampleModes = 54;
const int _genOverridingRootKey = 58;

/// The bytes of a .sf2 holding [sounds] as one kit named [name] (preset
/// [bank]:[program]; 128:0 is "the drum kit" for a GM player).
///
/// [releaseTimecents], [instantAttack] and [openFilter] are what makes a
/// sound come out as it went in; the tests turn them off to measure what the
/// SoundFont defaults would do instead (sf2_writer_test.dart).
///
/// Throws [ArgumentError] when there is no sound, a sound is empty, a key is
/// out of range or used twice.
Uint8List buildSf2Kit({
  required String name,
  required List<Sf2Sound> sounds,
  int bank = 128,
  int program = 0,
  int releaseTimecents = kSf2ReleaseTimecents,
  bool instantAttack = true,
  bool openFilter = true,
}) {
  if (sounds.isEmpty) throw ArgumentError('a kit needs at least one sound');
  final keys = <int>{};
  for (final s in sounds) {
    if (s.pcm.isEmpty) throw ArgumentError('"${s.name}" has no samples');
    if (s.key < 0 || s.key > 127) throw ArgumentError('key ${s.key} is out of range');
    if (!keys.add(s.key)) throw ArgumentError('key ${s.key} is used twice');
  }

  // ── sdta: every sample followed by the zero padding ──
  var points = 0;
  for (final s in sounds) {
    points += s.pcm.length + _pad;
  }
  final smpl = ByteData(points * 2);
  final starts = <int>[];
  var at = 0;
  for (final s in sounds) {
    starts.add(at);
    for (var i = 0; i < s.pcm.length; i++) {
      smpl.setInt16((at + i) * 2, s.pcm[i], Endian.little);
    }
    at += s.pcm.length + _pad; // ByteData starts zeroed
  }

  // ── pdta ──
  final phdr = _Bytes()
    ..name20(name)
    ..u16(program)
    ..u16(bank)
    ..u16(0) // first preset zone
    ..u32(0)
    ..u32(0)
    ..u32(0)
    ..name20('EOP')
    ..u16(0)
    ..u16(0)
    ..u16(1) // one past the last preset zone
    ..u32(0)
    ..u32(0)
    ..u32(0);
  final pbag = _Bytes()
    ..u16(0)
    ..u16(0)
    ..u16(1)
    ..u16(0);
  final pmod = _Bytes()..zeros(10);
  final pgen = _Bytes()
    ..u16(_genInstrument)
    ..u16(0)
    ..u16(0)
    ..u16(0);
  final inst = _Bytes()
    ..name20(name)
    ..u16(0)
    ..name20('EOI')
    ..u16(sounds.length);
  final gensPerZone = 5 + (instantAttack ? 3 : 0) + (openFilter ? 1 : 0);
  final ibag = _Bytes();
  final igen = _Bytes();
  final shdr = _Bytes();
  for (var i = 0; i < sounds.length; i++) {
    final s = sounds[i];
    ibag
      ..u16(i * gensPerZone)
      ..u16(0);
    igen
      // the key range comes first and the sample id last (§8.1.2)
      ..u16(_genKeyRange)
      ..u16(s.key | (s.key << 8))
      ..u16(_genOverridingRootKey)
      ..u16(s.key)
      ..u16(_genSampleModes)
      ..u16(0) // no loop: the sample plays once, to its end
      ..u16(_genReleaseVolEnv)
      ..u16(releaseTimecents);
    if (instantAttack) {
      igen
        ..u16(_genDelayVolEnv)
        ..u16(kSf2Instant)
        ..u16(_genAttackVolEnv)
        ..u16(kSf2Instant)
        ..u16(_genHoldVolEnv)
        ..u16(kSf2Instant);
    }
    if (openFilter) {
      igen
        ..u16(_genInitialFilterFc)
        ..u16(kSf2OpenFilterCents);
    }
    igen
      ..u16(_genSampleId)
      ..u16(i);
    final start = starts[i], end = start + s.pcm.length;
    shdr
      ..name20(s.name)
      ..u32(start)
      ..u32(end)
      ..u32(start) // loop points are unused, but must lie inside the sample
      ..u32(end)
      ..u32(s.sampleRate)
      ..u8(s.key) // original pitch = its own key, so it is never transposed
      ..u8(0)
      ..u16(0)
      ..u16(1); // mono
  }
  ibag
    ..u16(sounds.length * gensPerZone)
    ..u16(0);
  igen
    ..u16(0)
    ..u16(0);
  final imod = _Bytes()..zeros(10);
  shdr
    ..name20('EOS')
    ..zeros(26);

  final info = _list('INFO', [
    _chunk('ifil', (_Bytes()..u16(2)..u16(1)).done()),
    _chunk('isng', _text('EMU8000')),
    _chunk('INAM', _text(name)),
    _chunk('ISFT', _text('HumTrack')),
  ]);
  final sdta = _list('sdta', [_chunk('smpl', smpl.buffer.asUint8List())]);
  final pdta = _list('pdta', [
    _chunk('phdr', phdr.done()),
    _chunk('pbag', pbag.done()),
    _chunk('pmod', pmod.done()),
    _chunk('pgen', pgen.done()),
    _chunk('inst', inst.done()),
    _chunk('ibag', ibag.done()),
    _chunk('imod', imod.done()),
    _chunk('igen', igen.done()),
    _chunk('shdr', shdr.done()),
  ]);
  final body = BytesBuilder(copy: false)
    ..add(ascii.encode('sfbk'))
    ..add(info)
    ..add(sdta)
    ..add(pdta);
  return _chunk('RIFF', body.takeBytes());
}

Uint8List _chunk(String id, Uint8List data) {
  final odd = data.length.isOdd;
  final out = Uint8List(8 + data.length + (odd ? 1 : 0));
  out.setAll(0, ascii.encode(id));
  ByteData.sublistView(out).setUint32(4, data.length, Endian.little);
  out.setAll(8, data);
  return out;
}

Uint8List _list(String type, List<Uint8List> chunks) {
  final body = BytesBuilder(copy: false)..add(ascii.encode(type));
  for (final c in chunks) {
    body.add(c);
  }
  return _chunk('LIST', body.takeBytes());
}

/// Zero-terminated text of an even length, at most 256 bytes (§5).
Uint8List _text(String s) {
  final bytes = _cut(utf8.encode(s), 254);
  final out = Uint8List(bytes.length + (bytes.length.isOdd ? 1 : 2));
  out.setAll(0, bytes);
  return out;
}

/// [bytes] cut to [max] without splitting a UTF-8 character.
List<int> _cut(List<int> bytes, int max) {
  if (bytes.length <= max) return bytes;
  var end = max;
  while (end > 0 && (bytes[end] & 0xC0) == 0x80) {
    end--;
  }
  return bytes.sublist(0, end);
}

class _Bytes {
  final BytesBuilder _b = BytesBuilder();

  void u8(int v) => _b.addByte(v & 0xFF);

  void u16(int v) => _b.add([v & 0xFF, (v >> 8) & 0xFF]);

  void u32(int v) => _b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);

  void zeros(int n) => _b.add(Uint8List(n));

  /// A 20-byte name field: at most 19 bytes of text, zero filled.
  void name20(String s) {
    final field = Uint8List(20);
    field.setAll(0, _cut(utf8.encode(s), 19));
    _b.add(field);
  }

  Uint8List done() => _b.toBytes();
}
