// ui-030 D (PWO-10, docs/specs/ui/ui-030-phone-small-sheets.md): the
// phone's windows for the picked notes, in the small frame under the
// editor's two rows (the grid behind shows what was applied): quantize,
// humanize, arpeggio, the chord kind, split.
//
// What they set and do is what the sheets from the bottom did (the same
// LoopPrefs values, the same keys on the controls); the desktop keeps those
// sheets (note_tool_sheets.dart, arp_sheet.dart, chord_type_sheet.dart).
// The apply button says what it is applied to.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/arpeggiate.dart';
import '../../music/pitch_note_edit.dart' show QuantizeGrid;
import '../../music/theory.dart';
import '../../state/loop_prefs.dart';
import '../../theme/tokens.dart';
import 'phone_sheet.dart';

/// From the screen's top: under the top bar and the tool row.
const double kPhoneNoteWindowTop = 88;

/// A small window over the grid: the screen behind is dimmed less, so what
/// was applied shows at once.
Future<T?> showPhoneNoteWindow<T>(BuildContext context, {required WidgetBuilder builder}) =>
    showPhoneSheet<T>(context, label: 'notes', dim: false, builder: builder);

/// What the apply button says: "apply to n notes", or "apply to the whole
/// track" when nothing is picked.
String phoneApplyLabel(L10n l, int selected) => selected > 0 ? l.phoneApplyToNotes(selected) : l.phoneApplyToTrack;

/// "Cancel" and the apply button (44 high). Keys `<id>-cancel`,
/// `<id>-apply`. [onApply] null: nothing to apply it to.
class PhoneApplyRow extends StatelessWidget {
  const PhoneApplyRow({super.key, required this.id, required this.label, required this.onApply});
  final String id, label;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget button(String key, String text, VoidCallback? onTap, {bool primary = false}) {
      final on = onTap != null;
      final bg = primary ? LT.lime : LT.surface2;
      return Semantics(
        button: true,
        enabled: on,
        child: Opacity(
          opacity: on ? 1 : .4,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(LTRadius.control),
                border: Border.all(color: primary ? bg : LT.border),
              ),
              // ("Apply to 2 notes" in a narrow window with large text:
              // smaller, never cut)
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  style: LTType.inter(size: 13, weight: FontWeight.w700, color: primary ? LT.bg : LT.t1),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          button('$id-cancel', l.cancel, () => Navigator.of(context).pop()),
          const SizedBox(width: 8),
          Expanded(child: button('$id-apply', label, onApply, primary: true)),
        ],
      ),
    );
  }
}

/// A value's words and its slider on one row.
Widget _sliderRow(String label, Widget slider) => Row(
  children: [
    ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 130),
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t2),
      ),
    ),
    Expanded(child: slider),
  ],
);

Widget _switchRow({required String key, required String title, required bool value, required ValueChanged<bool> onChanged}) =>
    SwitchListTile(
      key: ValueKey(key),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1)),
      value: value,
      onChanged: onChanged,
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: 6, runSpacing: 6, children: chips);

/// Quantize: the grid on the left; the strength, "ends too" and the buttons
/// on the right. True when "apply" was pressed. [selected]: how many notes
/// are picked (0 = the whole track).
Future<bool> showPhoneQuantizeWindow(
  BuildContext context, {
  required bool canApply,
  bool showEnds = true,
  int selected = 0,
}) async {
  final prefs = LoopPrefs.instance;
  final apply = await showPhoneNoteWindow<bool>(
    context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final l = L10n.of(context);
            return PhoneSheet.small(
              key: const ValueKey('quantize-window'),
              title: l.noteQuantize,
              top: kPhoneNoteWindowTop,
              left: _chips([
                for (final g in QuantizeGrid.values)
                  ChoiceChip(
                    key: ValueKey('quantize-grid-${g.name}'),
                    label: Text(g.label),
                    selected: prefs.quantizeGrid.value == g.name,
                    onSelected: (_) {
                      prefs.setQuantize(grid: g.name);
                      setSheet(() {});
                    },
                  ),
              ]),
              right: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sliderRow(
                    l.quantizeStrengthValue(prefs.quantizeStrength.value.round()),
                    Slider(
                      key: const ValueKey('quantize-strength'),
                      min: 0,
                      max: 100,
                      divisions: 100,
                      value: prefs.quantizeStrength.value,
                      onChanged: (v) => setSheet(() => prefs.quantizeStrength.value = v),
                      onChangeEnd: (v) => prefs.setQuantize(strength: v),
                    ),
                  ),
                  if (showEnds)
                    _switchRow(
                      key: 'quantize-ends',
                      title: l.quantizeEndsToo,
                      value: prefs.quantizeEnds.value,
                      onChanged: (v) {
                        prefs.setQuantize(ends: v);
                        setSheet(() {});
                      },
                    ),
                ],
              ),
              rightFooter: PhoneApplyRow(
                id: 'quantize',
                label: phoneApplyLabel(l, selected),
                onApply: canApply ? () => Navigator.of(context).pop(true) : null,
              ),
            );
          },
        ),
  );
  return apply == true;
}

/// Humanize: the two ranges and the buttons. True when "apply" was pressed.
Future<bool> showPhoneHumanizeWindow(BuildContext context, {required bool canApply, int selected = 0}) async {
  final prefs = LoopPrefs.instance;
  final apply = await showPhoneNoteWindow<bool>(
    context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final l = L10n.of(context);
            return PhoneSheet.small(
              key: const ValueKey('humanize-window'),
              title: l.noteHumanize,
              top: kPhoneNoteWindowTop,
              maxWidth: 480,
              body: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sliderRow(
                    l.humanizeTimingValue((prefs.humanizeTiming.value * 100).round()),
                    Slider(
                      key: const ValueKey('humanize-timing'),
                      min: 0,
                      max: 50,
                      divisions: 50,
                      value: prefs.humanizeTiming.value * 100,
                      onChanged: (v) => setSheet(() => prefs.humanizeTiming.value = v / 100),
                      onChangeEnd: (v) => prefs.setHumanize(timing: v / 100),
                    ),
                  ),
                  _sliderRow(
                    l.humanizeVelocityValue(prefs.humanizeVelocity.value),
                    Slider(
                      key: const ValueKey('humanize-velocity'),
                      min: 0,
                      max: 40,
                      divisions: 40,
                      value: prefs.humanizeVelocity.value.toDouble(),
                      onChanged: (v) => setSheet(() => prefs.humanizeVelocity.value = v.round()),
                      onChangeEnd: (v) => prefs.setHumanize(velocity: v.round()),
                    ),
                  ),
                  PhoneApplyRow(
                    id: 'humanize',
                    label: phoneApplyLabel(l, selected),
                    onApply: canApply ? () => Navigator.of(context).pop(true) : null,
                  ),
                ],
              ),
            );
          },
        ),
  );
  return apply == true;
}

/// Arpeggio: the direction and the rate on the left; the length, the
/// octaves, "keep the chord muted" and the buttons on the right. True when
/// "apply" was pressed. [selected]: how many notes are picked.
Future<bool> showPhoneArpWindow(BuildContext context, {required bool canApply, int selected = 0}) async {
  final prefs = LoopPrefs.instance;
  final apply = await showPhoneNoteWindow<bool>(
    context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final l = L10n.of(context);
            return PhoneSheet.small(
              key: const ValueKey('arp-window'),
              title: l.noteArpeggio,
              top: kPhoneNoteWindowTop,
              left: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _chips([
                    for (final s in ArpStyle.values)
                      ChoiceChip(
                        key: ValueKey('arp-style-${s.name}'),
                        label: Text(s.label(l)),
                        selected: prefs.arpStyle.value == s.name,
                        onSelected: (_) {
                          prefs.setArp(style: s.name);
                          setSheet(() {});
                        },
                      ),
                  ]),
                  const SizedBox(height: 8),
                  _chips([
                    for (final g in QuantizeGrid.values)
                      ChoiceChip(
                        key: ValueKey('arp-rate-${g.name}'),
                        label: Text(g.label),
                        selected: prefs.arpGrid.value == g.name,
                        onSelected: (_) {
                          prefs.setArp(grid: g.name);
                          setSheet(() {});
                        },
                      ),
                  ]),
                ],
              ),
              right: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sliderRow(
                    l.arpGateValue(prefs.arpGate.value),
                    Slider(
                      key: const ValueKey('arp-gate'),
                      min: 10,
                      max: 200,
                      divisions: 190,
                      value: prefs.arpGate.value.toDouble(),
                      onChanged: (v) => setSheet(() => prefs.arpGate.value = v.round()),
                      onChangeEnd: (v) => prefs.setArp(gate: v.round()),
                    ),
                  ),
                  _sliderRow(
                    l.arpOctavesValue(prefs.arpOctaves.value),
                    Slider(
                      key: const ValueKey('arp-octaves'),
                      min: 1,
                      max: 4,
                      divisions: 3,
                      value: prefs.arpOctaves.value.toDouble(),
                      onChanged: (v) => setSheet(() => prefs.arpOctaves.value = v.round()),
                      onChangeEnd: (v) => prefs.setArp(octaves: v.round()),
                    ),
                  ),
                  _switchRow(
                    key: 'arp-keep-original',
                    title: l.arpKeepChord,
                    value: prefs.arpKeepOriginal.value,
                    onChanged: (v) {
                      prefs.setArp(keepOriginal: v);
                      setSheet(() {});
                    },
                  ),
                ],
              ),
              rightFooter: PhoneApplyRow(
                id: 'arp',
                // (an arpeggio is made of picked notes only)
                label: selected > 0 ? l.phoneApplyToNotes(selected) : l.apply,
                onApply: canApply ? () => Navigator.of(context).pop(true) : null,
              ),
            );
          },
        ),
  );
  return apply == true;
}

/// The chord kind on the left, the inversion on the right. A press sets it
/// at once (no apply button, as before). [chromatic]: the song has no
/// seven-note scale, so the kinds that follow the scale are off.
Future<void> showPhoneChordTypeWindow(BuildContext context, {required bool chromatic}) async {
  final prefs = LoopPrefs.instance;
  await showPhoneNoteWindow<void>(
    context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final l = L10n.of(context);
            final current = ChordType.byName(prefs.chordType.value);
            final shown = effectiveChordType(current, chromatic ? 'chromatic' : 'major');
            return PhoneSheet.small(
              key: const ValueKey('chord-window'),
              title: l.chordSheetTitle,
              top: kPhoneNoteWindowTop,
              leftFlex: 3,
              rightFlex: 2,
              left: _chips([
                for (final t in ChordType.values)
                  ChoiceChip(
                    key: ValueKey('chord-type-${t.name}'),
                    label: Text(t.label(l)),
                    selected: shown == t,
                    onSelected:
                        chromatic && t.diatonic
                            ? null
                            : (_) {
                              prefs.setChord(type: t.name);
                              setSheet(() {});
                            },
                  ),
              ]),
              right: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.phoneChordInversion, style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t2)),
                  const SizedBox(height: 6),
                  SegmentedButton<int>(
                    key: const ValueKey('chord-inversion'),
                    segments: const [
                      ButtonSegment(value: 0, label: Text('0')),
                      ButtonSegment(value: 1, label: Text('1')),
                      ButtonSegment(value: 2, label: Text('2')),
                    ],
                    selected: {prefs.chordInversion.value},
                    onSelectionChanged: (v) {
                      prefs.setChord(inversion: v.first);
                      setSheet(() {});
                    },
                  ),
                ],
              ),
            );
          },
        ),
  );
}

/// What the split window was closed with.
enum PhoneSplitKind { playhead, middle, parts, grid }

class PhoneSplit {
  const PhoneSplit(this.kind, {this.parts = 2, this.grid});
  final PhoneSplitKind kind;

  /// [PhoneSplitKind.parts]: into how many.
  final int parts;

  /// [PhoneSplitKind.grid]: by which grid.
  final QuantizeGrid? grid;
}

/// Split: at the playhead, in the middle, or into n parts on the left; by a
/// grid on the right. What was chosen, or null when it was put away (the
/// grid does it, as one undo step).
Future<PhoneSplit?> showPhoneSplitWindow(BuildContext context) {
  var parts = 2;
  return showPhoneNoteWindow<PhoneSplit>(
    context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final l = L10n.of(context);
            Widget choice(String key, String label, PhoneSplit result) => OutlinedButton(
              key: ValueKey(key),
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => Navigator.of(context).pop(result),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            );
            return PhoneSheet.small(
              key: const ValueKey('split-window'),
              title: l.gridSplit,
              top: kPhoneNoteWindowTop,
              leftFlex: 3,
              rightFlex: 2,
              left: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      choice('split-playhead', l.gridAtPlayhead, const PhoneSplit(PhoneSplitKind.playhead)),
                      choice('split-middle', l.gridAtMiddle, const PhoneSplit(PhoneSplitKind.middle)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        l.gridSplitParts(parts),
                        maxLines: 1,
                        style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t2),
                      ),
                      Expanded(
                        child: Slider(
                          key: const ValueKey('chop-parts'),
                          min: 2,
                          max: 16,
                          divisions: 14,
                          value: parts.toDouble(),
                          onChanged: (v) => setSheet(() => parts = v.round()),
                        ),
                      ),
                      choice('chop-parts-apply', l.gridChop, PhoneSplit(PhoneSplitKind.parts, parts: parts)),
                    ],
                  ),
                ],
              ),
              right: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in const [
                    QuantizeGrid.quarter,
                    QuantizeGrid.eighth,
                    QuantizeGrid.sixteenth,
                    QuantizeGrid.thirtySecond,
                  ])
                    choice('chop-grid-${g.name}', g.label, PhoneSplit(PhoneSplitKind.grid, grid: g)),
                ],
              ),
            );
          },
        ),
  );
}
