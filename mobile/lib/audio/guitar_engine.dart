import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

// Order matches the effect bits in guitar_signal.h.
enum GuitarEffect {
  overdrive,
  distortion,
  delay,
  noiseGate,
  amp,
  chorus,
  reverb,
}

// The native guitar_detail IDs follow declaration order.
enum GuitarDetail {
  driveTone(GuitarEffect.overdrive, 0, 1, .5, 100),
  driveLevel(GuitarEffect.overdrive, -12, 6, 0, 18),
  distortionTone(GuitarEffect.distortion, 0, 1, .5, 100),
  distortionLevel(GuitarEffect.distortion, -12, 6, 0, 18),
  delayTime(GuitarEffect.delay, 40, 1000, 320, 192),
  feedback(GuitarEffect.delay, 0, .85, .32, 85),
  gateThreshold(GuitarEffect.noiseGate, -72, -24, -54, 48),
  gateRelease(GuitarEffect.noiseGate, 40, 500, 180, 46),
  ampGain(GuitarEffect.amp, 0, 32, 8, 32),
  bass(GuitarEffect.amp, -12, 12, 0, 24),
  middle(GuitarEffect.amp, -12, 12, 0, 24),
  treble(GuitarEffect.amp, -12, 12, 0, 24),
  master(GuitarEffect.amp, -36, 6, -3, 42),
  gateHold(GuitarEffect.noiseGate, 5, 200, 45, 39),
  chorusRate(GuitarEffect.chorus, .1, 4, .8, 39),
  chorusDepth(GuitarEffect.chorus, 0, 1, .45, 100),
  chorusMix(GuitarEffect.chorus, 0, 1, .32, 100),
  reverbDecay(GuitarEffect.reverb, .3, 4, 1.4, 37),
  reverbDamping(GuitarEffect.reverb, 0, 1, .45, 100),
  reverbMix(GuitarEffect.reverb, 0, 1, .22, 100);

  const GuitarDetail(this.effect, this.min, this.max, this.initial, this.steps);
  final GuitarEffect effect;
  final double min, max, initial;
  final int steps;
}

/// The Windows engine owns audio callbacks. Flutter only sends controls and
/// copies the two mono takes after the device thread has stopped.
class GuitarEngine {
  GuitarEngine()
    : _library = DynamicLibrary.open(
        '${File(Platform.resolvedExecutable).parent.path}\\humtrack_guitar.dll',
      );
  final DynamicLibrary _library;
  static const rate = 48000;

  late final _list = _library.lookupFunction<Int32 Function(), int Function()>(
    'guitar_list',
  );
  late final _name = _library.lookupFunction<
    Pointer<Uint8> Function(Int32, Int32),
    Pointer<Uint8> Function(int, int)
  >('guitar_name');
  late final _error = _library.lookupFunction<
    Pointer<Uint8> Function(Int32),
    Pointer<Uint8> Function(int)
  >('guitar_error');
  late final _open = _library
      .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
        'guitar_open',
      );
  late final stop = _library.lookupFunction<Void Function(), void Function()>(
    'guitar_stop',
  );
  late final close = _library.lookupFunction<Void Function(), void Function()>(
    'guitar_close',
  );
  late final _effects = _library
      .lookupFunction<Void Function(Int32), void Function(int)>(
        'guitar_effects',
      );
  late final _amount = _library
      .lookupFunction<Void Function(Int32, Float), void Function(int, double)>(
        'guitar_amount',
      );
  void setAmount(GuitarEffect effect, double amount) =>
      _amount(1 << effect.index, amount);

  late final _detail = _library
      .lookupFunction<Void Function(Int32, Float), void Function(int, double)>(
        'guitar_detail',
      );
  void setDetail(GuitarDetail parameter, double value) =>
      _detail(parameter.index, value);

  late final volume = _library
      .lookupFunction<Void Function(Float), void Function(double)>(
        'guitar_volume',
      );
  late final peak = _library
      .lookupFunction<Float Function(), double Function()>('guitar_peak');
  late final outputPeak = _library
      .lookupFunction<Float Function(), double Function()>(
        'guitar_output_peak',
      );
  late final lost = _library.lookupFunction<Int32 Function(), int Function()>(
    'guitar_lost',
  );
  late final _record = _library
      .lookupFunction<Int32 Function(Int32), int Function(int)>(
        'guitar_record',
      );
  late final frames = _library.lookupFunction<Int32 Function(), int Function()>(
    'guitar_frames',
  );
  late final _take = _library.lookupFunction<
    Pointer<Float> Function(Int32),
    Pointer<Float> Function(int)
  >('guitar_take');

  String _text(Pointer<Uint8> p) {
    var n = 0;
    while (p[n] != 0) {
      n++;
    }
    return utf8.decode(p.asTypedList(n), allowMalformed: true);
  }

  void _check(int code) {
    if (code != 0) throw StateError(_text(_error(code)));
  }

  void refresh() => _check(_list());
  List<String> devices({required bool output}) {
    final names = <String>[];
    for (var i = 0; ; i++) {
      final p = _name(output ? 1 : 0, i);
      if (p == nullptr) return names;
      names.add(_text(p));
    }
  }

  void open(int input, int? output) => _check(_open(input, output ?? -1));
  void setEffects(Set<GuitarEffect> effects) {
    var mask = 0;
    for (final effect in effects) {
      mask |= 1 << effect.index;
    }
    _effects(mask);
  }

  void record(int capacity) => _check(_record(capacity));
  Float32List take({required bool wet}) {
    final p = _take(wet ? 1 : 0);
    if (p == nullptr) return Float32List(0);
    return Float32List.fromList(p.asTypedList(frames()));
  }
}
