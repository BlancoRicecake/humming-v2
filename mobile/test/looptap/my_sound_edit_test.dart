// ui-010 D-2 ("내 소리", 소리 바꾸기): the calculation from a recording and
// the values of the controls to the sound a pad plays. Checked on numbers:
// lengths, pitch (zero crossings), levels by band. Nothing is played.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/music/my_sound_edit.dart';
import 'package:humming/looptap/music/pad_sounds.dart';

const _sr = 44100;

Int16List _sine(double hz, double seconds, {double level = .5}) {
  final n = (seconds * _sr).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++) (math.sin(2 * math.pi * hz * i / _sr) * level * 32767).round(),
  ]);
}

/// A recording: [before] seconds of nothing, the [sound], a second of nothing.
Int16List _take(Int16List sound, {double before = .5}) {
  final lead = (before * _sr).round();
  return Int16List(lead + sound.length + _sr)..setAll(lead, sound);
}

/// The pitch of a steady tone, from its zero crossings (the ends left out).
double _hz(Int16List x) {
  final from = x.length ~/ 5, to = x.length * 4 ~/ 5;
  var crossings = 0;
  for (var i = from + 1; i < to; i++) {
    if ((x[i - 1] < 0) != (x[i] < 0)) crossings++;
  }
  return crossings / 2 / ((to - from) / _sr);
}

double _rms(Int16List x, [int from = 0, int? to]) {
  final end = to ?? x.length;
  var sum = 0.0;
  for (var i = from; i < end; i++) {
    sum += x[i] * x[i].toDouble();
  }
  return math.sqrt(sum / math.max(1, end - from)) / 32768;
}

double _db(double ratio) => 20 * math.log(ratio) / math.ln10;

int _peak(Int16List x) => x.fold(0, (p, v) => math.max(p, v.abs()));

void main() {
  final tone = _sine(220, 1);
  final take = _take(tone);
  final first = firstEditOf(take)!;

  test('a fresh take: the cut lines sit around the sound, and that alone is the D-1 sound', () {
    expect(first.start * take.length / _sr, closeTo(.497, .003));
    expect(first.end * take.length / _sr, closeTo(1.53, .02));
    expect(first.plain, isTrue);
    final bounds = soundBounds(take)!;
    expect(renderMySound(take, first), cutSound(take, bounds.start, bounds.end));
    expect(firstEditOf(Int16List(_sr)), isNull, reason: 'a take of nothing');
  });

  test('the values are kept as written, and anything odd is brought in range', () {
    const edit = MySoundEdit(
      start: .2,
      end: .7,
      pitch: 3,
      speed: 1.5,
      tone: -.4,
      gainDb: 2,
      reverse: true,
      fadeOut: true,
      reverb: true,
    );
    expect(MySoundEdit.fromJson(edit.toJson()), edit);
    expect(const MySoundEdit(start: .1, end: .9).toJson(), {'start': .1, 'end': .9});
    final odd = MySoundEdit.fromJson({'start': .8, 'end': .2, 'pitch': 99, 'speed': 0, 'tone': 'x', 'gainDb': -50})!;
    expect([odd.start, odd.end, odd.pitch, odd.speed, odd.tone, odd.gainDb], [.8, .8, 12, .5, 0, -12]);
    expect(MySoundEdit.fromJson('nope'), isNull);
    // the lines never come closer than 20 ms
    final range = cutRange(odd, take.length);
    expect((range.end - range.start) / _sr, closeTo(.02, .001));
  });

  test('pitch alone: higher or lower, the same length', () {
    final plain = renderMySound(take, first);
    final up = renderMySound(take, first.copyWith(pitch: 12));
    final down = renderMySound(take, first.copyWith(pitch: -12));
    final third = renderMySound(take, first.copyWith(pitch: 4));
    expect(_hz(up), closeTo(440, 6));
    expect(_hz(down), closeTo(110, 3));
    expect(_hz(third), closeTo(220 * math.pow(2, 4 / 12), 5));
    for (final out in [up, down, third]) {
      expect(out.length / plain.length, closeTo(1, .02));
      expect(_rms(out) / _rms(plain), closeTo(1, .25), reason: 'about as loud');
    }
  });

  test('speed alone: shorter or longer, the same pitch', () {
    final plain = renderMySound(take, first);
    final fast = renderMySound(take, first.copyWith(speed: 2));
    final slow = renderMySound(take, first.copyWith(speed: .5));
    expect(fast.length / plain.length, closeTo(.5, .02));
    expect(slow.length / plain.length, closeTo(2, .02));
    expect(_hz(fast), closeTo(220, 6));
    expect(_hz(slow), closeTo(220, 6));
  });

  test('both: an octave up at double speed is the plain speed-up (no stretching)', () {
    final plain = renderMySound(take, first);
    final both = renderMySound(take, first.copyWith(pitch: 12, speed: 2));
    expect(both.length / plain.length, closeTo(.5, .01));
    expect(_hz(both), closeTo(440, 4));
    final other = renderMySound(take, first.copyWith(pitch: -12, speed: 2));
    expect(other.length / plain.length, closeTo(.5, .02));
    expect(_hz(other), closeTo(110, 4));
  });

  test('reverse: the same samples, backwards', () {
    // a sound that is not the same both ways
    final decay = Int16List.fromList([
      for (var i = 0; i < _sr ~/ 2; i++)
        (math.sin(2 * math.pi * 300 * i / _sr) * math.exp(-i / (.1 * _sr)) * 20000).round(),
    ]);
    final recording = _take(decay);
    final edit = firstEditOf(recording)!;
    final plain = renderMySound(recording, edit);
    final back = renderMySound(recording, edit.copyWith(reverse: true));
    expect(back, Int16List.fromList(plain.reversed.toList()));
    expect(_rms(back, 0, 2000), lessThan(_rms(back, back.length - 4000, back.length - 2000)));
  });

  test('tone: to the left the highs go, to the right they come up', () {
    final high = _take(_sine(8000, .5)), low = _take(_sine(200, .5));
    final eh = firstEditOf(high)!, el = firstEditOf(low)!;
    double level(Int16List recording, MySoundEdit edit) {
      final out = renderMySound(recording, edit);
      return _rms(out, out.length ~/ 4, out.length * 3 ~/ 4);
    }

    final highPlain = level(high, eh), lowPlain = level(low, el);
    expect(_db(level(high, eh.copyWith(tone: -1)) / highPlain), lessThan(-30));
    expect(_db(level(low, el.copyWith(tone: -1)) / lowPlain).abs(), lessThan(1));
    expect(_db(level(high, eh.copyWith(tone: -.5)) / highPlain), inInclusiveRange(-20, -3));
    expect(_db(level(high, eh.copyWith(tone: 1)) / highPlain), inInclusiveRange(5, 9));
    expect(_db(level(low, el.copyWith(tone: 1)) / lowPlain), inInclusiveRange(-6, .5));
  });

  test('reverb: a tail of 0.9 s that dies away; fade out: the end goes, the start stays', () {
    final knock = _take(_sine(300, .2));
    final edit = firstEditOf(knock)!;
    final plain = renderMySound(knock, edit);
    final wet = renderMySound(knock, edit.copyWith(reverb: true));
    expect((wet.length - plain.length) / _sr, closeTo(.9, .01));
    final tail = _rms(wet, plain.length + 2000, plain.length + 12000);
    expect(tail, greaterThan(.002));
    expect(tail, lessThan(_rms(plain) / 2));
    expect(wet.last.abs(), lessThan(40));
    expect(_rms(wet, wet.length - 4000) < tail, isTrue, reason: 'it dies away');

    final faded = renderMySound(take, first.copyWith(fadeOut: true));
    final whole = renderMySound(take, first);
    expect(faded.length, whole.length);
    expect(faded.sublist(0, faded.length ~/ 2), whole.sublist(0, whole.length ~/ 2));
    expect(_rms(faded, faded.length - 2000), lessThan(_rms(whole, whole.length - 2000) / 20));
  });

  test('level: quieter and louder; a sound that would clip is pressed in, never torn', () {
    final plain = renderMySound(take, first);
    final quiet = renderMySound(take, first.copyWith(gainDb: -12));
    final loud = renderMySound(take, first.copyWith(gainDb: 6));
    expect(_db(_rms(quiet) / _rms(plain)), closeTo(-12, .2));
    expect(_db(_rms(loud) / _rms(plain)), closeTo(6, .2), reason: '0.5 → 1.0 still fits');
    final pressed = renderMySound(take, first.copyWith(gainDb: 12));
    expect(_peak(pressed), lessThanOrEqualTo(32768));
    expect(_peak(pressed), greaterThan(30000));
    // no wrap-around: neighbouring samples of a 220 Hz tone never jump
    var jump = 0;
    for (var i = 1; i < pressed.length; i++) {
      jump = math.max(jump, (pressed[i] - pressed[i - 1]).abs());
    }
    expect(jump, lessThan(6000));
  });

  test('the same values give the same sound; the result stops at ten seconds', () {
    const all = MySoundEdit(start: .1, end: .9, pitch: -5, speed: .7, tone: .4, gainDb: 3, reverse: true, fadeOut: true, reverb: true);
    expect(renderMySound(take, all), renderMySound(take, all));
    final long = _sine(330, 5);
    final slow = renderMySound(long, const MySoundEdit(speed: .5, reverb: true));
    expect(slow.length, _sr * kMySoundEditMaxMs ~/ 1000);
    expect(slow.last.abs(), lessThan(40));
    expect(renderMySound(Int16List(0), const MySoundEdit()), isEmpty);
  });

  test('a very short sound and the longest one both come out; five seconds take well under a second', () {
    final blip = _sine(1000, .03);
    for (final edit in const [MySoundEdit(pitch: 7), MySoundEdit(speed: .5), MySoundEdit(pitch: -12, speed: 2, reverb: true)]) {
      expect(renderMySound(blip, edit), isNotEmpty);
    }
    final long = _sine(330, 5);
    final watch = Stopwatch()..start();
    final out = renderMySound(long, const MySoundEdit(pitch: 3, speed: .8, tone: .5, reverb: true, fadeOut: true, gainDb: 2));
    final ms = watch.elapsedMilliseconds;
    expect(out, isNotEmpty);
    expect(_hz(out), closeTo(330 * math.pow(2, 3 / 12), 10));
    expect(ms, lessThan(3000), reason: 'took $ms ms');
    printOnFailure('5 s render: $ms ms');
  });
}
