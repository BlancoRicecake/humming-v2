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
const localVocalEffects = [
  VocalEffectChoice('gate', {'threshold': -42.0}),
  VocalEffectChoice('deess', {
    'threshold': -28.0,
    'reduction': .7,
  }),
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
  // Ring modulation gives a metallic robot tone; this is not a speech vocoder.
  VocalEffectChoice('robot', {'rate': 65.0, 'wet': .8}),
];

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
const vocalEffectPresets = [
  VocalEffectPreset('clean', [
    {'type': 'gate', 'threshold': -44.0},
    {'type': 'deess', 'threshold': -28.0, 'reduction': .6},
  ]),
  VocalEffectPreset('warm', [
    {'type': 'deess', 'threshold': -26.0, 'reduction': .5},
    {'type': 'saturation', 'drive': 1.6, 'mix': .6},
  ]),
  VocalEffectPreset('double', [
    {'type': 'doubler', 'wet': .5, 'depth': 2.4},
    {'type': 'saturation', 'drive': 1.5, 'mix': .3},
  ]),
  VocalEffectPreset('choral', [
    {'type': 'doubler', 'wet': .25, 'depth': 1.5},
    {'type': 'chorus', 'wet': .35, 'depth': 3.5, 'rate': .65},
  ]),
  VocalEffectPreset('phone', [
    {'type': 'telephone', 'low': 400.0, 'high': 3000.0},
    {'type': 'saturation', 'drive': 2.5, 'mix': .5},
  ]),
  VocalEffectPreset('cassette', [
    {'type': 'telephone', 'low': 100.0, 'high': 5000.0, 'mix': .65},
    {'type': 'lofi', 'bits': 10.0, 'rate': 12000.0, 'mix': .65},
    {'type': 'tremolo', 'rate': 1.2, 'depth': .12},
  ]),
  VocalEffectPreset('robot', [
    {'type': 'robot', 'rate': 110.0, 'wet': 1.0},
    {'type': 'telephone', 'low': 180.0, 'high': 4200.0, 'mix': .7},
  ]),
  VocalEffectPreset('underwater', [
    {'type': 'telephone', 'low': 100.0, 'high': 1100.0},
    {'type': 'chorus', 'wet': .45, 'depth': 4.0, 'rate': .45},
  ]),
];

List<FxNode> vocalPresetChain(VocalClip clip, VocalEffectPreset preset) => [
  for (final fx in clip.fx.where((f) => f.type == 'autotune')) fx.copy(),
  ...preset.nodes(),
];
