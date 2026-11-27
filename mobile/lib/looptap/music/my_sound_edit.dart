// ui-010 D-2 ("내 소리", 소리 바꾸기): from the recording and the values of
// the "change the sound" controls to the samples a pad plays. Pure and
// deterministic: the same values always give the same sound, on this device
// (no server). The result is baked into the kit's SoundFont, so hitting a pad
// costs nothing extra.
//
// Order: cut → reverse → pitch and speed → tone → reverb → fade out → level.
import 'dart:math' as math;
import 'dart:typed_data';

import 'pad_sounds.dart';

/// The longest sound that comes out (a slowed-down take with reverb).
const int kMySoundEditMaxMs = 10000;

/// The cut lines never come closer than this.
const int kMySoundMinMs = 20;

class MySoundEdit {
  const MySoundEdit({
    this.start = 0,
    this.end = 1,
    this.pitch = 0,
    this.speed = 1,
    this.tone = 0,
    this.gainDb = 0,
    this.reverse = false,
    this.fadeOut = false,
    this.reverb = false,
  });

  /// The cut lines, as fractions (0…1) of the recording.
  final double start, end;

  /// Semitones, −12…12.
  final double pitch;

  /// ×0.5…×2 (1 = as recorded).
  final double speed;

  /// −1 (muffled) … 1 (clear).
  final double tone;

  /// −12…12 dB.
  final double gainDb;
  final bool reverse, fadeOut, reverb;

  /// Only the cut: nothing of "change the sound" is on.
  bool get plain =>
      pitch == 0 && speed == 1 && tone == 0 && gainDb == 0 && !reverse && !fadeOut && !reverb;

  MySoundEdit copyWith({
    double? start,
    double? end,
    double? pitch,
    double? speed,
    double? tone,
    double? gainDb,
    bool? reverse,
    bool? fadeOut,
    bool? reverb,
  }) => MySoundEdit(
    start: start ?? this.start,
    end: end ?? this.end,
    pitch: pitch ?? this.pitch,
    speed: speed ?? this.speed,
    tone: tone ?? this.tone,
    gainDb: gainDb ?? this.gainDb,
    reverse: reverse ?? this.reverse,
    fadeOut: fadeOut ?? this.fadeOut,
    reverb: reverb ?? this.reverb,
  );

  Map<String, dynamic> toJson() => {
    'start': start,
    'end': end,
    if (pitch != 0) 'pitch': pitch,
    if (speed != 1) 'speed': speed,
    if (tone != 0) 'tone': tone,
    if (gainDb != 0) 'gainDb': gainDb,
    if (reverse) 'reverse': true,
    if (fadeOut) 'fadeOut': true,
    if (reverb) 'reverb': true,
  };

  /// Null when [j] is not an edit; values out of range are brought in.
  static MySoundEdit? fromJson(Object? j) {
    if (j is! Map) return null;
    double n(String key, double fallback, double min, double max) {
      final v = j[key];
      return v is num && v.isFinite ? v.toDouble().clamp(min, max) : fallback;
    }

    final start = n('start', 0, 0, 1);
    return MySoundEdit(
      start: start,
      end: math.max(start, n('end', 1, 0, 1)),
      pitch: n('pitch', 0, -12, 12),
      speed: n('speed', 1, .5, 2),
      tone: n('tone', 0, -1, 1),
      gainDb: n('gainDb', 0, -12, 12),
      reverse: j['reverse'] == true,
      fadeOut: j['fadeOut'] == true,
      reverb: j['reverb'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MySoundEdit &&
      other.start == start &&
      other.end == end &&
      other.pitch == pitch &&
      other.speed == speed &&
      other.tone == tone &&
      other.gainDb == gainDb &&
      other.reverse == reverse &&
      other.fadeOut == fadeOut &&
      other.reverb == reverb;

  @override
  int get hashCode => Object.hash(start, end, pitch, speed, tone, gainDb, reverse, fadeOut, reverb);
}

/// The edit a fresh take starts with: the cut lines around its sound (the
/// quiet ends off), everything else untouched. Null when the take holds
/// nothing loud enough to be a sound.
MySoundEdit? firstEditOf(Int16List take, {int rate = kMySoundRate}) {
  final bounds = soundBounds(take, rate: rate);
  if (bounds == null || take.isEmpty) return null;
  return MySoundEdit(start: bounds.start / take.length, end: bounds.end / take.length);
}

/// The sample range of [edit]'s cut lines in a recording of [length]
/// samples, at least [kMySoundMinMs] long.
({int start, int end}) cutRange(MySoundEdit edit, int length, {int rate = kMySoundRate}) {
  final min = math.min(length, rate * kMySoundMinMs ~/ 1000);
  var a = (edit.start * length).round().clamp(0, length);
  var b = (edit.end * length).round().clamp(0, length);
  if (b - a < min) {
    b = math.min(length, a + min);
    a = math.max(0, b - min);
  }
  return (start: a, end: b);
}

/// The sound a pad plays: [source] (the recording, mono at [rate]) through
/// [edit].
Int16List renderMySound(Int16List source, MySoundEdit edit, {int rate = kMySoundRate}) {
  if (source.isEmpty) return Int16List(0);
  final range = cutRange(edit, source.length, rate: rate);
  final cut = cutSound(source, range.start, range.end, rate: rate);
  if (edit.plain) return _capped(cut, rate);

  var x = floatOf(cut);
  if (edit.reverse) x = Float32List.fromList(x.reversed.toList());
  final ratio = math.pow(2, edit.pitch / 12).toDouble();
  final stretch = ratio / edit.speed;
  if ((stretch - 1).abs() > 1e-6) x = stretchTime(x, stretch, rate: rate);
  if ((ratio - 1).abs() > 1e-6) x = _resample(x, ratio, rate);
  if (edit.tone != 0) x = _tone(x, edit.tone, rate);
  if (edit.reverb) x = _reverb(x, rate);
  if (edit.fadeOut) _fadeOut(x, rate);
  if (edit.gainDb != 0) {
    final gain = math.pow(10, edit.gainDb / 20).toDouble();
    for (var i = 0; i < x.length; i++) {
      x[i] *= gain;
    }
  }
  _softLimit(x);
  return _capped(pcm16Of(x), rate);
}

Int16List _capped(Int16List pcm, int rate) {
  final max = rate * kMySoundEditMaxMs ~/ 1000;
  if (pcm.length <= max) return pcm;
  return cutSound(pcm, 0, max, rate: rate, fadeInMs: 0);
}

/// [x] made [factor] times as long at the same pitch (overlap-add with a
/// search for the best-fitting overlap: WSOLA).
Float32List stretchTime(Float32List x, double factor, {int rate = kMySoundRate}) {
  final n = x.length;
  final outLength = (n * factor).round();
  if (n < 64 || outLength < 64) return _resample(x, 1 / factor, rate); // too short to overlap
  // ~23 ms frames (shorter for a very short sound), half overlapped
  var frame = 1024;
  while (frame > 64 && frame * 2 > n) {
    frame ~/= 2;
  }
  final hop = frame ~/ 2;
  final reach = frame ~/ 4; // how far the search may move a frame
  final window = Float32List(frame);
  for (var i = 0; i < frame; i++) {
    window[i] = .5 - .5 * math.cos(2 * math.pi * i / frame);
  }
  final out = Float32List(outLength + frame);
  final weight = Float32List(outLength + frame);
  double at(int i) => i < 0 || i >= n ? 0 : x[i];

  var previous = 0; // where the last frame was read from
  for (var k = 0; k * hop < outLength; k++) {
    var from = (k * hop / factor).round();
    if (k > 0) {
      // the samples that would follow the last frame naturally: the next
      // frame should look like them where the two overlap
      final natural = previous + hop;
      var best = 0, bestScore = double.negativeInfinity;
      for (var d = -reach; d <= reach; d += 4) {
        var score = 0.0;
        for (var i = 0; i < hop; i += 2) {
          score += at(from + d + i) * at(natural + i);
        }
        if (score > bestScore) {
          bestScore = score;
          best = d;
        }
      }
      from += best;
    }
    final base = k * hop;
    for (var i = 0; i < frame; i++) {
      out[base + i] += at(from + i) * window[i];
      weight[base + i] += window[i];
    }
    previous = from;
  }
  final result = Float32List(outLength);
  for (var i = 0; i < outLength; i++) {
    result[i] = weight[i] > 1e-3 ? out[i] / weight[i] : 0;
  }
  return result;
}

/// [x] read [ratio] times as fast (higher and shorter for [ratio] > 1).
Float32List _resample(Float32List x, double ratio, int rate) {
  // reading faster folds what is above the new top back down: take it out
  final src = ratio > 1 ? _lowPass(x, .45 * rate / ratio, rate) : x;
  final length = math.max(1, (src.length / ratio).round());
  final out = Float32List(length);
  for (var i = 0; i < length; i++) {
    final pos = i * ratio;
    final a = pos.floor();
    if (a >= src.length - 1) {
      out[i] = a < src.length ? src[a] : 0;
    } else {
      final f = pos - a;
      out[i] = src[a] + (src[a + 1] - src[a]) * f;
    }
  }
  return out;
}

// RBJ second-order filters, direct form I.
Float32List _biquad(Float32List x, double b0, double b1, double b2, double a0, double a1, double a2) {
  final out = Float32List(x.length);
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  for (var i = 0; i < x.length; i++) {
    final v = x[i];
    final y = (b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1;
    x1 = v;
    y2 = y1;
    y1 = y;
    out[i] = y;
  }
  return out;
}

Float32List _lowPass(Float32List x, double hz, int rate) {
  final w = 2 * math.pi * hz.clamp(20.0, rate * .49) / rate;
  final c = math.cos(w), alpha = math.sin(w) / math.sqrt2;
  return _biquad(x, (1 - c) / 2, 1 - c, (1 - c) / 2, 1 + alpha, -2 * c, 1 - alpha);
}

Float32List _highPass(Float32List x, double hz, int rate) {
  final w = 2 * math.pi * hz.clamp(20.0, rate * .49) / rate;
  final c = math.cos(w), alpha = math.sin(w) / math.sqrt2;
  return _biquad(x, (1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + alpha, -2 * c, 1 - alpha);
}

/// −1: the highs go (the cutoff slides from 16 kHz down to 700 Hz). +1: what
/// is above 2.5 kHz comes up (to about +8 dB) and the rumble goes.
Float32List _tone(Float32List x, double tone, int rate) {
  if (tone < 0) {
    final hz = 16000 * math.pow(700 / 16000, -tone);
    return _lowPass(x, hz.toDouble(), rate);
  }
  final highs = _highPass(x, 2500, rate);
  final body = _highPass(x, 40 + 140 * tone, rate);
  final out = Float32List(x.length);
  for (var i = 0; i < x.length; i++) {
    out[i] = body[i] + highs[i] * 1.5 * tone;
  }
  return out;
}

/// A small room: four comb filters into two all-pass filters (Schroeder),
/// 28 % of it mixed in; 0.9 s of tail is added.
Float32List _reverb(Float32List x, int rate) {
  final length = x.length + (rate * .9).round();
  final wet = Float32List(length);
  double scale(int samples) => samples * rate / 44100;
  for (final (delaySamples, feedback) in const [(1116, .80), (1188, .79), (1277, .78), (1356, .77)]) {
    final delay = math.max(1, scale(delaySamples).round());
    final buffer = Float32List(delay);
    var at = 0;
    var damp = 0.0;
    for (var i = 0; i < length; i++) {
      final input = i < x.length ? x[i] : 0.0;
      final y = buffer[at];
      damp = y * .7 + damp * .3; // the highs die first
      buffer[at] = input + damp * feedback;
      at = (at + 1) % delay;
      wet[i] += y * .25;
    }
  }
  var signal = wet;
  for (final delaySamples in const [556, 441]) {
    final delay = math.max(1, scale(delaySamples).round());
    final buffer = Float32List(delay);
    final out = Float32List(length);
    var at = 0;
    for (var i = 0; i < length; i++) {
      final delayed = buffer[at];
      final input = signal[i];
      out[i] = delayed - .5 * input;
      buffer[at] = input + .5 * out[i];
      at = (at + 1) % delay;
    }
    signal = out;
  }
  final out = Float32List(length);
  // the tail is cut off at the end of the buffer: bring it down over the
  // last 100 ms so it does not stop with a click
  final fade = math.min(length, rate ~/ 10);
  for (var i = 0; i < length; i++) {
    var w = signal[i] * .28;
    if (i >= length - fade) w *= (length - 1 - i) / fade;
    out[i] = (i < x.length ? x[i] : 0) + w;
  }
  return out;
}

/// The last 40 % (30 ms at least) dies away.
void _fadeOut(Float32List x, int rate) {
  final fade = math.min(x.length, math.max((x.length * .4).round(), rate * 30 ~/ 1000));
  for (var i = 0; i < fade; i++) {
    final g = i / fade;
    x[x.length - 1 - i] *= g * g;
  }
}

/// A sound that would clip is pressed in instead: what rises above 0.8 is
/// bent smoothly towards 1 and never passes it, so it does not tear. A sound
/// that fits is left alone.
void _softLimit(Float32List x) {
  var peak = 0.0;
  for (final v in x) {
    final a = v.abs();
    if (a > peak) peak = a;
  }
  if (peak <= 1) return;
  const knee = .8, room = 1 - knee;
  for (var i = 0; i < x.length; i++) {
    final v = x[i], a = v.abs();
    if (a <= knee) continue;
    final e = math.exp(math.min(40.0, 2 * (a - knee) / room));
    final pressed = knee + room * (e - 1) / (e + 1);
    x[i] = v < 0 ? -pressed : pressed;
  }
}
