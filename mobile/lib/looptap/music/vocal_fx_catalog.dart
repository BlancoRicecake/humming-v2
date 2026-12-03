import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';

class VocalEffectChoice {
  const VocalEffectChoice(this.type, this.params);

  /// The effect's code (kept in the song; never shown).
  final String type;
  final Map<String, dynamic> params;

  /// The name on screen.
  String label(L10n l) => switch (type) {
    'gate' => l.vocalFxGate,
    'deess' => l.vocalFxDeess,
    'tone' => l.vocalFxTone,
    'compressor' => l.vocalFxCompressor,
    'saturation' => l.vocalFxSaturation,
    'chorus' => l.vocalFxChorus,
    'doubler' => l.vocalFxDoubler,
    'flanger' => l.vocalFxFlanger,
    'telephone' => l.vocalFxTelephone,
    'lofi' => l.vocalFxLofi,
    'tremolo' => l.vocalFxTremolo,
    'robot' => l.vocalFxRobot,
    _ => type,
  };
  FxNode node({double mix = 1}) =>
      FxNode(type: type, params: {...params, 'mix': mix});
}

/// These effects render locally; the existing six server effects remain valid.
/// audio-001: thresholds are relative to the take brought to −18 dBFS (see
/// vocal_fx_local.dart), so they mean the same on a quiet recording.
const localVocalEffects = [
  VocalEffectChoice('gate', {'threshold': -42.0}),
  VocalEffectChoice('deess', {
    'threshold': -28.0,
    'reduction': .7,
  }),
  VocalEffectChoice('tone', {
    'cut': 80.0,
    'low': 0.0,
    'presence': 2.0,
    'air': 1.5,
  }),
  VocalEffectChoice('compressor', {'threshold': -24.0, 'ratio': 3.0}),
  VocalEffectChoice('saturation', {'drive': 2.0}),
  VocalEffectChoice('chorus', {
    'rate': .8,
    'depth': 3.0,
    'wet': .35,
  }),
  VocalEffectChoice('doubler', {'depth': 1.8, 'wet': .4}),
  VocalEffectChoice('flanger', {
    'rate': .3,
    'depth': 1.6,
    'wet': .5,
  }),
  VocalEffectChoice('telephone', {
    'low': 350.0,
    'high': 3200.0,
  }),
  VocalEffectChoice('lofi', {'bits': 8.0, 'rate': 8000.0}),
  VocalEffectChoice('tremolo', {'rate': 4.0, 'depth': .65}),
  // audio-001: the voice on one fixed note ("rate" Hz), not a ring modulator.
  VocalEffectChoice('robot', {'rate': 110.0, 'wet': 1.0}),
];

/// The effects the server renders (the take editor's six).
const kServerVocalEffects = {'eq', 'reverb', 'comp', 'delay', 'stretch', 'pitch'};

/// ui-023 E: this version can render [type] (on the device, on the server,
/// or it is autotune). A take made by a later version may carry others:
/// they are left out when the take is rendered again, never sent anywhere.
bool isKnownVocalEffect(String type) =>
    type == 'autotune' || kServerVocalEffects.contains(type) || localVocalEffects.any((e) => e.type == type);

/// The name of effect [type] on screen. An effect this version does not
/// know is "unknown effect" (its code is never shown).
String vocalEffectLabel(L10n l, String type) {
  for (final effect in localVocalEffects) {
    if (effect.type == type) return effect.label(l);
  }
  return switch (type) {
    'eq' => l.ltFxEq,
    'reverb' => l.ltFxReverb,
    'comp' => l.ltFxComp,
    'delay' => l.ltFxDelay,
    'stretch' => l.ltFxStretch,
    'pitch' => l.ltFxPitch,
    'autotune' => l.ltEditorAutotuneTitle,
    _ => l.vocalFxUnknown,
  };
}

class VocalEffectPreset {
  const VocalEffectPreset(this.id, this.effects);
  final String id;
  final List<Map<String, dynamic>> effects;

  /// The name on screen.
  String label(L10n l) => switch (id) {
    'clean' => l.vocalPresetClean,
    'warm' => l.vocalPresetWarm,
    'double' => l.vocalPresetDouble,
    'choral' => l.vocalPresetChoral,
    'phone' => l.vocalPresetPhone,
    'cassette' => l.vocalPresetCassette,
    'robot' => l.vocalPresetRobot,
    'underwater' => l.vocalPresetUnderwater,
    _ => id,
  };
  List<FxNode> nodes() => [
    for (final f in effects)
      FxNode(
        type: f['type'] as String,
        params: Map<String, dynamic>.from(f)..remove('type'),
      ),
  ];
}

/// Presets replace the sound-design chain while retaining recorded autotune.
/// audio-001: each ends with a compressor whose "target" brings the voice to
/// one loudness (−20 dBFS), so a quiet take is heard and the presets compare.
const vocalEffectPresets = [
  // rumble and room noise out, a clear top, even loudness
  VocalEffectPreset('clean', [
    {'type': 'gate', 'threshold': -46.0},
    {'type': 'tone', 'cut': 90.0, 'low': -1.0, 'presence': 3.0, 'air': 3.0},
    {'type': 'deess', 'threshold': -26.0, 'reduction': .6},
    {'type': 'compressor', 'threshold': -24.0, 'ratio': 3.0, 'target': -20.0},
  ]),
  // more body, a rounder top, a touch of tape-like clipping
  VocalEffectPreset('warm', [
    {'type': 'tone', 'cut': 70.0, 'low': 4.0, 'presence': -1.5, 'air': -3.5},
    {'type': 'saturation', 'drive': 2.6, 'warmth': 1.0, 'mix': .7},
    {'type': 'deess', 'threshold': -26.0, 'reduction': .5},
    {'type': 'compressor', 'threshold': -22.0, 'ratio': 2.5, 'target': -20.0},
  ]),
  // the same line sung twice more, a little late and off pitch
  VocalEffectPreset('double', [
    {'type': 'tone', 'cut': 80.0, 'low': 0.0, 'presence': 1.5, 'air': 1.0},
    {'type': 'doubler', 'wet': .5, 'depth': 2.6},
    {'type': 'compressor', 'threshold': -22.0, 'ratio': 2.5, 'target': -20.0},
  ]),
  // a small group: two doubles and two chorus voices, airy
  VocalEffectPreset('choral', [
    {'type': 'doubler', 'wet': .4, 'depth': 2.2},
    {'type': 'chorus', 'wet': .5, 'depth': 3.5, 'rate': .6},
    {'type': 'tone', 'cut': 100.0, 'low': 0.0, 'presence': 0.0, 'air': 2.5},
    {'type': 'compressor', 'threshold': -22.0, 'ratio': 2.0, 'target': -20.0},
  ]),
  // a narrow nasal band, driven and squashed like a small speaker
  VocalEffectPreset('phone', [
    {'type': 'telephone', 'low': 380.0, 'high': 3200.0, 'res': 1.0},
    {'type': 'saturation', 'drive': 3.5, 'warmth': 0.0, 'mix': .65},
    {'type': 'compressor', 'threshold': -26.0, 'ratio': 6.0, 'target': -20.0},
  ]),
  // tape: soft clipping, pitch that drifts, a dull top, hiss
  VocalEffectPreset('cassette', [
    {'type': 'saturation', 'drive': 2.4, 'warmth': 1.2},
    {'type': 'lofi', 'bits': 12.0, 'rate': 13000.0, 'wow': 1.0, 'hiss': 1.0},
    {'type': 'telephone', 'low': 70.0, 'high': 6000.0, 'res': 0.0},
    {'type': 'compressor', 'threshold': -22.0, 'ratio': 2.5, 'target': -20.0},
  ]),
  // every word on one note (A2)
  VocalEffectPreset('robot', [
    {'type': 'robot', 'rate': 110.0, 'wet': 1.0},
    {'type': 'telephone', 'low': 150.0, 'high': 5000.0, 'res': 0.0},
    {'type': 'compressor', 'threshold': -24.0, 'ratio': 4.0, 'target': -20.0},
  ]),
  // only the lows get through, and they waver
  VocalEffectPreset('underwater', [
    {'type': 'telephone', 'low': 80.0, 'high': 700.0, 'res': 0.0},
    {'type': 'chorus', 'wet': .6, 'depth': 5.0, 'rate': 1.1},
    {'type': 'tremolo', 'rate': 6.0, 'depth': .22},
    {'type': 'compressor', 'threshold': -22.0, 'ratio': 2.0, 'target': -22.0},
  ]),
];

List<FxNode> vocalPresetChain(VocalClip clip, VocalEffectPreset preset) => [
  for (final fx in clip.fx.where((f) => f.type == 'autotune')) fx.copy(),
  ...preset.nodes(),
];
