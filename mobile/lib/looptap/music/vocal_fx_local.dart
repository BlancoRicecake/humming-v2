// Mono offline effects for recorded clips. No network or new dependencies.
//
// audio-001 (docs/specs/audio/audio-001-vocal-sound-quality.md): every effect
// works on the take brought to one working level first, so a quiet recording
// gets the same treatment as a loud one, and (but for the compressor's
// optional target) hands the take back as loud as it came.
import 'dart:math' as math;
import 'dart:typed_data';

import 'vocal_fx_catalog.dart';
import 'wav_codec.dart';

bool isLocalVocalEffect(String type) =>
    localVocalEffects.any((effect) => effect.type == type);

double _param(
  Map<String, dynamic> p,
  String key,
  double fallback,
  double min,
  double max,
) {
  final value = p[key];
  final low = math.min(min, max);
  return value is num && value.isFinite
      ? value.toDouble().clamp(low, max)
      : fallback.clamp(low, max);
}

/// −18 dBFS: the loudness the level-dependent effects (gate, de-esser,
/// saturation, bit depth, compressor) are tuned for.
const _workLevel = .126;

/// Effects that change how much energy is left (a band cut, summed copies,
/// clipping): their result is brought back to the loudness that went in.
const _keepsLoudness = {
  'saturation',
  'telephone',
  'lofi',
  'chorus',
  'doubler',
  'flanger',
  'robot',
};

/// Loudness of the sounding part: the RMS over the 20 ms frames within 30 dB
/// of the loudest one (pauses do not count). 0 for silence.
double _loudness(Float32List y, int sr) {
  final frame = math.max(1, (sr * .02).round());
  final powers = <double>[];
  var top = 0.0;
  for (var a = 0; a < y.length; a += frame) {
    final b = math.min(y.length, a + frame);
    var sum = 0.0;
    for (var i = a; i < b; i++) {
      sum += y[i] * y[i];
    }
    final power = sum / (b - a);
    powers.add(power);
    if (power > top) top = power;
  }
  if (top <= 1e-12) return 0;
  final floor = top * 1e-3;
  var sum = 0.0;
  var count = 0;
  for (final power in powers) {
    if (power >= floor) {
      sum += power;
      count++;
    }
  }
  return math.sqrt(sum / count);
}

/// Scales [y] to the loudness [to], by at most [limitDb] either way.
void _setLoudness(Float32List y, int sr, double to, {double limitDb = 9}) {
  final now = _loudness(y, sr);
  if (now <= 0 || to <= 0) return;
  final limit = math.pow(10, limitDb / 20).toDouble();
  final gain = (to / now).clamp(1 / limit, limit);
  for (var i = 0; i < y.length; i++) {
    y[i] *= gain;
  }
}

/// Isolate-compatible message: audio, type and params are all transferable.
Uint8List renderLocalVocalFx(Map<String, dynamic> message) {
  final bytes = message['audio'] as Uint8List;
  final type = message['type'] as String;
  final params = (message['params'] as Map).cast<String, dynamic>();
  if (!isLocalVocalEffect(type)) throw ArgumentError('Unknown local vocal FX');
  final audio = parseWav(bytes);
  if (audio == null || audio.samples.isEmpty) {
    throw const FormatException('Invalid vocal WAV');
  }
  final mix = _param(params, 'mix', 1, 0, 1);
  if (mix == 0) return bytes;
  final source = audio.samples;
  final sr = audio.sampleRate;
  // to the working level (a take recorded at −30 dB must not slip under
  // every threshold), and back afterwards
  final loud = _loudness(source, sr);
  final work = loud <= 0 ? 1.0 : (_workLevel / loud).clamp(.25, 40.0);
  final x = Float32List(source.length);
  for (var i = 0; i < x.length; i++) {
    x[i] = source[i] * work;
  }
  final wet = switch (type) {
    'gate' => _gate(x, sr, params),
    'deess' => _deess(x, sr, params),
    'tone' => _tone(x, sr, params),
    'compressor' => _compress(x, sr, params),
    'saturation' => _saturate(x, sr, params),
    'telephone' => _telephone(x, sr, params),
    'lofi' => _lofi(x, sr, params),
    'chorus' || 'doubler' || 'flanger' => _modDelay(x, sr, params, type),
    'tremolo' => _tremolo(x, sr, params),
    'robot' => _robot(x, sr, params),
    _ => throw ArgumentError('Unknown local vocal FX'),
  };
  var back = 1 / work;
  if (_keepsLoudness.contains(type)) {
    _setLoudness(wet, sr, _loudness(x, sr));
  } else if (type == 'compressor') {
    final target = params['target'];
    if (target is num && target.isFinite && loud > 0) {
      // "bring the voice to this loudness": at most 24 dB above the take
      final level = math.pow(10, target.toDouble().clamp(-36.0, -9.0) / 20);
      _setLoudness(wet, sr, math.min(level.toDouble(), loud * 16), limitDb: 60);
      back = 1;
    } else {
      _setLoudness(wet, sr, _loudness(x, sr), limitDb: 12);
    }
  }
  final out = Float32List(source.length);
  var peak = 0.0;
  for (var i = 0; i < out.length; i++) {
    final v = source[i] * (1 - mix) + wet[i] * back * mix;
    if (!v.isFinite) throw const FormatException('Non-finite effect output');
    out[i] = v;
    peak = math.max(peak, v.abs());
  }
  // Only attenuate hot signals. Never auto-boost silence or low-level noise.
  if (peak > .98) {
    final gain = .98 / peak;
    for (var i = 0; i < out.length; i++) {
      out[i] *= gain;
    }
  }
  return encodeWavMono16(out, sr);
}

double _smoothCoefficient(double ms, int sr) => math.exp(-1 / (ms * .001 * sr));

// ── filters (RBJ biquads, transposed direct form II) ──

/// [c] = b0, b1, b2, a1, a2 (a0 already divided out).
Float32List _run(Float32List y, List<double> c) {
  var z1 = 0.0, z2 = 0.0;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    final v = c[0] * y[i] + z1;
    z1 = c[1] * y[i] - c[3] * v + z2;
    z2 = c[2] * y[i] - c[4] * v;
    out[i] = v;
  }
  return out;
}

List<double> _pass(int sr, double freq, double q, {required bool highpass}) {
  final w = 2 * math.pi * freq.clamp(10, sr * .45) / sr;
  final c = math.cos(w), alpha = math.sin(w) / (2 * q);
  final a0 = 1 + alpha;
  final b0 = (highpass ? (1 + c) : (1 - c)) / 2 / a0;
  final b1 = (highpass ? -(1 + c) : (1 - c)) / a0;
  return [b0, b1, b0, -2 * c / a0, (1 - alpha) / a0];
}

List<double> _peak(int sr, double freq, double q, double db) {
  final w = 2 * math.pi * freq.clamp(10, sr * .45) / sr;
  final a = math.pow(10, db / 40).toDouble();
  final c = math.cos(w), alpha = math.sin(w) / (2 * q);
  final a0 = 1 + alpha / a;
  return [
    (1 + alpha * a) / a0,
    -2 * c / a0,
    (1 - alpha * a) / a0,
    -2 * c / a0,
    (1 - alpha / a) / a0,
  ];
}

List<double> _shelf(int sr, double freq, double db, {required bool high}) {
  final w = 2 * math.pi * freq.clamp(10, sr * .45) / sr;
  final a = math.pow(10, db / 40).toDouble();
  final c = math.cos(w), s = math.sin(w);
  final beta = 2 * math.sqrt(a) * (s / 2 * math.sqrt2);
  final sign = high ? 1.0 : -1.0;
  final a0 = (a + 1) - sign * (a - 1) * c + beta;
  return [
    a * ((a + 1) + sign * (a - 1) * c + beta) / a0,
    -sign * 2 * a * ((a - 1) + sign * (a + 1) * c) / a0,
    a * ((a + 1) + sign * (a - 1) * c - beta) / a0,
    sign * 2 * ((a - 1) - sign * (a + 1) * c) / a0,
    ((a + 1) - sign * (a - 1) * c - beta) / a0,
  ];
}

/// Second-order Butterworth low / high pass (12 dB per octave).
Float32List _filter(
  Float32List y,
  int sr,
  double freq, {
  required bool highpass,
}) => _run(y, _pass(sr, freq, math.sqrt1_2, highpass: highpass));

/// Fourth-order Butterworth (24 dB per octave): a band edge one can hear.
Float32List _steep(
  Float32List y,
  int sr,
  double freq, {
  required bool highpass,
}) => _run(
  _run(y, _pass(sr, freq, .5412, highpass: highpass)),
  _pass(sr, freq, 1.3066, highpass: highpass),
);

// ── the effects ──

Float32List _gate(Float32List y, int sr, Map<String, dynamic> p) {
  final threshold = math.pow(10, _param(p, 'threshold', -42, -70, -12) / 20);
  final attack = _smoothCoefficient(3, sr),
      release = _smoothCoefficient(60, sr);
  final detectRelease = _smoothCoefficient(25, sr);
  var envelope = 0.0, gain = 0.0;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    envelope = math.max(y[i].abs(), envelope * detectRelease);
    final target = (envelope / threshold).clamp(0.0, 1.0);
    final softened = target * target;
    final coef = softened > gain ? attack : release;
    gain = coef * gain + (1 - coef) * softened;
    out[i] = y[i] * gain;
  }
  return out;
}

/// Dynamic high-band attenuation, rather than permanently dulling all vocals.
Float32List _deess(Float32List y, int sr, Map<String, dynamic> p) {
  final low = _filter(y, sr, math.min(4500, sr * .35), highpass: false);
  final threshold = math.pow(10, _param(p, 'threshold', -28, -60, -6) / 20);
  final reduction = _param(p, 'reduction', .7, 0, .95);
  final atk = _smoothCoefficient(2, sr), rel = _smoothCoefficient(55, sr);
  var env = 0.0;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    final high = y[i] - low[i];
    final coef = high.abs() > env ? atk : rel;
    env = coef * env + (1 - coef) * high.abs();
    final amount = env <= threshold ? 0.0 : (1 - threshold / env) * reduction;
    out[i] = y[i] - high * amount;
  }
  return out;
}

/// Voice EQ: rumble cut, body (200 Hz shelf), presence (3.2 kHz) and air
/// (8.5 kHz shelf), each in dB.
Float32List _tone(Float32List y, int sr, Map<String, dynamic> p) {
  final cut = _param(p, 'cut', 80, 0, 400);
  final low = _param(p, 'low', 0, -12, 12);
  final presence = _param(p, 'presence', 2, -12, 12);
  final air = _param(p, 'air', 1.5, -12, 12);
  var x = y;
  if (cut >= 20) x = _filter(x, sr, cut, highpass: true);
  if (low != 0) x = _run(x, _shelf(sr, 200, low, high: false));
  if (presence != 0) x = _run(x, _peak(sr, 3200, .8, presence));
  if (air != 0) x = _run(x, _shelf(sr, 8500, air, high: true));
  return x;
}

/// Evens the loud and the quiet parts (soft knee, 6 ms / 140 ms).
Float32List _compress(Float32List y, int sr, Map<String, dynamic> p) {
  final threshold = _param(p, 'threshold', -24, -50, -6);
  final slope = 1 - 1 / _param(p, 'ratio', 3, 1, 12);
  const knee = 6.0;
  final atk = _smoothCoefficient(6, sr), rel = _smoothCoefficient(140, sr);
  var env = 0.0;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    final power = y[i] * y[i];
    final coef = power > env ? atk : rel;
    env = coef * env + (1 - coef) * power;
    final over =
        (env <= 1e-12 ? -120.0 : 10 * math.log(env) / math.ln10) - threshold;
    final double reduce;
    if (over <= -knee / 2) {
      reduce = 0;
    } else if (over >= knee / 2) {
      reduce = over * slope;
    } else {
      final t = over + knee / 2;
      reduce = slope * t * t / (2 * knee);
    }
    out[i] = reduce == 0 ? y[i] : y[i] * math.pow(10, -reduce / 20);
  }
  return out;
}

/// Soft clipping with a warm tilt: the lows are pushed into the clipper and
/// the top is rounded off after it ("warmth" 0 = the clipper alone).
Float32List _saturate(Float32List y, int sr, Map<String, dynamic> p) {
  final drive = _param(p, 'drive', 2, 1, 12);
  final warmth = _param(p, 'warmth', 1, 0, 2);
  final x =
      warmth > 0 ? _run(y, _shelf(sr, 180, 2 * warmth, high: false)) : y;
  final out = Float32List(y.length);
  // Smooth odd-symmetric soft clipping, finite even for extreme inputs.
  for (var i = 0; i < y.length; i++) {
    final v = (x[i] * drive).clamp(-12.0, 12.0);
    final e = math.exp(2 * v);
    out[i] = (e - 1) / (e + 1);
  }
  return warmth > 0
      ? _run(out, _shelf(sr, 6500, -2.5 * warmth, high: true))
      : out;
}

/// A steep band with the nasal bump of a small speaker ("res" 0 = the band
/// alone, as a plain band limit for other sounds).
Float32List _telephone(Float32List y, int sr, Map<String, dynamic> p) {
  final low = _param(p, 'low', 350, 60, sr * .35);
  final high = _param(p, 'high', 3200, low + 20, sr * .45);
  final res = _param(p, 'res', 1, 0, 2);
  final band = _steep(
    _steep(y, sr, low, highpass: true),
    sr,
    high,
    highpass: false,
  );
  if (res <= 0) return band;
  final centre = (math.sqrt(low * high) * 1.5).clamp(low, high).toDouble();
  return _run(band, _peak(sr, centre, 1.1, 4 * res));
}

/// Fewer bits and a lower sample rate (band-limited first, so the vowels do
/// not fold back as whistles); "wow" adds a tape's slow and fast pitch
/// drift, "hiss" its noise.
Float32List _lofi(Float32List y, int sr, Map<String, dynamic> p) {
  final bits = _param(p, 'bits', 8, 3, 16).round();
  final rate = _param(p, 'rate', 8000, 1000, sr.toDouble());
  final wow = _param(p, 'wow', 0, 0, 2);
  final hiss = _param(p, 'hiss', 0, 0, 2);
  final levels = math.pow(2, bits - 1).toDouble();
  var x = wow > 0 ? _wobble(y, sr, wow) : y;
  if (rate < sr * .9) x = _steep(x, sr, rate * .45, highpass: false);
  var phase = 1.0, held = 0.0;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    if (phase >= 1) {
      held = (x[i] * levels).round() / levels;
      phase -= 1;
    }
    out[i] = held;
    phase += rate / sr;
  }
  if (hiss > 0) {
    // the same noise every time (a fixed seed), about 45 dB under the voice at 1
    final noise = Float32List(y.length);
    var seed = 0x2545F491;
    for (var i = 0; i < noise.length; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      noise[i] = (seed / 0x7fffffff - .5) * 2 * .0018 * hiss;
    }
    final shaped = _filter(noise, sr, 1800, highpass: true);
    for (var i = 0; i < out.length; i++) {
      out[i] += shaped[i];
    }
  }
  return out;
}

/// Tape speed drift: wow (0.55 Hz, ±0.28 %) and flutter (6.3 Hz, ±0.09 %)
/// at [amount] 1. Reads around the playhead, so nothing is delayed.
Float32List _wobble(Float32List y, int sr, double amount) {
  const wowHz = .55, flutterHz = 6.3;
  final wow = .0028 / (2 * math.pi * wowHz) * amount * sr;
  final flutter = .0009 / (2 * math.pi * flutterHz) * amount * sr;
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    final t = i / sr;
    out[i] = _sample(
      y,
      i -
          wow * math.sin(2 * math.pi * wowHz * t) -
          flutter * math.sin(2 * math.pi * flutterHz * t + 1.3),
    );
  }
  return out;
}

double _sample(Float32List y, double index) {
  if (index < 0 || index >= y.length) return 0;
  final a = index.floor(), b = math.min(a + 1, y.length - 1);
  final f = index - a;
  return y[a] * (1 - f) + y[b] * f;
}

/// Chorus / doubler: two more "singers", each a little late and drifting in
/// pitch on its own irregular path; their lows are cut so the sum does not go
/// hollow. Flanger: one short swept delay fed back into itself.
Float32List _modDelay(
  Float32List y,
  int sr,
  Map<String, dynamic> p,
  String type,
) {
  final flange = type == 'flanger', doubleVoice = type == 'doubler';
  final depth = _param(p, 'depth', flange ? 1.6 : 3, .1, flange ? 2.0 : 8.0);
  final rate = _param(p, 'rate', doubleVoice ? .23 : .8, .05, 5);
  final wet = _param(p, 'wet', .4, 0, 1);
  final out = Float32List(y.length);
  if (flange) {
    const feedback = .45;
    final line = Float32List(y.length);
    for (var i = 0; i < y.length; i++) {
      final delay =
          (2.5 + depth * math.sin(2 * math.pi * rate * i / sr)) * sr / 1000;
      // the delay never drops under half a millisecond: always in the past
      final swept = _sample(line, i - math.max(delay, sr * .0005));
      line[i] = y[i] + swept * feedback;
      out[i] = y[i] * (1 - wet) + swept * wet;
    }
    return out;
  }
  final voices =
      doubleVoice
          ? const [(23.0, 0.0), (37.0, 1.7)]
          : const [(17.0, 0.0), (26.0, 2.1)];
  final copies = Float32List(y.length);
  for (final (base, offset) in voices) {
    for (var i = 0; i < y.length; i++) {
      final t = 2 * math.pi * rate * i / sr;
      final drift =
          .75 * math.sin(t + offset) + .25 * math.sin(t * 2.31 + offset * 1.3 + .7);
      copies[i] += _sample(y, i - (base + depth * drift) * sr / 1000) * .5;
    }
  }
  final thin = _filter(copies, sr, doubleVoice ? 180 : 150, highpass: true);
  for (var i = 0; i < y.length; i++) {
    out[i] = y[i] * (1 - wet * .5) + thin[i] * wet;
  }
  return out;
}

Float32List _tremolo(Float32List y, int sr, Map<String, dynamic> p) {
  final rate = _param(p, 'rate', 4, .1, 20);
  final depth = _param(p, 'depth', .65, 0, 1);
  final out = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    final wave = math.cos(2 * math.pi * rate * i / sr);
    out[i] = y[i] * ((1 - depth) + depth * .5 * (1 + wave));
  }
  return out;
}

/// A voice on one fixed note: every short frame keeps how loud each
/// frequency is (the vowel, the consonant) and loses its own pitch, and the
/// frames are laid down "rate" times a second, which is the note one hears.
/// (Until audio-001 this was a ring modulator, which only made the voice
/// buzz.)
Float32List _robot(Float32List y, int sr, Map<String, dynamic> p) {
  final pitch = _param(p, 'rate', 110, 40, 400);
  final wet = _param(p, 'wet', 1, 0, 1);
  final hop = math.max(8, (sr / pitch).round());
  var n = 512;
  while (n < hop * 2.5) {
    n *= 2;
  }
  final half = n ~/ 2;
  final window = Float64List(n);
  for (var i = 0; i < n; i++) {
    window[i] = .5 - .5 * math.cos(2 * math.pi * i / n);
  }
  final sum = Float64List(y.length);
  final re = Float64List(n), im = Float64List(n);
  for (var centre = 0; centre < y.length + half; centre += hop) {
    var sounding = false;
    for (var k = 0; k < n; k++) {
      final at = centre - half + k;
      final v = at >= 0 && at < y.length ? y[at] * window[k] : 0.0;
      re[k] = v;
      im[k] = 0;
      if (v != 0) sounding = true;
    }
    if (!sounding) continue;
    _fft(re, im);
    for (var k = 0; k < n; k++) {
      re[k] = math.sqrt(re[k] * re[k] + im[k] * im[k]);
      im[k] = 0;
    }
    _fft(re, im, inverse: true);
    // the frame is now a pulse around index 0: turn it to the middle
    for (var k = 0; k < n; k++) {
      final at = centre - half + k;
      if (at < 0 || at >= y.length) continue;
      sum[at] += re[(k + half) % n] * window[k];
    }
  }
  final voice = Float32List(y.length);
  for (var i = 0; i < y.length; i++) {
    voice[i] = sum[i];
  }
  _setLoudness(voice, sr, _loudness(y, sr), limitDb: 60);
  if (wet >= 1) return voice;
  for (var i = 0; i < y.length; i++) {
    voice[i] = y[i] * (1 - wet) + voice[i] * wet;
  }
  return voice;
}

/// In-place radix-2 FFT ([re].length is a power of two).
void _fft(Float64List re, Float64List im, {bool inverse = false}) {
  final n = re.length;
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; (j & bit) != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final r = re[i], m = im[i];
      re[i] = re[j];
      im[i] = im[j];
      re[j] = r;
      im[j] = m;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final angle = 2 * math.pi / len * (inverse ? 1 : -1);
    final wr = math.cos(angle), wi = math.sin(angle);
    for (var i = 0; i < n; i += len) {
      var cr = 1.0, ci = 0.0;
      for (var k = 0; k < len ~/ 2; k++) {
        final a = i + k, b = a + len ~/ 2;
        final xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
        re[b] = re[a] - xr;
        im[b] = im[a] - xi;
        re[a] += xr;
        im[a] += xi;
        final next = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = next;
      }
    }
  }
  if (inverse) {
    for (var i = 0; i < n; i++) {
      re[i] /= n;
      im[i] /= n;
    }
  }
}
