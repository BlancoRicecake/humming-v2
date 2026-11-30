// gt-001 expanded guitar stroke controls: spread (ms), falloff and accent
// per direction, plus "일반으로 되돌리기". Values live in LoopPrefs so the
// basic ↓ / ↑ / pattern chips in the piano roll use the last settings.
// gt-002 adds the string section: "줄 배정", "울림 아르페지오", "울림 되돌리기",
// the string number view, a manual string choice and the limitation hints.
// gt-003 adds the "연주법" row: 일반 / 짧게 / 팜뮤트 근사 / 하모닉스 근사, with
// the approximation labels and the last apply's counts.
// gt-004 adds "줄별 울림 유지" next to the string actions, with its last
// result line ("연장 N · 그대로 M" plus reasons).
import 'package:flutter/material.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../theme/tokens.dart';

import '../../models/loop_models.dart'
    show
        ArticulationKind,
        StrokeDir,
        kHarmonicToneHi,
        kHarmonicToneLo,
        kPalmToneHi,
        kPalmToneLo;
import '../../music/guitar_articulation.dart' show ArtRole;
import '../../music/guitar_stroke.dart';
import '../../state/loop_prefs.dart';

/// The stroke the user's saved settings describe for [dir].
StrokeSpec currentStrokeSpec(StrokeDir dir) {
  final p = LoopPrefs.instance;
  final down = dir == StrokeDir.down;
  return StrokeSpec(
    dir: dir,
    spreadMs: (down ? p.strokeDownSpread : p.strokeUpSpread).value.toDouble(),
    falloff: p.strokeFalloff.value / 100,
    accent: (down ? p.strokeDownAccent : p.strokeUpAccent).value / 100,
  ).clamped;
}

/// What the expanded panel asked for.
enum GuitarStrokeAction {
  down,
  up,
  pattern,
  revert,
  // gt-002
  assignStrings,
  ring,
  revertRing,
  toggleStringView,
  setString,
  autoString,
  // gt-003: [GuitarPanelResult.kind] null = 일반으로
  articulation,
  // gt-004 줄별 울림 유지
  sustain,
}

/// The panel's choice; [string] is set for [GuitarStrokeAction.setString],
/// [kind] for [GuitarStrokeAction.articulation] (null = back to normal).
typedef GuitarPanelResult =
    ({GuitarStrokeAction action, int? string, ArticulationKind? kind});

Future<GuitarPanelResult?> showGuitarStrokePanel(
  BuildContext context, {
  required bool canApply,
  required bool canRevert,
  bool canAssign = false,
  bool canRing = false,
  bool canRevertRing = false,
  bool canChooseString = false,
  Set<int> playableStrings = const {},
  bool stringView = false,
  bool grooved = false,
  int selectedCount = 0,
  bool canArticulate = false,
  String? articulationResult,
  List<ArtRole> articulationShort = const [],
  String? naturalHarmonicInfo,
  bool canSustain = false,
  String? sustainResult,
  // the PC says "강약" where the phone says "세기"
  bool desktop = false,
}) {
  final prefs = LoopPrefs.instance;
  final l = L10n.of(context);
  Widget slider(
    StateSetter setSheet,
    String key,
    String label,
    ValueNotifier<int> value,
    int min,
    int max,
    String unit,
    Future<void> Function(int v) save,
  ) => Row(
    children: [
      SizedBox(
        width: 150,
        child: Text('$label ${value.value}$unit'),
      ),
      Expanded(
        child: Slider(
          key: ValueKey(key),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          value: value.value.clamp(min, max).toDouble(),
          onChanged: (v) => setSheet(() => value.value = v.round()),
          onChangeEnd: (v) => save(v.round()),
        ),
      ),
    ],
  );
  GuitarPanelResult pick(
    GuitarStrokeAction a, [
    int? string,
    ArticulationKind? kind,
  ]) => (action: a, string: string, kind: kind);
  const small = TextStyle(fontSize: 11);
  return showModalBottomSheet<GuitarPanelResult>(
    context: context,
    isScrollControlled: true,
    builder:
        (context) => StatefulBuilder(
          builder:
              (context, setSheet) => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.gridGuitarStroke),
                    Text(
                      key: const ValueKey('guitar-panel-scope'),
                      selectedCount > 0
                          ? l.strokeScopeSelected(selectedCount)
                          : l.strokeScopeTrack,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    slider(
                      setSheet,
                      'stroke-down-spread',
                      l.strokeSpreadDown,
                      prefs.strokeDownSpread,
                      5,
                      60,
                      ' ms',
                      (v) => prefs.setStroke(downSpread: v),
                    ),
                    slider(
                      setSheet,
                      'stroke-up-spread',
                      l.strokeSpreadUp,
                      prefs.strokeUpSpread,
                      5,
                      60,
                      ' ms',
                      (v) => prefs.setStroke(upSpread: v),
                    ),
                    slider(
                      setSheet,
                      'stroke-falloff',
                      l.strokeFalloff,
                      prefs.strokeFalloff,
                      0,
                      40,
                      '%',
                      (v) => prefs.setStroke(falloff: v),
                    ),
                    slider(
                      setSheet,
                      'stroke-down-accent',
                      desktop ? l.strokeAccentDownDesktop : l.strokeAccentDown,
                      prefs.strokeDownAccent,
                      50,
                      130,
                      '%',
                      (v) => prefs.setStroke(downAccent: v),
                    ),
                    slider(
                      setSheet,
                      'stroke-up-accent',
                      desktop ? l.strokeAccentUpDesktop : l.strokeAccentUp,
                      prefs.strokeUpAccent,
                      50,
                      130,
                      '%',
                      (v) => prefs.setStroke(upAccent: v),
                    ),
                    Text(
                      l.strokeSpreadNote,
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          key: const ValueKey('stroke-panel-revert'),
                          onPressed:
                              canRevert
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.revert))
                                  : null,
                          child: Text(l.strokeBackToNormal),
                        ),
                        FilledButton(
                          key: const ValueKey('stroke-panel-down'),
                          onPressed:
                              canApply
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.down))
                                  : null,
                          child: Text(l.strokeApplyDown),
                        ),
                        FilledButton(
                          key: const ValueKey('stroke-panel-up'),
                          onPressed:
                              canApply
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.up))
                                  : null,
                          child: Text(l.strokeApplyUp),
                        ),
                        FilledButton(
                          key: const ValueKey('stroke-panel-pattern'),
                          onPressed:
                              canApply
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.pattern))
                                  : null,
                          child: Text(
                            l.strokeApplyPatternNamed(strokePatternById(prefs.strokePattern.value).label),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(l.strokeTechnique),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (key, label, kind) in [
                          ('articulation-normal', l.strokeTechniqueNormal, null),
                          (
                            'articulation-staccato',
                            l.strokeTechniqueShort,
                            ArticulationKind.staccato,
                          ),
                          (
                            'articulation-palm',
                            l.strokeTechniquePalmTone,
                            ArticulationKind.palmTone,
                          ),
                          (
                            'articulation-harmonic',
                            l.strokeTechniqueHarmonicTone,
                            ArticulationKind.harmonicTone,
                          ),
                        ])
                          OutlinedButton(
                            key: ValueKey(key),
                            onPressed:
                                canArticulate
                                    ? () => Navigator.of(context).pop(
                                      pick(
                                        GuitarStrokeAction.articulation,
                                        null,
                                        kind,
                                      ),
                                    )
                                    : null,
                            child: Text(label),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      key: const ValueKey('articulation-labels'),
                      l.strokeTechniqueNote(prefs.articulationStaccatoMs.value, kPalmToneLo, kPalmToneHi, kHarmonicToneLo, kHarmonicToneHi),
                      style: small,
                    ),
                    if (naturalHarmonicInfo != null)
                      Text(
                        key: const ValueKey('articulation-natural-info'),
                        naturalHarmonicInfo,
                        style: small,
                      ),
                    if (articulationShort.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          key: const ValueKey('articulation-short-badge'),
                          l.strokeToneUnavailable(
                            articulationShort
                                .map((r) => r == ArtRole.muteVoice ? l.gridPalmMute : l.gridHarmonics)
                                .reduce(l.strokeTechniqueJoin),
                          ),
                          style: const TextStyle(
                            fontSize: 11,
                            color: LT.amber,
                          ),
                        ),
                      ),
                    if (articulationResult != null)
                      Text(
                        key: const ValueKey('articulation-result'),
                        articulationResult,
                        style: small,
                      ),
                    const Divider(height: 24),
                    Text(
                      l.strokeStringsTitle,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          key: const ValueKey('guitar-assign'),
                          onPressed:
                              canAssign
                                  ? () => Navigator.of(context).pop(
                                    pick(GuitarStrokeAction.assignStrings),
                                  )
                                  : null,
                          child: Text(l.shortcutGuitarStrings),
                        ),
                        FilledButton(
                          key: const ValueKey('guitar-ring'),
                          onPressed:
                              canRing
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.ring))
                                  : null,
                          child: Text(l.shortcutGuitarRing),
                        ),
                        FilledButton(
                          key: const ValueKey('guitar-sustain'),
                          onPressed:
                              canSustain
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.sustain))
                                  : null,
                          child: Text(l.strokeKeepStringsRinging),
                        ),
                        OutlinedButton(
                          key: const ValueKey('guitar-ring-revert'),
                          onPressed:
                              canRevertRing
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.revertRing))
                                  : null,
                          child: Text(l.strokeUndoRinging),
                        ),
                        OutlinedButton(
                          key: const ValueKey('guitar-string-view'),
                          onPressed:
                              () => Navigator.of(
                                context,
                              ).pop(pick(GuitarStrokeAction.toggleStringView)),
                          child: Text(
                            stringView
                                ? l.strokeHideStringNumbers
                                : l.strokeShowStringNumbers,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      key: const ValueKey('guitar-sustain-info'),
                      l.strokeKeepRingingNote,
                      style: small,
                    ),
                    if (sustainResult != null)
                      Text(
                        key: const ValueKey('guitar-sustain-result'),
                        sustainResult,
                        style: small,
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(l.strokeSetString),
                        for (var string = 1; string <= 6; string++)
                          OutlinedButton(
                            key: ValueKey('guitar-string-$string'),
                            onPressed:
                                canChooseString &&
                                        playableStrings.contains(string)
                                    ? () => Navigator.of(context).pop(
                                      pick(GuitarStrokeAction.setString, string),
                                    )
                                    : null,
                            child: Text('$string'),
                          ),
                        OutlinedButton(
                          key: const ValueKey('guitar-string-auto'),
                          onPressed:
                              canChooseString
                                  ? () => Navigator.of(
                                    context,
                                  ).pop(pick(GuitarStrokeAction.autoString))
                                  : null,
                          child: Text(l.strokeStringAuto),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l.strokeStringRulesNote,
                      style: const TextStyle(fontSize: 11),
                    ),
                    if (grooved)
                      Padding(
                        key: const ValueKey('guitar-groove-hint'),
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          l.strokeGrooveNote,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
        ),
  );
}
