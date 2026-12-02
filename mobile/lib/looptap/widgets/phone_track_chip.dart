// ui-020 B (docs/specs/ui/ui-020-phone-editor-skeleton.md "B. 편집 보기"): the
// phone edit view has no track list, so the tool row starts with the track
// chip (icon, name, up/down arrows, in the track's colour). A press opens the
// list of every track (icon, name, instrument; a check on the current one)
// with "Add track" at the end. Next to the chip, the section being edited
// (its name, e.g. "A"); with more than one section a press opens the list of
// sections.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';

/// One row of the track list.
class PhoneTrackEntry {
  const PhoneTrackEntry({
    required this.id,
    required this.name,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final String id, name;

  /// The instrument ("Piano 1", "Standard"); blank on a vocal track.
  final String detail;
  final IconData icon;
  final Color color;
}

const _addValue = '\u0000add';

ShapeBorder get _menuShape => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(LTRadius.control),
  side: const BorderSide(color: LT.border),
);

/// Where a menu opens under [context]'s box (left edges level).
RelativeRect _under(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset(0, box.size.height + 2), ancestor: overlay);
  return RelativeRect.fromLTRB(
    at.dx,
    at.dy,
    overlay.size.width - at.dx - box.size.width,
    0,
  );
}

class PhoneTrackChip extends StatelessWidget {
  const PhoneTrackChip({
    super.key,
    required this.tracks,
    required this.activeId,
    required this.onPick,
    required this.onAdd,
    this.height = 40,
  });

  /// Every track, in track-list order.
  final List<PhoneTrackEntry> tracks;
  final String activeId;
  final ValueChanged<String> onPick;

  /// "Add track" at the end of the list (null = not offered: song preview).
  final VoidCallback? onAdd;

  /// The press area's height (the tool row's).
  final double height;

  Future<void> _open(BuildContext context) async {
    final l = L10n.of(context);
    final picked = await showMenu<String>(
      context: context,
      position: _under(context),
      color: LT.surface,
      shape: _menuShape,
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
      items: [
        for (final t in tracks)
          PopupMenuItem<String>(
            key: ValueKey('phone-track-item-${t.id}'),
            value: t.id,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: t.id == activeId ? t.color.withValues(alpha: .14) : null,
                borderRadius: BorderRadius.circular(LTRadius.chip),
              ),
              child: Row(
                children: [
                  Ms(t.icon, size: 18, color: t.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            t.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 14, weight: FontWeight.w700),
                          ),
                        ),
                        if (t.detail.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              t.detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LTType.inter(size: 12, color: LT.t3),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (t.id == activeId) ...[
                    const SizedBox(width: 8),
                    Ms(LtIcons.check, size: 18, color: t.color),
                  ],
                ],
              ),
            ),
          ),
        if (onAdd != null) ...[
          const PopupMenuDivider(height: 9),
          PopupMenuItem<String>(
            key: const ValueKey('phone-track-add'),
            value: _addValue,
            height: 44,
            child: Row(
              children: [
                const Ms(LtIcons.add, size: 18, color: LT.t2),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    l.addTrackTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.t2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
    if (picked == null) return;
    if (picked == _addValue) {
      onAdd?.call();
    } else {
      onPick(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = tracks.where((t) => t.id == activeId).firstOrNull ?? tracks.firstOrNull;
    if (active == null) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: active.name,
      excludeSemantics: true,
      child: Builder(
        builder:
            (context) => GestureDetector(
              key: const ValueKey('phone-track-chip'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(context),
              child: SizedBox(
                height: height,
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 32, minWidth: 44, maxWidth: 190),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: active.color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(LTRadius.pill),
                      border: Border.all(color: active.color.withValues(alpha: .6)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Ms(active.icon, size: 16, color: active.color),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            active.name,
                            key: const ValueKey('phone-track-chip-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 13, weight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Ms(Symbols.unfold_more, size: 16, color: LT.t2),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// The section being edited, next to the track chip. One section: its name
/// only. More: a press opens the list of sections.
class PhoneSectionPick extends StatelessWidget {
  const PhoneSectionPick({
    super.key,
    required this.names,
    required this.details,
    required this.activeIdx,
    required this.onPick,
    this.height = 40,
  });

  /// Section names in song order, and what the list says after each
  /// ("2 bars").
  final List<String> names, details;
  final int activeIdx;

  /// Null = the section cannot be changed now (recording).
  final ValueChanged<int>? onPick;
  final double height;

  Future<void> _open(BuildContext context) async {
    final picked = await showMenu<int>(
      context: context,
      position: _under(context),
      color: LT.surface,
      shape: _menuShape,
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 300),
      items: [
        for (final (i, name) in names.indexed)
          PopupMenuItem<int>(
            key: ValueKey('phone-section-item-$i'),
            value: i,
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LTType.inter(
                            size: 14,
                            weight: FontWeight.w800,
                            color: i == activeIdx ? LT.lime : LT.t1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(details[i], maxLines: 1, style: LTType.inter(size: 12, color: LT.t3)),
                    ],
                  ),
                ),
                if (i == activeIdx) ...[
                  const SizedBox(width: 8),
                  const Ms(LtIcons.check, size: 18, color: LT.lime),
                ],
              ],
            ),
          ),
      ],
    );
    if (picked != null && picked != activeIdx) onPick?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    if (activeIdx < 0 || activeIdx >= names.length) return const SizedBox.shrink();
    final many = names.length > 1;
    final name = Text(
      names[activeIdx],
      key: const ValueKey('phone-section-name'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t2),
    );
    if (!many) {
      return SizedBox(
        height: height,
        child: Center(
          widthFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 80), child: name),
          ),
        ),
      );
    }
    final enabled = onPick != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: names[activeIdx],
      excludeSemantics: true,
      child: Builder(
        builder:
            (context) => GestureDetector(
              key: const ValueKey('phone-section-pick'),
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? () => _open(context) : null,
              child: Container(
                height: height,
                constraints: const BoxConstraints(minWidth: 44, maxWidth: 110),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: name),
                    Ms(Symbols.arrow_drop_down, size: 18, color: enabled ? LT.t2 : LT.t3),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}
