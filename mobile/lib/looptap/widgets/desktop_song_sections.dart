// ui-008 B, C (docs/specs/ui/ui-008-arrange-view.md): the desktop arrange
// view's section controls.
//
// SongSectionBand: one chip per section over the whole-song timeline, as wide
// as the section (repeats included). Click = select, double-click = rename in
// place, right-click = the section menu, wheel = repeats; drag a chip to
// reorder (Esc cancels), drag the selected chip's right edge to change its
// length (1 / 2 / 4 / 8 / 16 bars).
//
// DesktopSectionTools: the 44 px row above the timeline. Name, bars, repeats,
// duplicate and delete of the selected section, and the timeline zoom.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';
import '../music/section_links.dart';
import '../music/timeline_view.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'arrangement.dart' show SongSpan;
import '../layout_mode.dart';
import 'section_bar.dart' show LinkBadge;
import 'touch_target.dart';

/// The section lengths the tools and the chip's handle offer.
const List<int> kSectionBarChoices = [1, 2, 4, 8, 16];

class SongSectionBand extends StatefulWidget {
  const SongSectionBand({
    super.key,
    required this.sections,
    required this.spans,
    required this.view,
    required this.activeIdx,
    required this.onSwitch,
    required this.onRename,
    required this.onMenu,
    required this.onRepeats,
    required this.onMove,
    required this.onBars,
    required this.renaming,
    this.locked = false,
  });

  final List<Section> sections;

  /// Every section instance in song order (song steps).
  final List<SongSpan> spans;

  /// The timeline's projection: the chips line up with the lanes under them.
  final TimelineView view;
  final int activeIdx;
  final ValueChanged<int> onSwitch;
  final void Function(int idx, String name) onRename;
  final ValueChanged<int> onMenu;
  final void Function(int idx, int repeats) onRepeats;

  /// A chip dropped: section [from] to position [to].
  final void Function(int from, int to) onMove;

  /// The selected chip's right edge dragged to [bars].
  final ValueChanged<int> onBars;

  /// The section being renamed in place (null = none). The tools' Name
  /// button and the section menu set it; the band clears it.
  final ValueNotifier<int?> renaming;

  /// Recording / counting in: nothing can be changed.
  final bool locked;

  /// (ui-029 B: 40 on a tablet: a chip is pressed, held and dragged with a
  /// finger.)
  static double get height => touchSize(28, 40);

  @override
  State<SongSectionBand> createState() => _SongSectionBandState();
}

class _SongSectionBandState extends State<SongSectionBand> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode(debugLabel: 'section name');
  int? _editing;

  // click / double-click, like the track rows: the first click selects at once
  Duration? _downAt, _clickAt;
  int? _clickIdx;

  // reorder drag
  int? _dragIdx;
  double _dragDx = 0;

  // length handle drag
  double _resizeDx = 0;
  int? _resizeBars;

  @override
  void initState() {
    super.initState();
    widget.renaming.addListener(_renameAsked);
    _nameFocus.addListener(_nameFocusChanged);
  }

  @override
  void didUpdateWidget(SongSectionBand old) {
    super.didUpdateWidget(old);
    if (old.renaming != widget.renaming) {
      old.renaming.removeListener(_renameAsked);
      widget.renaming.addListener(_renameAsked);
    }
  }

  @override
  void dispose() {
    widget.renaming.removeListener(_renameAsked);
    HardwareKeyboard.instance.removeHandler(_dragKey);
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  // ── rename in place ──
  void _renameAsked() {
    final i = widget.renaming.value;
    if (i == null || i == _editing) return;
    if (i < 0 || i >= widget.sections.length || widget.locked) {
      widget.renaming.value = null;
      return;
    }
    final name = widget.sections[i].name;
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection(baseOffset: 0, extentOffset: name.length),
    );
    setState(() => _editing = i);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing == i) _nameFocus.requestFocus();
    });
  }

  void _nameFocusChanged() {
    // a click elsewhere keeps what was typed
    if (!_nameFocus.hasFocus && _editing != null) _endRename(commit: true);
  }

  void _endRename({required bool commit}) {
    final i = _editing;
    if (i == null) return;
    final name = _name.text.trim();
    setState(() => _editing = null);
    widget.renaming.value = null;
    if (commit && name.isNotEmpty && i < widget.sections.length && name != widget.sections[i].name) {
      widget.onRename(i, name);
    }
  }

  // ── click / double-click ──
  void _click(int i) {
    final at = _downAt, last = _clickAt;
    final again = _clickIdx == i && at != null && last != null && at - last <= kDoubleTapTimeout;
    if (again) {
      _clickAt = null;
      _clickIdx = null;
      if (!widget.locked) widget.renaming.value = i;
      return;
    }
    _clickAt = at;
    _clickIdx = i;
    if (i != widget.activeIdx) widget.onSwitch(i);
  }

  // ── geometry ──
  /// Each section's first step and its length with repeats (song steps).
  List<(int start, int steps)> get _extents {
    final out = List<(int, int)>.filled(widget.sections.length, (0, 0));
    for (final s in widget.spans) {
      if (s.index >= out.length) continue;
      final (start, steps) = out[s.index];
      out[s.index] = (s.repeat == 0 ? s.start : start, steps + s.steps);
    }
    return out;
  }

  Rect _rect(int i, double width, List<(int, int)> extents) {
    final (start, steps) = extents[i];
    final left = widget.view.fraction(start) * width;
    return Rect.fromLTWH(left, 0, steps / widget.view.length * width, SongSectionBand.height);
  }

  // ── reorder drag ──
  static const double _dragSlop = 6;

  bool _dragKey(KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape && _dragIdx != null) {
      _endDrag(drop: false);
      return true;
    }
    return false;
  }

  void _startDrag(int i) {
    if (widget.locked || _editing != null) return;
    HardwareKeyboard.instance.addHandler(_dragKey);
    setState(() {
      _dragIdx = i;
      _dragDx = 0;
    });
  }

  /// Where the dragged chip would land: its position among the other chips.
  int _slot(int from, double width, List<(int, int)> extents) {
    final centre = _rect(from, width, extents).center.dx + _dragDx;
    var slot = 0;
    for (var j = 0; j < extents.length; j++) {
      if (j != from && _rect(j, width, extents).center.dx < centre) slot++;
    }
    return slot;
  }

  void _endDrag({required bool drop, double? width}) {
    final from = _dragIdx;
    if (from == null) return;
    HardwareKeyboard.instance.removeHandler(_dragKey);
    final moved = _dragDx.abs() > _dragSlop;
    final to = width == null ? from : _slot(from, width, _extents);
    setState(() {
      _dragIdx = null;
      _dragDx = 0;
    });
    if (!drop) return;
    if (!moved) {
      _click(from); // a press that barely moved is a click
    } else if (to != from) {
      widget.onMove(from, to);
    }
  }

  // ── length handle ──
  int _barsFor(double width) {
    final i = widget.activeIdx;
    final s = widget.sections[i];
    final rect = _rect(i, width, _extents);
    final steps = (rect.width + _resizeDx) / width * widget.view.length / s.repeats;
    final bars = steps / 16;
    var best = kSectionBarChoices.first;
    for (final b in kSectionBarChoices) {
      if ((b - bars).abs() < (best - bars).abs()) best = b;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final groups = linkGroupNumbers(widget.sections);
    return SizedBox(
      key: const ValueKey('song-section-band'),
      height: SongSectionBand.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final width = c.maxWidth;
          final extents = _extents;
          final drag = _dragIdx;
          final dragging = drag != null && _dragDx.abs() > _dragSlop;
          double? dropX;
          if (dragging) {
            final slot = _slot(drag, width, extents);
            if (slot != drag) {
              // the line sits where the chip would start
              final others = [for (var j = 0; j < extents.length; j++) if (j != drag) j];
              dropX = slot >= others.length ? _rect(others.last, width, extents).right : _rect(others[slot], width, extents).left;
            }
          }
          return ClipRect(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < widget.sections.length; i++)
                  if (i != drag || !dragging) _positioned(l, i, width, extents, groups, 0, false),
                if (dropX != null)
                  Positioned(
                    key: const ValueKey('section-drop-line'),
                    left: dropX.clamp(1.0, width - 1) - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: LT.lime),
                  ),
                if (dragging) _positioned(l, drag, width, extents, groups, _dragDx, true),
                if (_editing == null && !widget.locked && widget.activeIdx < widget.sections.length) _handle(l, width, extents),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _positioned(L10n l, int i, double width, List<(int, int)> extents, Map<String, int> groups, double dx, bool lifted) {
    final r = _rect(i, width, extents);
    return Positioned(
      // keyed: the chip being dragged moves to the top of the stack and must
      // stay the same element, or its drag would end with the old one
      key: ValueKey('section-chip-${widget.sections[i].id}'),
      left: r.left + 1 + dx,
      width: (r.width - 2).clamp(0.0, double.infinity),
      top: 0,
      bottom: 0,
      child: _chip(l, i, r.width - 2, groups, lifted, width),
    );
  }

  Widget _chip(L10n l, int i, double chipWidth, Map<String, int> groups, bool lifted, double bandWidth) {
    final s = widget.sections[i];
    final on = i == widget.activeIdx;
    final fg = on ? LT.bg : LT.t1, sub = on ? LT.bg.withValues(alpha: .75) : LT.t2;
    final bars = on && _resizeBars != null ? _resizeBars! : s.bars;
    final detail = '${l.sectionChipBars(bars)}${s.repeats > 1 ? ' ×${s.repeats}' : ''}';
    // (a lifted chip keeps its gestures: it is the one being dragged)
    final editing = _editing == i;
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: on ? LT.lime : LT.surface2,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: on ? LT.lime : LT.border),
        boxShadow: lifted ? [BoxShadow(color: LT.bg.withValues(alpha: .6), blurRadius: 10, offset: const Offset(0, 4))] : null,
      ),
      child: Row(
        children: [
          if (groups[s.linkId] != null && chipWidth > 56) ...[
            LinkBadge(key: ValueKey('section-link-${s.id}'), group: groups[s.linkId]!),
            const SizedBox(width: 4),
          ],
          if (editing)
            Expanded(
              child: CallbackShortcuts(
                bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _endRename(commit: false)},
                child: TextField(
                  key: const ValueKey('section-rename-field'),
                  controller: _name,
                  focusNode: _nameFocus,
                  maxLines: 1,
                  cursorColor: fg,
                  onSubmitted: (_) => _endRename(commit: true),
                  style: LTType.inter(size: 12, weight: FontWeight.w800, color: fg),
                  decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                ),
              ),
            )
          else ...[
            // name and length on the left; the grip at the chip's right end
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12, weight: FontWeight.w800, color: fg, height: 1),
                    ),
                  ),
                  if (chipWidth > 96) ...[
                    const SizedBox(width: 6),
                    Text(
                      detail,
                      key: ValueKey('section-repeats-${s.id}'),
                      maxLines: 1,
                      style: LTType.inter(size: 11, color: sub, height: 1),
                    ),
                  ],
                ],
              ),
            ),
            if (on && chipWidth > 72) ...[
              Ms(Icons.drag_indicator, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
          ],
        ],
      ),
    );
    if (editing) return body;
    return Tooltip(
      message: '${s.name} · $detail\n${l.sectionDragHint}',
      waitDuration: const Duration(milliseconds: 700),
      child: Focus(
        onKeyEvent: (node, e) {
          if (e is! KeyDownEvent) return KeyEventResult.ignored;
          final k = e.logicalKey;
          if (k == LogicalKeyboardKey.f2 && !widget.locked) {
            widget.renaming.value = i;
          } else if (k == LogicalKeyboardKey.contextMenu || (k == LogicalKeyboardKey.f10 && HardwareKeyboard.instance.isShiftPressed)) {
            widget.onMenu(i);
          } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
            widget.onSwitch(i);
          } else {
            return KeyEventResult.ignored;
          }
          return KeyEventResult.handled;
        },
        child: Builder(
          builder: (context) {
            final focused = Focus.of(context).hasPrimaryFocus;
            return Semantics(
              button: true,
              selected: on,
              label: '${s.name}, $detail',
              child: Listener(
                onPointerDown: (e) => _downAt = e.timeStamp,
                onPointerSignal: (e) {
                  // plain wheel on a chip = its repeats, as before; Ctrl / Shift
                  // + wheel belong to the timeline's zoom and scroll
                  final keys = HardwareKeyboard.instance;
                  if (e is! PointerScrollEvent || e.scrollDelta.dy == 0 || widget.locked) return;
                  if (keys.isControlPressed || keys.isMetaPressed || keys.isShiftPressed) return;
                  widget.onRepeats(i, s.repeats + (e.scrollDelta.dy < 0 ? 1 : -1));
                },
                child: GestureDetector(
                  // the same per-section key the other section bars use
                  key: ValueKey(s.id),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _click(i),
                  onSecondaryTap: () => widget.onMenu(i),
                  // (ui-029 C: a tablet has no right click)
                  onLongPress: LayoutMode.touch ? () => widget.onMenu(i) : null,
                  onHorizontalDragStart: (_) => _startDrag(i),
                  onHorizontalDragUpdate: (d) {
                    if (_dragIdx == i) setState(() => _dragDx += d.delta.dx);
                  },
                  onHorizontalDragEnd: (_) => _endDrag(drop: true, width: bandWidth),
                  onHorizontalDragCancel: () => _endDrag(drop: false),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: focused ? Border.all(color: LT.t1, width: 1.5) : null,
                    ),
                    child: body,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// The selected chip's right edge: drag to 1 / 2 / 4 / 8 / 16 bars.
  Widget _handle(L10n l, double width, List<(int, int)> extents) {
    final r = _rect(widget.activeIdx, width, extents);
    return Positioned(
      // (ui-029 B: 28 wide for a finger, still ending 1 past the chip)
      left: r.right - (touchSize(10, 28) - 1),
      width: touchSize(10, 28),
      top: 0,
      bottom: 0,
      child: Tooltip(
        message: l.sectionResizeHint,
        waitDuration: const Duration(milliseconds: 700),
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: GestureDetector(
            key: const ValueKey('section-resize'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => setState(() {
              _resizeDx = 0;
              _resizeBars = widget.sections[widget.activeIdx].bars;
            }),
            onHorizontalDragUpdate: (d) => setState(() {
              _resizeDx += d.delta.dx;
              _resizeBars = _barsFor(width);
            }),
            onHorizontalDragEnd: (_) {
              final bars = _resizeBars;
              setState(() => _resizeBars = null);
              if (bars != null && bars != widget.sections[widget.activeIdx].bars) widget.onBars(bars);
            },
            onHorizontalDragCancel: () => setState(() => _resizeBars = null),
          ),
        ),
      ),
    );
  }
}

/// The timeline's zoom as the tools row shows it.
class TimelineZoom {
  const TimelineZoom({required this.label, required this.zoomOut, required this.zoomIn, required this.fit});
  final String label;

  /// Null at the limit.
  final VoidCallback? zoomOut, zoomIn;
  final VoidCallback fit;
}

class DesktopSectionTools extends StatelessWidget {
  const DesktopSectionTools({
    super.key,
    required this.name,
    required this.bars,
    required this.repeats,
    required this.canDelete,
    required this.onRename,
    required this.onBars,
    required this.onRepeats,
    required this.onDuplicate,
    required this.onDelete,
    required this.zoom,
    this.locked = false,
    this.linkedNotice,
  });

  /// "Edits apply to n linked sections" while the selected section is
  /// linked (null = not linked).
  final String? linkedNotice;

  /// The selected section.
  final String name;
  final int bars, repeats;

  /// False for the song's only section.
  final bool canDelete;
  final VoidCallback onRename, onDuplicate, onDelete;
  final ValueChanged<int> onBars, onRepeats;
  final TimelineZoom zoom;

  /// Recording / counting in.
  final bool locked;

  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget label(String text) => Text(text, maxLines: 1, style: LTType.inter(size: 12, color: LT.t2));
    Widget pill({required Widget child}) => Container(
      height: 32,
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.pill),
        border: Border.all(color: LT.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    Widget action(String key, IconData icon, String text, VoidCallback? onTap, {Color? color, String? tooltip}) => TouchTarget(width: 0, child: Tooltip(
      message: tooltip ?? text,
      child: TextButton.icon(
        key: ValueKey(key),
        onPressed: locked ? null : onTap,
        icon: Ms(icon, size: 15, color: onTap == null || locked ? LT.t3 : color ?? LT.t1),
        label: Text(text, maxLines: 1),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: color ?? LT.t1,
          disabledForegroundColor: LT.t3,
          backgroundColor: LT.surface2,
          textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
          shape: const StadiumBorder(side: BorderSide(color: LT.border)),
        ),
      ),
    ));
    Widget step(String key, IconData icon, String tooltip, VoidCallback? onTap) => TouchTarget(child: Tooltip(
      message: tooltip,
      child: InkResponse(
        key: ValueKey(key),
        radius: 18,
        onTap: locked ? null : onTap,
        child: SizedBox(
          width: 36,
          height: 32,
          child: Center(child: Ms(icon, size: 16, color: onTap == null || locked ? LT.t3 : LT.t1)),
        ),
      ),
    ));
    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            l.sectionToolTitle(name),
            key: const ValueKey('section-tool-title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
          ),
        ),
        const SizedBox(width: 8),
        action('section-tool-rename', Icons.edit_outlined, l.sectionToolRename, onRename, tooltip: l.sectionToolRenameTip),
        const SizedBox(width: 12),
        pill(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final b in kSectionBarChoices)
                TouchTarget(width: 0, child: Tooltip(
                  message: l.sectionChipBars(b),
                  child: Semantics(
                    selected: b == bars,
                    child: InkWell(
                      key: ValueKey('section-tool-bars-$b'),
                      onTap: locked || b == bars ? null : () => onBars(b),
                      child: Container(
                        constraints: BoxConstraints(minWidth: touchSize(30, 40)),
                        height: 32,
                        margin: const EdgeInsets.all(2),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: b == bars ? LT.lime : null,
                          borderRadius: BorderRadius.circular(LTRadius.pill),
                        ),
                        child: Text(
                          '$b',
                          style: LTType.mono(size: 12, weight: FontWeight.w700, color: b == bars ? LT.bg : LT.t2),
                        ),
                      ),
                    ),
                  ),
                )),
            ],
          ),
        ),
        const SizedBox(width: 6),
        label(l.sectionToolBars),
        const SizedBox(width: 12),
        label(l.sectionToolRepeat),
        const SizedBox(width: 6),
        pill(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              step('section-tool-repeat-minus', Icons.remove, l.sectionToolRepeatLess, repeats > 1 ? () => onRepeats(repeats - 1) : null),
              SizedBox(
                width: 20,
                child: Text(
                  '$repeats',
                  key: const ValueKey('section-tool-repeats'),
                  textAlign: TextAlign.center,
                  style: LTType.mono(size: 12, weight: FontWeight.w700, color: LT.t1),
                ),
              ),
              step('section-tool-repeat-plus', Icons.add, l.sectionToolRepeatMore, repeats < 8 ? () => onRepeats(repeats + 1) : null),
            ],
          ),
        ),
        const SizedBox(width: 12),
        action('section-tool-duplicate', Icons.copy_outlined, l.sectionToolDuplicate, onDuplicate, tooltip: l.sectionToolDuplicateTip),
        const SizedBox(width: 8),
        action(
          'section-tool-delete',
          Icons.delete_outline,
          l.sectionToolDelete,
          canDelete ? onDelete : null,
          color: LT.danger,
          tooltip: canDelete ? l.sectionToolDeleteTip : l.sectionToolDeleteOnly,
        ),
        if (linkedNotice != null) ...[
          const SizedBox(width: 12),
          Text(
            linkedNotice!,
            key: const ValueKey('section-link-notice'),
            maxLines: 1,
            style: LTType.inter(size: 11, color: LT.t3),
          ),
        ],
      ],
    );
    return SizedBox(
      key: const ValueKey('section-tools'),
      height: height,
      child: Row(
        children: [
          // narrow windows: the tools scroll sideways, the zoom stays put
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(height: height, child: Align(alignment: Alignment.centerLeft, child: tools)),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: l.timelineZoomOut,
            child: IconButton(
              key: const ValueKey('timeline-zoom-out'),
              constraints: BoxConstraints.tightFor(width: touchSize(36), height: touchSize(36)),
              padding: EdgeInsets.zero,
              onPressed: zoom.zoomOut,
              icon: const Icon(Icons.remove, size: 16),
            ),
          ),
          Tooltip(
            message: LayoutMode.touch ? l.timelineZoomFitTouch : l.timelineZoomFit,
            child: GestureDetector(
              key: const ValueKey('timeline-zoom-label'),
              behavior: HitTestBehavior.opaque,
              onDoubleTap: zoom.fit,
              child: SizedBox(
                width: 46,
                height: touchSize(36),
                child: Center(child: Text(zoom.label, style: LTType.mono(size: 12, color: LT.t2))),
              ),
            ),
          ),
          Tooltip(
            message: l.timelineZoomIn,
            child: IconButton(
              key: const ValueKey('timeline-zoom-in'),
              constraints: BoxConstraints.tightFor(width: touchSize(36), height: touchSize(36)),
              padding: EdgeInsets.zero,
              onPressed: zoom.zoomIn,
              icon: const Icon(Icons.add, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}
