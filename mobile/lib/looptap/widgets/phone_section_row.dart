// ui-020 C (docs/specs/ui/ui-020-phone-editor-skeleton.md "C. 편곡 보기"): the
// phone arrange view's section row (38 px). Section chips (name + bar count),
// a "+" chip, and — after a press on a section — that section's tools at the
// right of the chips: name, bar count (1 · 2 · 4 · 8 · 16), repeat (− n +),
// duplicate, delete. The repeat and delete buttons that sat inside the chips
// are gone.
//
// One row that scrolls sideways when it does not fit. The tools show their
// words while there is room and their icons alone when there is not (a long
// press says the name). Long-press a chip and drag to reorder; long-press and
// let go in place opens the section menu, as before.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';
import '../music/section_links.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'section_bar.dart' show LinkBadge;

class PhoneSectionRow extends StatefulWidget {
  const PhoneSectionRow({
    super.key,
    required this.sections,
    required this.activeIdx,
    required this.toolsOpen,
    required this.onTap,
    required this.onAdd,
    required this.onMove,
    required this.onMenu,
    required this.onRename,
    required this.onBars,
    required this.onRepeats,
    required this.onDuplicate,
    required this.onDelete,
    this.locked = false,
  });

  final List<Section> sections;
  final int activeIdx;

  /// The active section's tools are out.
  final bool toolsOpen;

  /// Recording, counting in or the whole-song preview: nothing changes.
  final bool locked;

  /// A press on chip [i] (the editor switches section and shows / hides the
  /// tools).
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;
  final void Function(int from, int to) onMove;

  /// A chip held and let go in place: the section menu.
  final ValueChanged<int> onMenu;
  final VoidCallback onRename, onDuplicate, onDelete;
  final ValueChanged<int> onBars, onRepeats;

  static const double height = 38;
  static const _barChoices = [1, 2, 4, 8, 16];

  @override
  State<PhoneSectionRow> createState() => _PhoneSectionRowState();
}

class _PhoneSectionRowState extends State<PhoneSectionRow> {
  final _scroll = ScrollController();
  int? _dragFrom;

  @override
  void didUpdateWidget(PhoneSectionRow old) {
    super.didUpdateWidget(old);
    // the tools just came out: bring them into view when the row is wider
    // than the screen
    if (widget.toolsOpen && (!old.toolsOpen || widget.activeIdx != old.activeIdx)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        if (end > 0) {
          _scroll.animateTo(end, duration: LTMotion.pop, curve: Curves.easeOut);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static TextStyle _nameStyle(Color ink) =>
      LTType.inter(size: 12, weight: FontWeight.w800, color: ink, height: 1.2);
  static TextStyle _detailStyle(Color ink) =>
      LTType.inter(size: 10, weight: FontWeight.w600, color: ink, height: 1.2);
  static TextStyle _toolStyle(Color ink) =>
      LTType.inter(size: 12, weight: FontWeight.w700, color: ink, height: 1.2);

  TextStyle _base = const TextStyle();

  /// [text]'s width as a Text draws it (the inherited letter spacing counts).
  double _width(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _base.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() + 2;
  }

  String _detail(L10n l, Section s) =>
      '${l.sectionChipBars(s.bars)}${s.repeats > 1 ? ' ×${s.repeats}' : ''}';

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    _base = DefaultTextStyle.of(context).style;
    final sections = widget.sections;
    final groups = linkGroupNumbers(sections);
    final active =
        widget.activeIdx >= 0 && widget.activeIdx < sections.length
            ? sections[widget.activeIdx]
            : null;
    final chipHeight = math.max(30.0, scaler.scale(12) * 1.2 + 14);
    final rowHeight = math.max(PhoneSectionRow.height, chipHeight + 6);

    // ── widths (to choose words or icons, and whether the hint fits) ──
    var chipsWidth = 44.0 + 6; // the "+" chip
    for (final s in sections) {
      chipsWidth +=
          6 +
          math.max(
            44.0,
            _width(s.name, _nameStyle(LT.t1), scaler) +
                5 +
                _width(_detail(l, s), _detailStyle(LT.t3), scaler) +
                22 +
                (s.linkId == null ? 0 : 22),
          );
    }
    double wordTool(String text) => math.max(44.0, _width(text, _toolStyle(LT.t1), scaler) + 18 + 5 + 22);
    final repeatLabel = _width(l.sectionToolRepeat, _toolStyle(LT.t2), scaler);
    final repeatCount = math.max(20.0, _width('${active?.repeats ?? 1}', _toolStyle(LT.t1), scaler));
    final barsWidth = PhoneSectionRow._barChoices.length * 44.0 + 6;
    final toolsWords =
        13 + // the divider and its gaps
        wordTool(l.sectionToolRename) +
        6 +
        barsWidth +
        6 +
        (10 + repeatLabel + 44 + repeatCount + 44) +
        6 +
        wordTool(l.sectionToolDuplicate) +
        6 +
        44;
    final hint = l.phoneSectionHint;
    final hintStyle = LTType.inter(size: 11, color: LT.t3, height: 1.2);

    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth - 24;
        final words = chipsWidth + toolsWords <= room;
        final showHint =
            !widget.toolsOpen &&
            !widget.locked &&
            chipsWidth + 16 + _width(hint, hintStyle, scaler) <= room;
        final list = ReorderableListView.builder(
          key: const ValueKey('phone-section-list'),
          scrollController: _scroll,
          scrollDirection: Axis.horizontal,
          buildDefaultDragHandles: false,
          itemCount: sections.length,
          footer: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 6),
              _addChip(l, rowHeight, chipHeight),
              if (widget.toolsOpen && active != null) _tools(l, active, rowHeight, chipHeight, words: words, repeatCount: repeatCount),
            ],
          ),
          proxyDecorator:
              (child, index, animation) => Material(type: MaterialType.transparency, child: child),
          onReorderStart: (i) => _dragFrom = i,
          onReorderItem: widget.locked ? (_, _) {} : widget.onMove,
          onReorderEnd: (at) {
            // held and let go in place (the drop index is before the
            // removal: from or from + 1): the section menu
            final from = _dragFrom;
            _dragFrom = null;
            if (from == null || (at != from && at != from + 1)) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onMenu(from);
            });
          },
          itemBuilder:
              (context, i) => Padding(
                // by id, so a chip follows its section across a reorder
                key: ValueKey(sections[i].id),
                padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                child: ReorderableDelayedDragStartListener(
                  index: i,
                  enabled: !widget.locked,
                  child: _chip(l, i, groups[sections[i].linkId], rowHeight, chipHeight),
                ),
              ),
        );
        return Container(
          key: const ValueKey('phone-section-row'),
          height: rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: list),
              if (showHint)
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Text(
                    hint,
                    key: const ValueKey('phone-section-hint'),
                    maxLines: 1,
                    softWrap: false,
                    style: hintStyle,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(L10n l, int i, int? linkGroup, double rowHeight, double chipHeight) {
    final s = widget.sections[i];
    final on = i == widget.activeIdx;
    return Semantics(
      button: true,
      selected: on,
      label: '${s.name} ${_detail(l, s)}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('phone-section-chip-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onTap(i),
        child: SizedBox(
          height: rowHeight,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: chipHeight,
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: on ? LT.lime : LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: on ? LT.lime : LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (linkGroup != null) ...[
                    LinkBadge(key: ValueKey('section-link-${s.id}'), group: linkGroup),
                    const SizedBox(width: 4),
                  ],
                  Text(s.name, maxLines: 1, softWrap: false, style: _nameStyle(on ? LT.bg : LT.t1)),
                  const SizedBox(width: 5),
                  Text(
                    _detail(l, s),
                    maxLines: 1,
                    softWrap: false,
                    style: _detailStyle(on ? LT.bg.withValues(alpha: .7) : LT.t3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _addChip(L10n l, double rowHeight, double chipHeight) => Tooltip(
    message: l.phoneSectionAdd,
    child: Semantics(
      button: true,
      enabled: !widget.locked,
      label: l.phoneSectionAdd,
      child: GestureDetector(
        key: const ValueKey('phone-section-add'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.locked ? null : widget.onAdd,
        child: SizedBox(
          width: 44,
          height: rowHeight,
          child: Center(
            child: Container(
              width: 36,
              height: chipHeight,
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Center(child: Ms(LtIcons.add, size: 16, color: widget.locked ? LT.t3 : LT.t1)),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _tools(
    L10n l,
    Section s,
    double rowHeight,
    double chipHeight, {
    required bool words,
    required double repeatCount,
  }) {
    final locked = widget.locked;
    final canDelete = widget.sections.length > 1;
    BoxDecoration pill({Color? fill}) => BoxDecoration(
      color: fill ?? LT.surface2,
      borderRadius: BorderRadius.circular(LTRadius.pill),
      border: Border.all(color: LT.border),
    );

    Widget action(String key, IconData icon, String text, String tip, VoidCallback? onTap, {Color? color, bool iconOnly = false}) {
      final ink = onTap == null ? LT.t3 : color ?? LT.t1;
      final bare = iconOnly || !words;
      return Tooltip(
        message: tip,
        child: Semantics(
          button: true,
          enabled: onTap != null,
          label: text,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: rowHeight,
              child: Center(
                widthFactor: 1,
                child: Container(
                  height: chipHeight,
                  constraints: const BoxConstraints(minWidth: 44),
                  padding: EdgeInsets.symmetric(horizontal: bare ? 0 : 10),
                  decoration: pill(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Ms(icon, size: 16, color: ink),
                      if (!bare) ...[
                        const SizedBox(width: 5),
                        Text(text, maxLines: 1, softWrap: false, style: _toolStyle(ink)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget step(String key, IconData icon, String tip, VoidCallback? onTap) => Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tip,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: rowHeight,
            child: Center(child: Ms(icon, size: 16, color: onTap == null ? LT.t3 : LT.t1)),
          ),
        ),
      ),
    );

    final bars = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: Center(child: Container(height: chipHeight, decoration: pill()))),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 3),
            for (final b in PhoneSectionRow._barChoices)
              Tooltip(
                message: l.sectionChipBars(b),
                child: Semantics(
                  button: true,
                  selected: s.bars == b,
                  enabled: !locked,
                  label: l.sectionChipBars(b),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('phone-section-bars-$b'),
                    behavior: HitTestBehavior.opaque,
                    onTap: locked || s.bars == b ? null : () => widget.onBars(b),
                    child: SizedBox(
                      width: 44,
                      height: rowHeight,
                      child: Center(
                        child: Container(
                          width: 38,
                          height: chipHeight - 6,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: s.bars == b ? LT.lime : Colors.transparent,
                            borderRadius: BorderRadius.circular(LTRadius.pill),
                          ),
                          child: Text(
                            '$b',
                            maxLines: 1,
                            softWrap: false,
                            style: _toolStyle(s.bars == b ? LT.bg : (locked ? LT.t3 : LT.t2)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 3),
          ],
        ),
      ],
    );

    final repeat = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: Center(child: Container(height: chipHeight, decoration: pill()))),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (words)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(l.sectionToolRepeat, maxLines: 1, softWrap: false, style: _toolStyle(LT.t2)),
              ),
            step(
              'phone-section-repeat-less',
              LtIcons.remove,
              l.sectionToolRepeatLess,
              locked || s.repeats <= 1 ? null : () => widget.onRepeats(s.repeats - 1),
            ),
            SizedBox(
              width: words ? repeatCount : repeatCount + 8,
              child: Text(
                words ? '${s.repeats}' : '×${s.repeats}',
                key: const ValueKey('phone-section-repeats'),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: _toolStyle(LT.t1),
              ),
            ),
            step(
              'phone-section-repeat-more',
              LtIcons.add,
              l.sectionToolRepeatMore,
              locked || s.repeats >= 8 ? null : () => widget.onRepeats(s.repeats + 1),
            ),
          ],
        ),
      ],
    );

    return Row(
      key: const ValueKey('phone-section-tools'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 1,
          height: chipHeight - 8,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          color: LT.border,
        ),
        action('phone-section-rename', LtIcons.edit, l.sectionToolRename, l.sectionToolRenameTip, locked ? null : widget.onRename),
        const SizedBox(width: 6),
        bars,
        const SizedBox(width: 6),
        repeat,
        const SizedBox(width: 6),
        action('phone-section-duplicate', LtIcons.copy, l.sectionToolDuplicate, l.sectionToolDuplicateTip, locked ? null : widget.onDuplicate),
        const SizedBox(width: 6),
        action(
          'phone-section-delete',
          LtIcons.delete,
          l.sectionToolDelete,
          canDelete ? l.sectionToolDeleteTip : l.sectionToolDeleteOnly,
          locked || !canDelete ? null : widget.onDelete,
          color: LT.danger,
          iconOnly: true,
        ),
      ],
    );
  }
}
