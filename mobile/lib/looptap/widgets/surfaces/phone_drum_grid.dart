// ui-022 part 2, B (PWO-03): the phone's drum grid (a drum track's and a
// sample pad's "grid" side). The whole width of the screen: a 30 px column of
// row codes, then the steps.
//
// - A cell is never narrower than 20 px by itself (a finger; two bars fit a
//   phone with a notch, where the grid has about 690 px): a section too long
//   for the screen scrolls sideways. Two fingers change the cell width, from
//   "the whole section on the screen" to 48 px.
// - A row is as tall as the room allows, 32 px at least; more rows than fit
//   scroll up and down.
// - The add tool: a tap turns a cell on (it sounds once) or off; a drag
//   moves the grid. The erase tool: a tap or a drag turns off the cells it
//   passes, the whole drag as one undo step.
//
// The grid keeps its own scroll offsets and draws what is in view: one
// pointer listener tells a tap from a drag from two fingers (a scroll view
// and a tap detector would fight over the same touches).
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/loop_models.dart';
import '../../music/theory.dart';
import '../../theme/tokens.dart';
import 'drum_surface.dart' show DrumSpec;

class PhoneDrumGrid extends StatefulWidget {
  const PhoneDrumGrid({
    super.key,
    required this.specs,
    required this.notes,
    required this.steps,
    required this.playStep,
    required this.onToggle,
    this.onEdit,
    this.erase = false,
    this.enabled = true,
    this.twoFinger = true,
  });

  /// The rows, top to bottom.
  final List<DrumSpec> specs;
  final List<DrumNote> notes;
  final int steps;
  final double playStep;

  /// A tap of the add tool: the editor turns the cell on (and sounds it) or
  /// off.
  final void Function(String kind, int step) onToggle;

  /// The erase tool's result (one undo step). False: refused.
  final bool Function(List<DrumNote> before, List<DrumNote> after)? onEdit;

  /// The erase tool is on (else: the add tool).
  final bool erase;
  final bool enabled;

  /// Two fingers change the cell width and move the grid.
  final bool twoFinger;

  static const labelWidth = 30.0, rulerHeight = 16.0;
  static const minFingerCell = 20.0, maxCell = 48.0, minRow = 32.0;

  @override
  State<PhoneDrumGrid> createState() => PhoneDrumGridState();
}

class PhoneDrumGridState extends State<PhoneDrumGrid> {
  /// The cell width the user chose with two fingers (null: the default).
  double? _cell;
  double _dx = 0, _dy = 0;
  Size _size = Size.zero;

  // the touch in progress
  int? _pointer, _pointer2;
  Offset? _downAt, _pos1, _pos2, _last;
  bool _moved = false;
  String? _mode; // 'pan' | 'erase' | 'pinch'
  List<DrumNote>? _eraseBase;
  Set<(String, int)> _erased = {};
  double _pinchDist0 = 0, _pinchCell0 = 0;
  Offset? _pinchFocal;
  bool _pinchZooming = false;
  static const _slop = 8.0, _pinchSlop = 16.0;

  double get _laneWidth => math.max(1, _size.width - PhoneDrumGrid.labelWidth);
  double get _laneHeight => math.max(1, _size.height - PhoneDrumGrid.rulerHeight);

  /// The cell width that shows the whole section.
  double get fitCell => _laneWidth / math.max(1, widget.steps);
  double get _minCell => math.min(fitCell, PhoneDrumGrid.minFingerCell);
  double get _maxCell => math.max(fitCell, PhoneDrumGrid.maxCell);

  /// The width of a step on the screen.
  double get cellWidth => (_cell ?? math.max(fitCell, PhoneDrumGrid.minFingerCell)).clamp(_minCell, _maxCell);

  /// The height of a row.
  double get rowHeight => math.max(PhoneDrumGrid.minRow, _laneHeight / math.max(1, widget.specs.length));

  double get _maxDx => math.max(0, cellWidth * widget.steps - _laneWidth);
  double get _maxDy => math.max(0, rowHeight * widget.specs.length - _laneHeight);

  /// How far the grid is scrolled (px).
  Offset get scroll => Offset(_dx.clamp(0, _maxDx), _dy.clamp(0, _maxDy));

  /// The middle of the cell of [kind] at [step], in this widget's own
  /// coordinates (it may be out of view).
  Offset cellCenter(String kind, int step) {
    final row = widget.specs.indexWhere((s) => s.kind == kind);
    final s = scroll;
    return Offset(
      PhoneDrumGrid.labelWidth + (step + .5) * cellWidth - s.dx,
      PhoneDrumGrid.rulerHeight + (row + .5) * rowHeight - s.dy,
    );
  }

  /// The cell under a point of this widget (null: the labels, the ruler,
  /// past the last step or row).
  (String, int)? _cellAt(Offset local) {
    final s = scroll;
    final x = local.dx - PhoneDrumGrid.labelWidth, y = local.dy - PhoneDrumGrid.rulerHeight;
    if (x < 0 || y < 0) return null;
    final step = ((x + s.dx) / cellWidth).floor();
    final row = ((y + s.dy) / rowHeight).floor();
    if (step < 0 || step >= widget.steps || row < 0 || row >= widget.specs.length) return null;
    return (widget.specs[row].kind, step);
  }

  bool _lit(String kind, int step) => widget.notes.any((n) => n.kind == kind && n.step == step);

  void _panBy(Offset d) {
    setState(() {
      _dx = (scroll.dx - d.dx).clamp(0, _maxDx);
      _dy = (scroll.dy - d.dy).clamp(0, _maxDy);
    });
  }

  // ── one finger ──
  void _down(PointerDownEvent e) {
    if (!widget.enabled) return;
    if (_pointer != null) {
      if (widget.twoFinger && _pointer2 == null && e.pointer != _pointer) _startPinch(e);
      return;
    }
    _pointer = e.pointer;
    _downAt = e.localPosition;
    _pos1 = e.localPosition;
    _last = e.localPosition;
    _moved = false;
    _mode = null;
  }

  void _move(PointerMoveEvent e) {
    if (_mode == 'pinch') {
      if (e.pointer == _pointer) {
        _pos1 = e.localPosition;
      } else if (e.pointer == _pointer2) {
        _pos2 = e.localPosition;
      } else {
        return;
      }
      _pinchMove();
      return;
    }
    if (e.pointer != _pointer) return;
    _pos1 = e.localPosition;
    final at = _downAt, last = _last;
    if (at == null || last == null) return;
    if (!_moved) {
      if ((e.localPosition - at).distance <= _slop) return;
      _moved = true;
      _mode = widget.erase ? 'erase' : 'pan';
      if (widget.erase) {
        _eraseBase = List.of(widget.notes);
        _erased = {};
        _eraseAlong(at, e.localPosition);
      }
    } else if (_mode == 'erase') {
      _eraseAlong(last, e.localPosition);
    }
    if (_mode == 'pan') _panBy(e.localPosition - last);
    _last = e.localPosition;
  }

  /// The lit cells between two points of a drag go out (shown at once; the
  /// editor gets them when the finger lifts).
  void _eraseAlong(Offset a, Offset b) {
    final n = math.max(1, ((b - a).distance / math.max(4, cellWidth / 3)).ceil());
    var changed = false;
    for (var i = 0; i <= n; i++) {
      final cell = _cellAt(Offset.lerp(a, b, i / n)!);
      if (cell != null && _lit(cell.$1, cell.$2) && _erased.add(cell)) changed = true;
    }
    if (changed) setState(() {});
  }

  void _up(PointerUpEvent e) {
    if (_mode == 'pinch') {
      if (e.pointer == _pointer || e.pointer == _pointer2) _endTouch();
      return;
    }
    if (e.pointer != _pointer) return;
    final at = _downAt;
    final mode = _mode, moved = _moved;
    final base = _eraseBase, erased = _erased;
    _endTouch();
    if (!moved && at != null) {
      final cell = _cellAt(at);
      if (cell == null) return;
      if (widget.erase) {
        // (a tap of the erase tool never turns a cell on)
        if (_lit(cell.$1, cell.$2)) widget.onToggle(cell.$1, cell.$2);
      } else {
        widget.onToggle(cell.$1, cell.$2);
      }
      return;
    }
    if (mode == 'erase' && base != null && erased.isNotEmpty) {
      widget.onEdit?.call(base, [
        for (final n in base)
          if (!erased.contains((n.kind, n.step))) n,
      ]);
    }
  }

  void _endTouch() {
    final hadDraft = _erased.isNotEmpty;
    _pointer = null;
    _pointer2 = null;
    _downAt = null;
    _pos1 = null;
    _pos2 = null;
    _last = null;
    _moved = false;
    _mode = null;
    _eraseBase = null;
    _erased = {};
    _pinchFocal = null;
    if (hadDraft && mounted) setState(() {});
  }

  // ── two fingers ──
  void _startPinch(PointerDownEvent e) {
    // what the first finger had started is given up (an erase in progress too)
    final first = _pos1 ?? e.localPosition;
    setState(() {
      _eraseBase = null;
      _erased = {};
      _moved = true;
      _mode = 'pinch';
    });
    _pointer2 = e.pointer;
    _pos2 = e.localPosition;
    _pinchDist0 = (first - e.localPosition).distance;
    _pinchCell0 = cellWidth;
    _pinchFocal = (first + e.localPosition) / 2;
    _pinchZooming = false;
  }

  void _pinchMove() {
    final a = _pos1, b = _pos2, last = _pinchFocal;
    if (a == null || b == null || last == null) return;
    final focal = (a + b) / 2;
    final dist = (a - b).distance;
    if (!_pinchZooming && (dist - _pinchDist0).abs() > _pinchSlop) {
      _pinchZooming = true;
      _pinchDist0 = dist;
      _pinchCell0 = cellWidth;
    }
    setState(() {
      if (_pinchZooming && _pinchDist0 > 0) {
        // the step between the fingers stays between them
        final x = focal.dx - PhoneDrumGrid.labelWidth;
        final step = (x + scroll.dx) / cellWidth;
        _cell = (_pinchCell0 * dist / _pinchDist0).clamp(_minCell, _maxCell);
        _dx = (step * cellWidth - x).clamp(0, _maxDx);
      }
      final d = focal - last;
      _dx = (scroll.dx - d.dx).clamp(0, _maxDx);
      _dy = (scroll.dy - d.dy).clamp(0, _maxDy);
    });
    _pinchFocal = focal;
  }

  @override
  void didUpdateWidget(PhoneDrumGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // (a touch does not outlive the notes it started on)
    if (_mode == 'erase' && !listEquals(oldWidget.notes, widget.notes)) _endTouch();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _size = Size(box.maxWidth, box.maxHeight);
      final lit = <(String, int)>{
        for (final n in widget.notes)
          if (!_erased.contains((n.kind, n.step))) (n.kind, n.step),
      };
      return Listener(
        key: const ValueKey('phone-drum-grid'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: (e) {
          if (e.pointer == _pointer || e.pointer == _pointer2) _endTouch();
        },
        child: ClipRect(
          child: CustomPaint(
            size: _size,
            painter: _PhoneDrumGridPainter(
              specs: widget.specs,
              lit: lit,
              steps: widget.steps,
              playStep: widget.playStep,
              cell: cellWidth,
              row: rowHeight,
              scroll: scroll,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
            ),
          ),
        ),
      );
    },
  );
}

class _PhoneDrumGridPainter extends CustomPainter {
  _PhoneDrumGridPainter({
    required this.specs,
    required this.lit,
    required this.steps,
    required this.playStep,
    required this.cell,
    required this.row,
    required this.scroll,
    required this.textScaler,
    required this.fontFamily,
  });

  final List<DrumSpec> specs;
  final Set<(String, int)> lit;
  final int steps;
  final double playStep, cell, row;
  final Offset scroll;
  final TextScaler textScaler;
  final String? fontFamily;

  static const _stepsPerBar = kBeatsPerBar * kStepsPerBeat;

  void _text(Canvas canvas, String text, Offset at, {required Color color, double size = 10, FontWeight weight = FontWeight.w700, bool centerY = false, double? maxWidth}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: fontFamily, fontSize: size, fontWeight: weight, color: color, height: 1)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
      ellipsis: '',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    tp.paint(canvas, centerY ? at - Offset(0, tp.height / 2) : at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const lw = PhoneDrumGrid.labelWidth, rh = PhoneDrumGrid.rulerHeight;
    final lane = Rect.fromLTRB(lw, rh, size.width, size.height);
    final first = (scroll.dx / cell).floor().clamp(0, steps);
    final last = ((scroll.dx + lane.width) / cell).ceil().clamp(0, steps);

    // the cells
    canvas.save();
    canvas.clipRect(lane);
    final off = Paint()..color = LT.surface2;
    final offBeat = Paint()..color = LT.surface3.withValues(alpha: .7);
    final gapX = cell >= 12 ? 1.0 : .5;
    for (var r = 0; r < specs.length; r++) {
      final top = rh + r * row - scroll.dy;
      if (top > size.height || top + row < rh) continue;
      final on = Paint()..color = specs[r].color;
      for (var s = first; s < last; s++) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(lw + s * cell - scroll.dx + gapX, top + 2, cell - gapX * 2, row - 4),
          Radius.circular(math.min(4, cell / 4)),
        );
        canvas.drawRRect(
          rect,
          lit.contains((specs[r].kind, s))
              ? on
              : s % kStepsPerBeat == 0
              ? offBeat
              : off,
        );
      }
    }
    // the bar lines and the playhead
    final bar = Paint()
      ..color = LT.borderStrong
      ..strokeWidth = 1;
    for (var s = (first ~/ _stepsPerBar) * _stepsPerBar; s <= last; s += _stepsPerBar) {
      if (s == 0) continue;
      final x = lw + s * cell - scroll.dx;
      canvas.drawLine(Offset(x, rh), Offset(x, size.height), bar);
    }
    final px = lw + playStep * cell - scroll.dx;
    if (playStep > 0 && px >= lw && px <= size.width) {
      canvas.drawLine(
        Offset(px, rh),
        Offset(px, size.height),
        Paint()
          ..color = LT.t1
          ..strokeWidth = 1.5,
      );
    }
    canvas.restore();

    // the ruler: bar numbers, and the beats when there is room
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(lw, 0, size.width, rh));
    final beatRoom = cell * kStepsPerBeat >= 34;
    for (var s = (first ~/ kStepsPerBeat) * kStepsPerBeat; s < last; s += kStepsPerBeat) {
      final barStart = s % _stepsPerBar == 0;
      if (!barStart && !beatRoom) continue;
      final barNo = s ~/ _stepsPerBar + 1, beat = s % _stepsPerBar ~/ kStepsPerBeat + 1;
      _text(
        canvas,
        barStart ? '$barNo' : '$barNo.$beat',
        Offset(lw + s * cell - scroll.dx + 3, 3),
        color: barStart ? LT.t1 : LT.t3,
        size: 9,
        weight: barStart ? FontWeight.w800 : FontWeight.w600,
      );
    }
    canvas.restore();

    // the row codes (they stay at the left edge)
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, rh, lw, size.height));
    for (var r = 0; r < specs.length; r++) {
      final mid = rh + (r + .5) * row - scroll.dy;
      _text(canvas, specs[r].short, Offset(2, mid), color: specs[r].color, size: 11, weight: FontWeight.w800, centerY: true, maxWidth: lw - 3);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhoneDrumGridPainter old) =>
      !setEquals(old.lit, lit) ||
      !listEquals(old.specs, specs) ||
      old.steps != steps ||
      old.playStep != playStep ||
      old.cell != cell ||
      old.row != row ||
      old.scroll != scroll ||
      old.textScaler != textScaler;
}
