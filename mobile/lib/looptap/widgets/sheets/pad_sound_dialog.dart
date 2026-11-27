// ui-010 C (the desktop sample pad screen): the "pad sound" window. The
// built-in sounds (all fifteen), in three columns; a click plays the sound
// and gives it to the pad at once, and the window stays open so several can
// be tried. "My sounds" (recorded sounds on a pad) is 05d: its tab is dimmed.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart';
import 'lt_modal.dart';

/// The built-in sounds a pad can have, in the window's order: the kit first,
/// then the percussion.
const List<String> kPadSoundKinds = [
  'kick',
  'snare',
  'hihat',
  'crash',
  'ride',
  'rimshot',
  'clap',
  'shaker',
  'tambourine',
  'cowbell',
  'maracas',
  'claves',
  'woodhi',
  'woodlo',
  'triangle',
];

/// [keyLabel]: the pad's play key ("A"). [current]: its sound. [others]: the
/// sounds the other pads have (not offered: two pads with one sound would be
/// one row). [onPick] gives the pad that sound (the caller plays it).
/// True = "remove this pad" was pressed.
Future<bool> showPadSoundDialog(
  BuildContext context, {
  required String keyLabel,
  required String current,
  required Set<String> others,
  required bool canRemove,
  required ValueChanged<String> onPick,
}) async {
  final remove = await showLtModal<bool>(
    context,
    width: 460,
    child: _PadSoundDialog(
      keyLabel: keyLabel,
      current: current,
      others: others,
      canRemove: canRemove,
      onPick: onPick,
    ),
  );
  return remove ?? false;
}

class _PadSoundDialog extends StatefulWidget {
  const _PadSoundDialog({
    required this.keyLabel,
    required this.current,
    required this.others,
    required this.canRemove,
    required this.onPick,
  });
  final String keyLabel, current;
  final Set<String> others;
  final bool canRemove;
  final ValueChanged<String> onPick;

  @override
  State<_PadSoundDialog> createState() => _PadSoundDialogState();
}

class _PadSoundDialogState extends State<_PadSoundDialog> {
  late String _current = widget.current;

  Widget _tab(String text, {required bool on, String? note}) => Opacity(
    opacity: on ? 1 : .45,
    child: Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? LT.lime : Colors.transparent,
        borderRadius: BorderRadius.circular(LTRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: LTType.inter(
              size: 12,
              weight: FontWeight.w800,
              color: on ? LT.bg : LT.t1,
            ),
          ),
          if (note != null) ...[
            const SizedBox(width: 6),
            Text(note, style: LTType.inter(size: 10, color: LT.t2)),
          ],
        ],
      ),
    ),
  );

  Widget _sound(L10n l, String kind) {
    final spec = kDrumSpecs[kind]!;
    final on = kind == _current;
    final taken = widget.others.contains(kind);
    final body = Semantics(
      button: true,
      selected: on,
      enabled: !taken,
      child: GestureDetector(
        key: ValueKey('pad-sound-$kind'),
        behavior: HitTestBehavior.opaque,
        onTap:
            taken
                ? null
                : () {
                  widget.onPick(kind);
                  setState(() => _current = kind);
                },
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: on ? LT.amber : LT.surface2,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? LT.amber : LT.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  spec.short,
                  style: LTType.inter(
                    size: 11,
                    weight: FontWeight.w800,
                    color: on ? LT.bg : spec.color,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  drumLabel(l, kind),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(
                    size: 13,
                    weight: on ? FontWeight.w800 : FontWeight.w500,
                    color: on ? LT.bg : LT.t1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!taken) return body;
    return Tooltip(
      message: l.padSoundUsed,
      child: Opacity(opacity: .35, child: body),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      key: const ValueKey('pad-sound-dialog'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.padSoundTitle(widget.keyLabel),
                key: const ValueKey('pad-sound-title'),
                style: LTType.inter(
                  size: 15,
                  weight: FontWeight.w800,
                  color: LT.t1,
                ),
              ),
            ),
            IconBtn(
              key: const ValueKey('pad-sound-close'),
              icon: LtIcons.close,
              size: 28,
              tooltip: l.close,
              onTap: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          // longer words or a larger text size: scaled down, never cut
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tab(l.padSoundBasic, on: true),
                  KeyedSubtree(
                    key: const ValueKey('pad-sound-mine'),
                    child: _tab(
                      l.padSoundMine,
                      on: false,
                      note: l.padSoundSoon,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var row = 0; row < kPadSoundKinds.length; row += 3) ...[
          if (row > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (var i = row; i < row + 3; i++) ...[
                if (i > row) const SizedBox(width: 6),
                Expanded(
                  child:
                      i < kPadSoundKinds.length
                          ? _sound(l, kPadSoundKinds[i])
                          : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('pad-remove'),
            onPressed:
                widget.canRemove ? () => Navigator.of(context).pop(true) : null,
            style: TextButton.styleFrom(
              foregroundColor: LT.danger,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Ms(LtIcons.delete, size: 16, color: LT.danger),
            label: Text(l.padRemove),
          ),
        ),
      ],
    );
  }
}
