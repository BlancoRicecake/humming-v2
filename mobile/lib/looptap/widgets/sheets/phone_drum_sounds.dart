// ui-022 part 2, C (PWO-03): the phone's "drum sounds" window. The sounds a
// drum track can have as rows (the desktop's list: its "+ sound" popover),
// ticked when they are rows now. A tap turns a sound on or off at once; the
// window stays open. A sound of the track from outside the kit (an old song,
// a MIDI file) is listed so that it can go.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart';
import 'lt_modal.dart';

/// [rows]: the track's rows now (asked again after every change).
/// [onKinds]: the rows the track should have (already in row order); it may
/// ask before it takes a row with notes away.
Future<void> showPhoneDrumSounds(
  BuildContext context, {
  required List<String> Function() rows,
  required Future<void> Function(List<String> next) onKinds,
}) => showLtModal<void>(context, width: 640, child: _PhoneDrumSounds(rows: rows, onKinds: onKinds));

class _PhoneDrumSounds extends StatefulWidget {
  const _PhoneDrumSounds({required this.rows, required this.onKinds});
  final List<String> Function() rows;
  final Future<void> Function(List<String> next) onKinds;

  @override
  State<_PhoneDrumSounds> createState() => _PhoneDrumSoundsState();
}

class _PhoneDrumSoundsState extends State<_PhoneDrumSounds> {
  bool _busy = false;

  Future<void> _toggle(String kind) async {
    if (_busy) return;
    final rows = widget.rows();
    final next = rows.contains(kind) ? (List.of(rows)..remove(kind)) : [...rows, kind];
    _busy = true;
    try {
      await widget.onKinds(drumRowsSorted(next));
    } finally {
      _busy = false;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final rows = widget.rows();
    Widget tile(String kind) {
      final on = rows.contains(kind);
      final spec = kDrumSpecs[kind] ?? drumSpecsFor([kind]).single;
      // never fewer than one row, never more than eight
      final can = on ? rows.length > 1 : rows.length < kDrumRowsMax;
      return Opacity(
        opacity: can ? 1 : .4,
        child: MergeSemantics(
          child: Semantics(
            checked: on,
            enabled: can,
            child: GestureDetector(
              key: ValueKey('phone-drum-sound-$kind'),
              behavior: HitTestBehavior.opaque,
              onTap: can ? () => _toggle(kind) : null,
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: on ? spec.color.withValues(alpha: .12) : LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.control),
                  border: Border.all(color: on ? spec.color.withValues(alpha: .7) : LT.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: on ? spec.color : null,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: on ? spec.color : LT.borderStrong, width: 1.5),
                      ),
                      child: on ? const Ms(LtIcons.check, size: 16, color: LT.bg) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            spec.short,
                            maxLines: 1,
                            style: LTType.inter(size: 13, weight: FontWeight.w800, color: spec.color),
                          ),
                          Text(
                            drumLabel(l, kind),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 11, color: LT.t2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final kinds = [
      ...kDrumKitKinds,
      // rows from outside the kit: they can go, not come back
      for (final kind in rows)
        if (!kDrumKitKinds.contains(kind)) kind,
    ];
    return Column(
      key: const ValueKey('phone-drum-sounds-window'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // (the title and the count take what the close button leaves)
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      l.drumSoundsTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${rows.length} / $kDrumRowsMax',
                    key: const ValueKey('phone-drum-sounds-count'),
                    style: LTType.mono(size: 12, color: LT.t2),
                  ),
                ],
              ),
            ),
            IconBtn(
              key: const ValueKey('phone-drum-sounds-close'),
              icon: LtIcons.close,
              size: 32,
              tooltip: l.close,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            // four to a row (three when the window is narrow)
            final columns = box.maxWidth >= 520 ? 4 : 3;
            const gap = 8.0;
            final width = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final kind in kinds) SizedBox(width: width, child: tile(kind))],
            );
          },
        ),
      ],
    );
  }
}
