// LoopTap — Melody Grid (precise step sequencer). README §5.
// Tap places a note; drag lengthens it; notes merge only when their spans
// actually overlap. Existing notes audition in Draw mode; Eraser removes cells.
// Rows = fixed chromatic pitches (high -> low); cols = steps.
//
// Layout (docs/specs/grid-usability.md): a sticky time ruler above the notes,
// a piano-key gutter left of them (same vertical scroll as the rows), and an
// optional horizontal zoom. Every x(step) / y(row) goes through
// [PitchGridAxis] — the painter, ruler, playhead, hit tests, StepGrid's
// selection math and the velocity lane share it.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HapticFeedback, HardwareKeyboard;

import '../../../l10n/generated/app_localizations.dart';
import 'package:flutter/gestures.dart'
    show
        PointerDeviceKind,
        PointerScrollEvent,
        PointerSignalEvent,
        VelocityTracker,
        kPrimaryButton,
        kSecondaryButton;

import '../../models/loop_models.dart';
import '../../music/guitar_articulation.dart' show articulationMark;
import '../../music/guitar_stroke.dart' show strokeMark;
import '../../music/theory.dart';
import '../../music/timeline_view.dart';
import '../../state/loop_prefs.dart';
import '../../layout_mode.dart';
import '../../theme/tokens.dart';

const int _kStepsPerBar = kBeatsPerBar * kStepsPerBeat;

/// The one coordinate system of the piano roll. [size] is the note lane's
/// content size (the full scrollable height, the visible width); [view] is the
/// visible time range (zoom/pan). Song steps never change with the view.
class PitchGridAxis {
  PitchGridAxis({
    required this.steps,
    required this.rows,
    required this.size,
    TimelineView? view,
  }) : view = view ?? TimelineView(0, math.max(1, steps).toDouble());
  final int steps, rows;
  final Size size;
  final TimelineView view;

  /// Rail (▲/▼ pitch-window affordance) + piano keys + gap before the lane.
  static const double railWidth = 13, keysWidth = 40, gap = 4;

  /// ui-009 H (desktop): the piano-style keys are wider, and the rows are
  /// 20 px (the phone: 24) so 1280x720 shows 15 rows under six tracks.
  static const double pianoKeysWidth = 54, pianoRowHeight = 20, rowHeightMin = 24;
  static double gutterWidth({
    required bool rail,
    bool piano = false,
    double? keys,
  }) =>
      (rail ? railWidth : 0) +
      (keys ?? (piano ? pianoKeysWidth : keysWidth)) +
      gap;

  /// Sticky time ruler height above the lane.
  static const double rulerHeight = 22;

  /// The vertical scroll rail's column, right of the lane (2026-11-02);
  /// always reserved so the lane's x axis is the same with or without it.
  static const double scrollRailWidth = 14;

  double get pxPerStep => size.width / view.length;
  double get rowHeight => rows <= 0 ? 0 : size.height / rows;
  double x(num step) => (step - view.start) * pxPerStep;
  double stepAt(double x) => view.start + x / pxPerStep;
  int cellAt(double x) =>
      stepAt(x).floor().clamp(0, math.max(0, steps - 1)).toInt();
  double y(int row) => row * rowHeight;
  int rowAt(double y) =>
      (y / rowHeight).floor().clamp(0, math.max(0, rows - 1)).toInt();
}

/// ui-021 B (phone): the roll's sizes where they are not the defaults. A
/// finger needs taller rows (35 px: eight of them on a landscape phone under
/// the top bar and the tool row), the key column is 52 + 4 = 56 px, the
/// ruler 16 px with no zoom buttons in its corner (two fingers and the
/// "more" menu zoom).
@immutable
class PitchGridLook {
  const PitchGridLook({
    this.rowHeight = 35,
    this.rulerHeight = 16,
    this.keysWidth = 52,
    this.zoomButtons = false,
  });
  final double rowHeight, rulerHeight, keysWidth;
  final bool zoomButtons;

  @override
  bool operator ==(Object other) =>
      other is PitchGridLook &&
      other.rowHeight == rowHeight &&
      other.rulerHeight == rulerHeight &&
      other.keysWidth == keysWidth &&
      other.zoomButtons == zoomButtons;

  @override
  int get hashCode => Object.hash(rowHeight, rulerHeight, keysWidth, zoomButtons);
}

/// Horizontal zoom / pan of the grid (UI state, not song data). Shared by
/// the grid, its ruler and the velocity lane.
class PitchGridView extends ChangeNotifier {
  PitchGridView(this._steps);
  int _steps;
  double _zoom = 1, _start = 0;

  /// Steps the view may pan past the end (2026-11-02: the phone's note
  /// panel floats over the roll's right side; this lets a note under it
  /// slide out to the panel's left edge). 0 = the usual clamp.
  double _tail = 0;
  double get tail => _tail;
  set tail(double v) {
    final t = math.max(0.0, v);
    if (t == _tail) return;
    _tail = t;
    _start = _start.clamp(0.0, _maxStart).toDouble();
    notifyListeners();
  }

  double get _maxStart => math.max(0.0, _steps - length + _tail);
  int get steps => _steps;
  double get zoom => _zoom;
  double get maxZoom => math.max(1.0, _steps / 4);
  double get length => _steps / _zoom;
  TimelineView get view => TimelineView(_start, _start + length);

  set steps(int value) {
    if (value == _steps || value <= 0) return;
    _steps = value;
    _zoom = 1;
    _start = 0;
    notifyListeners();
  }

  /// Zoom keeping [anchor] (a step) under the same screen fraction.
  void setZoom(double zoom, {double? anchor}) {
    final z = zoom.clamp(1.0, maxZoom).toDouble();
    if (z == _zoom) return;
    final a = anchor ?? (_start + length / 2);
    final f = length == 0 ? 0.5 : (a - _start) / length;
    _zoom = z;
    _start = (a - f * length).clamp(0.0, _maxStart).toDouble();
    notifyListeners();
  }

  void panTo(double start) {
    final s = start.clamp(0.0, _maxStart).toDouble();
    if (s == _start) return;
    _start = s;
    notifyListeners();
  }

  void panBy(double steps) => panTo(_start + steps);

  void fit() {
    if (_zoom == 1 && _start == 0) return;
    _zoom = 1;
    _start = 0;
    notifyListeners();
  }
}

/// ui-001 stage 3: lets the desktop minimap follow (and pan) the piano
/// roll's [PitchGridView] without owning it. The [StepGrid] that creates a
/// view owns and disposes it; it attaches the view after mounting and
/// detaches it before disposing. Only the attached view can detach, so a new
/// grid (track / section switch) that attached first is never cleared by the
/// old grid's later dispose, and no disposed view is ever handed out.
class PitchGridViewLink extends ChangeNotifier {
  PitchGridView? _view;
  bool _disposed = false, _pending = false;

  /// The roll's live view (null: no piano roll on screen).
  PitchGridView? get view => _view;

  void attach(PitchGridView view) {
    if (identical(_view, view)) return;
    _view?.removeListener(_changed);
    _view = view..addListener(_changed);
    _changed();
  }

  void detach(PitchGridView view) {
    if (!identical(_view, view)) return;
    view.removeListener(_changed);
    _view = null;
    _changed();
  }

  // Attach / detach (and a steps change in didUpdateWidget) run while the
  // tree builds or finalizes, where listeners must not rebuild: their
  // notification waits for the end of that frame.
  void _changed() {
    if (_disposed) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase != SchedulerPhase.persistentCallbacks &&
        phase != SchedulerPhase.midFrameMicrotasks) {
      notifyListeners();
      return;
    }
    if (_pending) return;
    _pending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _view?.removeListener(_changed);
    _view = null;
    super.dispose();
  }
}

/// ui-001 stage 5 (desktop piano roll): the song's key on the lane. Rows
/// outside it get [LT.laneOutOfKey], the root row a 6 % lime tint, and rows
/// in the key their note name at the left edge. Null = the phone look.
class PitchKeyHighlight {
  const PitchKeyHighlight({required this.pitchClasses, required this.root});

  /// Pitch classes (0 = C) in the key.
  final Set<int> pitchClasses;

  /// The key's root pitch class.
  final int root;

  @override
  bool operator ==(Object other) =>
      other is PitchKeyHighlight &&
      other.root == root &&
      setEquals(other.pitchClasses, pitchClasses);

  @override
  int get hashCode => Object.hash(root, Object.hashAllUnordered(pitchClasses));
}

/// A one-shot request to show [notes] (QA 2026-10-30: a hum conversion that
/// landed outside the viewport looked like an empty grid). Handled once per
/// [serial]: if none of the notes is on screen the roll scrolls to their
/// rows (and pans to them, keeping the zoom); notes already visible leave the
/// view alone.
class GridReveal {
  const GridReveal(this.serial, this.notes);
  final int serial;
  final List<PitchNote> notes;
}

class _Draft {
  _Draft(this.row, this.rung, this.a, this.b);
  final int row;
  final Rung rung;
  final int a;
  final int b; // immutable: a drag replaces the draft so shouldRepaint sees it
}

class GridPointer {
  const GridPointer(
    this.rung,
    this.row,
    this.position,
    this.local,
    this.size, [
    this.axis,
  ]);
  final Rung rung;
  final int row;

  /// Absolute (fractional) song step under the pointer.
  final double position;

  /// Lane-content coordinates ([axis] maps them).
  final Offset local;
  final Size size;
  final PitchGridAxis? axis;

  /// Pixels per step on screen.
  double unitFor(int steps) => axis?.pxPerStep ?? size.width / steps;
}

class PitchGridSurface extends StatefulWidget {
  const PitchGridSurface({
    super.key,
    required this.ladder,
    required this.notes,
    required this.onPlace,
    required this.onErase,
    required this.playStep,
    required this.accent,
    required this.steps,
    required this.bars,
    this.windowOffset = 0,
    this.maxOffset = 0,
    this.onWindowChanged,
    this.onGestureStart,
    this.onGestureMove,
    this.onGestureEnd,
    this.onGestureCancel,
    this.claimGesture,
    this.onSecondaryDown,
    this.cursorAt,
    this.onLongPressGesture,
    this.panEmpty = false,
    this.onEmptyTap,
    this.onNoteTap,
    this.twoFinger = false,
    this.acceptPointer,
    this.bottomInset = 0,
    this.longPressDelay = const Duration(milliseconds: 400),
    this.selected = const {},
    this.marquee,
    this.focusMidi,
    this.eraseMode = false,
    this.onPreview,
    this.strokeMarks = false,
    this.stringMarks = false,
    this.warnNotes = const {},
    this.view,
    this.keyHighlight,
    this.reveal,
    this.scrollRail = true,
    this.pianoKeys = false,
    this.look,
  });

  /// ui-021 B (phone): other sizes than the defaults.
  final PitchGridLook? look;

  /// Phone / tablet (2026-11-02): the vertical scroll rail takes its own
  /// [PitchGridAxis.scrollRailWidth] column right of the lane. The desktop
  /// edit view passes false: the overlay scrollbar it had before (the full
  /// lane width, wheel scrolling), see artifacts/windows-edit-restore-20261110.
  final bool scrollRail;

  /// ui-009 H (desktop): keys drawn like a piano's (dark white keys that
  /// reach into the rows of the black keys beside them, short neon black
  /// keys, a name on both), 54 px wide, 20 px rows.
  final bool pianoKeys;

  final List<Rung> ladder;
  final List<PitchNote> notes;
  final void Function(Rung rung, int a, int b) onPlace;
  final void Function(Rung rung, int step) onErase;
  final double playStep;
  final Color accent;
  final int steps;
  final int bars;

  /// Current pitch-window offset (shared with the pads) and its max, plus a
  /// callback to move it — dragging the piano keys vertically scrolls the range.
  final int windowOffset;
  final int maxOffset;
  final ValueChanged<int>? onWindowChanged;
  final ValueChanged<GridPointer>? onGestureStart, onGestureMove;
  final VoidCallback? onGestureEnd, onGestureCancel;

  /// Phone editing (2026-11-02): with [claimGesture], only a press it
  /// claims (a note, or anything while notes are selected) goes to
  /// [onGestureStart]…; the others draw. A drawing press held still for
  /// 400 ms is handed over instead through [onLongPressGesture] (then its
  /// moves / release go to [onGestureMove] / [onGestureEnd]).
  final bool Function(GridPointer)? claimGesture;

  /// ui-009 F.2 (desktop): a right-button press on the lane, with where it
  /// landed. Null: right clicks do nothing (as before).
  final ValueChanged<GridPointer>? onSecondaryDown;

  /// ui-009 F.5 (desktop): the mouse cursor for a point of the lane (the
  /// left-right arrows over a note's length handle). Null: the usual cursor.
  final MouseCursor Function(GridPointer)? cursorAt;
  final ValueChanged<GridPointer>? onLongPressGesture;

  /// Phone (2026-11-02): an unclaimed press on empty space MOVES the roll
  /// (sideways and up / down) instead of drawing; a tap there goes to
  /// [onEmptyTap]; held still for [longPressDelay] it is handed over through
  /// [onLongPressGesture] (an area selection).
  final bool panEmpty;
  final ValueChanged<GridPointer>? onEmptyTap;

  /// ui-021 C (phone, the erase tool): with [panEmpty], a press on a note
  /// is like one on empty space (a drag moves the roll) and a tap on it
  /// comes here.
  final ValueChanged<GridPointer>? onNoteTap;

  /// ui-021 C (phone): a second finger on the lane starts a two-finger
  /// gesture: spreading / squeezing zooms sideways, moving both moves the
  /// roll. What the first finger had started is given up
  /// ([onGestureCancel]); nothing is added or picked by either finger.
  final bool twoFinger;

  /// ui-029 D: asked at every press on the lane, before anything else: is
  /// this kind of pointer (a finger, a mouse) the one the rules given now
  /// are for? false: the press does nothing (the owner changes its rules
  /// for the next one).
  final bool Function(PointerDeviceKind kind)? acceptPointer;

  /// ui-021 D (phone): this much of the roll's bottom is under something
  /// that floats over it (the row for the picked notes). The roll keeps its
  /// size; a note revealed ([reveal]) under that strip comes up just above
  /// it, and the last rows can be scrolled clear of it.
  final double bottomInset;
  final Duration longPressDelay;
  final Set<PitchNote> selected;
  final Rect? marquee;
  final int? focusMidi;
  final bool eraseMode;

  /// Audition only (piano-key clicks and existing notes): never places notes.
  final ValueChanged<Rung>? onPreview;

  /// gt-001: draw ↓/↑ on the first string of converted guitar stroke hits
  /// (guitar tracks only; other tracks keep the data but hide the mark).
  final bool strokeMarks;

  /// gt-002: draw each assigned note's string number (expanded guitar view).
  final bool stringMarks;

  /// gt-002: notes flagged without a string (amber outline + "!").
  final Set<PitchNote> warnNotes;

  /// Shared horizontal zoom/pan (StepGrid passes the one the velocity lane
  /// uses). Null = the surface keeps its own.
  final PitchGridView? view;

  /// ui-001 stage 5 (desktop): the key highlight on the lane (null = phone).
  final PitchKeyHighlight? keyHighlight;

  /// Show these notes once if they are off screen (see [GridReveal]).
  final GridReveal? reveal;

  @override
  State<PitchGridSurface> createState() => _PitchGridSurfaceState();
}

class _PitchGridSurfaceState extends State<PitchGridSurface>
    with TickerProviderStateMixin {
  final GlobalKey _laneKey = GlobalKey();
  final ScrollController _vertical = ScrollController();
  PitchGridView? _ownView;
  PitchGridView get _view =>
      widget.view ?? (_ownView ??= PitchGridView(widget.steps));
  _Draft? _draft;
  String? _mode; // 'paint' | 'erase'
  int? _pointer;

  /// This press goes to the gesture callbacks (not drawing).
  bool _routed = false;
  Timer? _longPress;
  Offset? _downAt;

  /// panEmpty: the last pointer position, and whether the press moved.
  Offset? _panLast;
  bool _panMoved = false;

  /// The moving press began on a note ([PitchGridSurface.onNoteTap]).
  bool _panOnNote = false;

  // ── twoFinger ──
  /// The second finger (the first is [_pointer]), and where both are.
  int? _pointer2;
  Offset? _pos1, _pos2;

  /// The fingers' distance and the zoom when zooming began, and the point
  /// between the fingers at the last move.
  double _pinchDist0 = 0, _pinchZoom0 = 1;
  Offset? _pinchFocal;

  /// The distance changed by more than [_pinchSlop]: the gesture zooms
  /// (before that, two fingers only move the roll).
  bool _pinchZooming = false;
  static const _pinchSlop = 16.0;

  void _startPinch(PointerDownEvent e) {
    // whatever the first finger was doing is given up
    _longPress?.cancel();
    _longPress = null;
    if (_routed) {
      _routed = false;
      widget.onGestureCancel?.call();
    }
    _pulse.stop();
    _stopFling();
    _panTracker = null;
    _pointer2 = e.pointer;
    _pos2 = e.position;
    final first = _pos1 ?? e.position;
    _pinchDist0 = (first - e.position).distance;
    _pinchZoom0 = _view.zoom;
    _pinchFocal = (first + e.position) / 2;
    _pinchZooming = false;
    setState(() {
      _draft = null;
      _mode = 'pinch';
    });
  }

  void _pinchMove() {
    final a = _pos1, b = _pos2, last = _pinchFocal;
    if (a == null || b == null || last == null) return;
    final focal = (a + b) / 2;
    final dist = (a - b).distance;
    if (!_pinchZooming && (dist - _pinchDist0).abs() > _pinchSlop) {
      // from here on (no jump by the slop)
      _pinchZooming = true;
      _pinchDist0 = dist;
      _pinchZoom0 = _view.zoom;
    }
    if (_pinchZooming && _pinchDist0 > 0) {
      // about the step between the fingers
      _view.setZoom(
        _pinchZoom0 * dist / _pinchDist0,
        anchor: _point(focal)?.position,
      );
    }
    _panByPixels(focal - last);
    _pinchFocal = focal;
  }

  /// A finger of the two left (or was taken away): the gesture is over. The
  /// finger that is still down does nothing more.
  void _endPinch() {
    _mode = null;
    _pointer = null;
    _pointer2 = null;
    _pos1 = null;
    _pos2 = null;
    _pinchFocal = null;
  }

  /// panEmpty (2026-11-02): a flick keeps the roll gliding, slowing down.
  VelocityTracker? _panTracker;
  Ticker? _flingTicker;
  Offset _flingVelocity = Offset.zero;
  Duration _flingLast = Duration.zero;

  /// Move the roll by a finger delta in pixels: sideways (time) and up / down.
  void _panByPixels(Offset d) {
    final box = _laneKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.size.width > 0 && d.dx != 0) {
      _view.panBy(-d.dx * _view.length / box.size.width);
    }
    if (_vertical.hasClients && d.dy != 0) {
      final pos = _vertical.position;
      _vertical.jumpTo((pos.pixels - d.dy).clamp(0.0, pos.maxScrollExtent));
    }
  }

  void _stopFling() {
    _flingTicker?.stop();
    _flingVelocity = Offset.zero;
  }

  void _startFling(Offset velocity) {
    if (velocity.distance < 120) return;
    _flingVelocity = velocity;
    _flingLast = Duration.zero;
    _flingTicker ??= createTicker((elapsed) {
      final dt = (elapsed - _flingLast).inMicroseconds / 1e6;
      _flingLast = elapsed;
      if (dt <= 0) return;
      _panByPixels(_flingVelocity * dt);
      // exponential friction: about a third of a second to halve the speed
      _flingVelocity *= math.exp(-3.2 * dt);
      if (_flingVelocity.distance < 20) _stopFling();
    });
    _flingTicker!
      ..stop()
      ..start();
  }

  bool _needsFocus = true, _firstFocus = true;

  /// ui-001 stage 5: the pitch at the viewport's centre when the rows change
  /// (in-key-only toggle, key change), kept at the centre afterwards.
  int? _keepMidi;

  /// A [GridReveal] received and not yet applied (applied after the layout,
  /// and after [_keepMidi], so it wins over the centre keeping).
  GridReveal? _pendingReveal;

  @override
  void didUpdateWidget(PitchGridSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ownView?.steps = widget.steps;
    if (oldWidget.focusMidi != widget.focusMidi) _needsFocus = true;
    final reveal = widget.reveal;
    if (reveal != null && reveal.serial != oldWidget.reveal?.serial) {
      _pendingReveal = reveal;
    }
    if (!listEquals(
      oldWidget.ladder.map((r) => r.midi).toList(),
      widget.ladder.map((r) => r.midi).toList(),
    )) {
      _pointer = null;
      _draft = null;
      _mode = null;
      _pulse.stop();
      final old = oldWidget.ladder.reversed.toList();
      if (_vertical.hasClients && old.isNotEmpty) {
        final pos = _vertical.position;
        final rowH = (pos.maxScrollExtent + pos.viewportDimension) / old.length;
        if (rowH > 0) {
          final row = ((pos.pixels + pos.viewportDimension / 2) / rowH)
              .floor()
              .clamp(0, old.length - 1);
          _keepMidi = old[row].midi;
        }
      }
    }
  }

  void _scheduleReveal(double height) {
    final reveal = _pendingReveal;
    if (reveal == null) return;
    _pendingReveal = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_vertical.hasClients || _rows.isEmpty) return;
      final rows = _rows;
      final rowH = height / rows.length;
      final pos = _vertical.position;
      final inset = widget.bottomInset.clamp(0.0, pos.viewportDimension / 2);
      final top = pos.pixels, bottom = top + pos.viewportDimension - inset;
      final v = _view.view;
      final shown = [
        for (final n in reveal.notes)
          if (rows.indexWhere((r) => r.midi == n.midi) case final i when i >= 0) (n, i),
      ];
      if (shown.isEmpty) return;
      bool inRows(int i) => (i + 1) * rowH > top && i * rowH < bottom;
      bool inTime(PitchNote n) => n.endSteps > v.start && n.startSteps < v.end;
      if (inset > 0) {
        // ui-021 D: a note under the floating row comes up just above it
        // (by as little as it takes; the others stay where they are)
        final covered = [
          for (final e in shown)
            if (inTime(e.$1) &&
                (e.$2 + 1) * rowH > bottom + .5 &&
                e.$2 * rowH < bottom + inset)
              e.$2,
        ];
        if (covered.isNotEmpty) {
          final lowest = covered.reduce(math.max);
          _vertical.jumpTo(
            (pos.pixels + (lowest + 1) * rowH - bottom).clamp(
              0.0,
              pos.maxScrollExtent,
            ),
          );
          return;
        }
      }
      if (shown.any((e) => inRows(e.$2) && inTime(e.$1))) return; // visible
      if (!shown.any((e) => inRows(e.$2))) {
        final lo = shown.map((e) => e.$2).reduce(math.min);
        final hi = shown.map((e) => e.$2).reduce(math.max);
        final centre = (lo + hi + 1) / 2 * rowH;
        _vertical.jumpTo(
          (centre - pos.viewportDimension / 2).clamp(0.0, pos.maxScrollExtent),
        );
      }
      if (!shown.any((e) => inTime(e.$1))) {
        // pan (same zoom) so the first note starts near the left edge
        final first = shown.map((e) => e.$1.startSteps).reduce(math.min);
        _view.panTo(first - v.length * .05);
      }
    });
  }

  void _scheduleKeep(double height) {
    final keep = _keepMidi;
    if (keep == null) return;
    _keepMidi = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_vertical.hasClients || _rows.isEmpty) return;
      var row = _rows.indexWhere((r) => r.midi <= keep);
      if (row < 0) row = _rows.length - 1;
      final rowH = height / _rows.length;
      final pos = _vertical.position;
      _vertical.jumpTo(
        (row * rowH + rowH / 2 - pos.viewportDimension / 2).clamp(
          0.0,
          pos.maxScrollExtent,
        ),
      );
    });
  }

  // piano-key vertical drag → pitch-window scroll accumulator.
  double _winAccum = 0;
  int _winOffset = 0;

  // gentle pulse for the active hold-drag preview ("release to place")
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void dispose() {
    _longPress?.cancel();
    _flingTicker?.dispose();
    _vertical.dispose();
    _pulse.dispose();
    _ownView?.dispose();
    super.dispose();
  }

  List<Rung> get _rows => widget.ladder.reversed.toList();

  PitchGridAxis _axis(Size size) => PitchGridAxis(
    steps: widget.steps,
    rows: _rows.length,
    size: size,
    view: _view.view,
  );

  PitchNote? _noteAt(int midi, int step) {
    for (final n in widget.notes) {
      if (n.midi == midi && n.overlapsCell(step)) return n;
    }
    return null;
  }

  ({int row, int step})? _hit(Offset global) {
    final box = _laneKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _rows.isEmpty || box.size.isEmpty) return null;
    final local = box.globalToLocal(global);
    final size = box.size;
    final axis = _axis(size);
    // clamp instead of rejecting so drags that slip past the edge still track
    return (
      row: axis.rowAt(local.dy.clamp(0, size.height - 0.01)),
      step: axis.cellAt(local.dx.clamp(0, size.width - 0.01)),
    );
  }

  MouseCursor _cursor = MouseCursor.defer;
  void _hover(PointerEvent e) {
    final point = _pointer == null ? _point(e.position) : null;
    if (point == null) return; // a press keeps the cursor it started with
    final next = widget.cursorAt?.call(point) ?? MouseCursor.defer;
    if (next != _cursor) setState(() => _cursor = next);
  }

  void _down(PointerDownEvent e) {
    if (_pointer == null && !(widget.acceptPointer?.call(e.kind) ?? true)) return;
    if (e.buttons == kSecondaryButton &&
        _pointer == null &&
        widget.onSecondaryDown != null) {
      final point = _point(e.position);
      if (point != null) widget.onSecondaryDown!(point);
      return;
    }
    if (e.buttons != kPrimaryButton) return;
    if (_pointer != null) {
      if (widget.twoFinger && _pointer2 == null && e.pointer != _pointer) {
        _startPinch(e);
      }
      return;
    }
    _stopFling(); // a touch catches a gliding roll
    _pointer = e.pointer;
    _pos1 = e.position;
    _routed = false;
    _longPress?.cancel();
    // (where the press began: a moving press and its tap need it also when
    // there is no long press to wait for)
    _downAt = e.position;
    if (widget.onGestureStart != null) {
      final point = _point(e.position);
      final claim = widget.claimGesture;
      if (claim == null || (point != null && claim(point))) {
        _routed = true;
        if (point != null) widget.onGestureStart!(point);
        return;
      }
    }
    final h = _hit(e.position);
    if (widget.onLongPressGesture != null) {
      _downAt = e.position;
      _longPress = Timer(widget.longPressDelay, () {
        final at = _downAt;
        if (!mounted || _pointer == null || at == null || _routed) return;
        final point = _point(at);
        if (point == null) return;
        _pulse.stop();
        setState(() {
          _draft = null;
          _mode = null;
        });
        _routed = true;
        if (LoopPrefs.instance.haptics.value) HapticFeedback.mediumImpact();
        widget.onLongPressGesture!(point);
      });
    }
    if (h == null) return;
    final rung = _rows[h.row];
    final existing = _noteAt(rung.midi, h.step);
    if (widget.panEmpty &&
        (existing == null || widget.onNoteTap != null) &&
        !widget.eraseMode) {
      _mode = 'pan';
      _panOnNote = existing != null;
      _panLast = e.position;
      _panMoved = false;
      _panTracker = VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.position);
      return;
    }
    if (LoopPrefs.instance.haptics.value) HapticFeedback.selectionClick();
    if (widget.eraseMode) {
      _mode = 'erase';
      if (existing != null) widget.onErase(rung, h.step);
    } else if (existing != null) {
      _mode = 'preview';
      widget.onPreview?.call(rung);
    } else {
      _mode = 'paint';
      _pulse.repeat(reverse: true);
      setState(() => _draft = _Draft(h.row, rung, h.step, h.step));
    }
  }

  void _move(PointerMoveEvent e) {
    if (_mode == 'pinch') {
      if (e.pointer == _pointer) {
        _pos1 = e.position;
      } else if (e.pointer == _pointer2) {
        _pos2 = e.position;
      } else {
        return;
      }
      _pinchMove();
      return;
    }
    if (e.pointer != _pointer) return;
    _pos1 = e.position;
    if (_routed) {
      final point = _point(e.position);
      if (point != null) widget.onGestureMove?.call(point);
      return;
    }
    if (_mode == 'pan') {
      final last = _panLast, at = _downAt;
      if (last == null) return;
      if (!_panMoved && at != null && (e.position - at).distance <= 8) return;
      _panMoved = true;
      _longPress?.cancel(); // a move, not a hold
      _longPress = null;
      _panTracker?.addPosition(e.timeStamp, e.position);
      _panByPixels(e.position - last);
      _panLast = e.position;
      return;
    }
    final at = _downAt;
    if (_longPress != null && at != null && (e.position - at).distance > 8) {
      _longPress?.cancel(); // a drag: keep drawing
      _longPress = null;
    }
    final h = _hit(e.position);
    if (h == null) return;
    if (_mode == 'erase') {
      final ex = _noteAt(_rows[h.row].midi, h.step);
      if (ex != null) widget.onErase(_rows[h.row], h.step);
      return;
    }
    if (_mode == 'paint' && _draft != null && h.row == _draft!.row) {
      final d = _draft!;
      setState(() => _draft = _Draft(d.row, d.rung, d.a, h.step));
    }
  }

  void _up(PointerUpEvent e) {
    if (_mode == 'pinch') {
      if (e.pointer == _pointer || e.pointer == _pointer2) _endPinch();
      return;
    }
    if (e.pointer != _pointer) return;
    _pointer = null;
    _longPress?.cancel();
    _longPress = null;
    if (_routed) {
      _routed = false;
      widget.onGestureEnd?.call();
      return;
    }
    if (_mode == 'pan') {
      _mode = null;
      final at = _downAt;
      if (!_panMoved && at != null) {
        final point = _point(at);
        if (point != null) {
          (_panOnNote ? widget.onNoteTap : widget.onEmptyTap)?.call(point);
        }
      } else if (_panMoved) {
        final v = _panTracker?.getVelocity().pixelsPerSecond;
        if (v != null) _startFling(v);
      }
      _panLast = null;
      _panTracker = null;
      return;
    }
    if (_mode == 'paint' && _draft != null) {
      widget.onPlace(_draft!.rung, _draft!.a, _draft!.b);
    }
    _pulse.stop();
    setState(() => _draft = null);
    _mode = null;
  }

  GridPointer? _point(Offset global) {
    final box = _laneKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _rows.isEmpty || box.size.isEmpty) return null;
    final raw = box.globalToLocal(global);
    final local = Offset(
      raw.dx.clamp(0, box.size.width),
      raw.dy.clamp(0, box.size.height - .001),
    );
    final axis = _axis(box.size);
    final row = axis.rowAt(local.dy);
    return GridPointer(
      _rows[row],
      row,
      axis.stepAt(local.dx),
      local,
      box.size,
      axis,
    );
  }

  void _cancelGesture() {
    if (_pointer == null) return;
    _pointer = null;
    _longPress?.cancel();
    _longPress = null;
    _routed = false;
    _pulse.stop();
    setState(() {
      _draft = null;
      _mode = null;
    });
    widget.onGestureCancel?.call();
  }

  void _signal(PointerSignalEvent event, double laneLeft, double laneWidth) {
    if (event is! PointerScrollEvent) return;
    final keys = HardwareKeyboard.instance;
    final zoom = keys.isControlPressed || keys.isMetaPressed;
    final pan = !zoom && (keys.isShiftPressed || event.scrollDelta.dx != 0);
    if (zoom || pan) {
      _cancelGesture();
      final view = _view;
      if (zoom) {
        // Ctrl/Cmd+wheel zooms around the pointer's step
        final f = ((event.localPosition.dx - laneLeft) / laneWidth).clamp(
          0.0,
          1.0,
        );
        final anchor = view.view.stepAt(f);
        final dy = event.scrollDelta.dy;
        if (dy != 0) view.setZoom(view.zoom * (dy < 0 ? 1.25 : 0.8), anchor: anchor);
      } else {
        final d =
            event.scrollDelta.dx != 0
                ? event.scrollDelta.dx
                : event.scrollDelta.dy;
        view.panBy(d / laneWidth * view.length);
      }
      return;
    }
    if (!_vertical.hasClients) return;
    _cancelGesture();
    _vertical.jumpTo(
      (_vertical.offset + event.scrollDelta.dy).clamp(
        0,
        _vertical.position.maxScrollExtent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rail = widget.onWindowChanged != null;
        final look = widget.look;
        final rulerH = look?.rulerHeight ?? PitchGridAxis.rulerHeight;
        final gutter = PitchGridAxis.gutterWidth(
          rail: rail,
          piano: widget.pianoKeys,
          keys: look?.keysWidth,
        );
        final laneWidth = math.max(1.0, constraints.maxWidth - gutter);
        return AnimatedBuilder(
          animation: _view,
          builder: (context, _) {
            final zoomed = _view.zoom > 1;
            final viewport = math.max(
              0.0,
              constraints.maxHeight -
                  rulerH -
                  (zoomed ? _kHBarHeight : 0),
            );
            // rows stay >= 24 px (usable touch targets); the desktop's
            // piano keys: 20 px (a mouse, and 15 rows at 1280x720)
            final height = math.max(
              viewport,
              widget.ladder.length *
                  (look?.rowHeight ??
                      (widget.pianoKeys
                          ? PitchGridAxis.pianoRowHeight
                          : PitchGridAxis.rowHeightMin)),
            );
            // the scroll rail takes its own column (never over the last steps)
            final railW =
                widget.scrollRail ? PitchGridAxis.scrollRailWidth : 0.0;
            final scroller = SingleChildScrollView(
              key: const ValueKey('pitch-grid-viewport'),
              controller: _vertical,
              physics: const NeverScrollableScrollPhysics(),
              // (room under the last rows, so that they clear what floats
              // over the roll's bottom)
              child: Padding(
                padding: EdgeInsets.only(bottom: widget.bottomInset),
                child: SizedBox(height: height, child: _content(rail)),
              ),
            );
            _scheduleFocus(height);
            _scheduleKeep(height);
            _scheduleReveal(height);
            return Column(
              children: [
                SizedBox(
                  height: rulerH,
                  child: Row(
                    children: [
                      SizedBox(
                        width: gutter,
                        // (the phone: no zoom buttons here)
                        child: look == null || look.zoomButtons ? _corner() : null,
                      ),
                      Expanded(
                        child: _GridRuler(
                          key: const ValueKey('pitch-grid-ruler'),
                          steps: widget.steps,
                          view: _view.view,
                          playStep: widget.playStep,
                          accent: widget.accent,
                          onFit: _view.fit,
                        ),
                      ),
                      if (railW > 0) SizedBox(width: railW),
                    ],
                  ),
                ),
                Expanded(
                  child: Listener(
                    onPointerSignal: (e) => _signal(e, gutter, laneWidth - railW),
                    // 2026-11-02: our own rail — Scrollbar refuses thumb drags
                    // under NeverScrollable physics; the thumb follows the
                    // finger 1:1 (the whole range in one stroke)
                    child:
                        widget.scrollRail
                            ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: scroller),
                                if (height > viewport)
                                  _ScrollRail(
                                    controller: _vertical,
                                    onDragStart: _stopFling,
                                  )
                                else
                                  SizedBox(width: railW),
                              ],
                            )
                            // desktop: the overlay scrollbar of the 11/01
                            // build (wheel scrolls; the lane keeps its width)
                            : Scrollbar(
                              controller: _vertical,
                              interactive: true,
                              thumbVisibility: height > viewport,
                              child: scroller,
                            ),
                  ),
                ),
                if (zoomed)
                  SizedBox(
                    height: _kHBarHeight,
                    child: Row(
                      children: [
                        SizedBox(width: gutter),
                        Expanded(child: _HBar(view: _view)),
                        if (railW > 0) SizedBox(width: railW),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _scheduleFocus(double height) {
    if (!_needsFocus || widget.focusMidi == null) return;
    _needsFocus = false;
    final target =
        _firstFocus && widget.notes.isNotEmpty
            ? (widget.notes.map((n) => n.midi).reduce(math.max) + 2).clamp(
              0,
              127,
            )
            : widget.focusMidi!;
    _firstFocus = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_vertical.hasClients || _rows.isEmpty) return;
      final row = _rows.indexWhere((r) => r.midi <= target);
      if (row >= 0) {
        _vertical.jumpTo(
          (row * height / _rows.length).clamp(
            0,
            _vertical.position.maxScrollExtent,
          ),
        );
      }
    });
  }

  Widget _corner() {
    Widget btn(String key, IconData icon, String tip, VoidCallback? onTap) =>
        Tooltip(
          message: tip,
          child: InkWell(
            key: ValueKey(key),
            onTap: onTap,
            child: SizedBox(
              width: 18,
              height: PitchGridAxis.rulerHeight,
              child: Icon(
                icon,
                size: 14,
                color: onTap == null ? LT.t3.withValues(alpha: .35) : LT.t2,
              ),
            ),
          ),
        );
    final v = _view;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        btn(
          'grid-zoom-out',
          Icons.remove,
          LayoutMode.touch ? L10n.of(context).timelineZoomOut : L10n.of(context).gridZoomOutWheel,
          v.zoom > 1 ? () => v.setZoom(v.zoom / 2) : null,
        ),
        btn(
          'grid-zoom-in',
          Icons.add,
          LayoutMode.touch ? L10n.of(context).timelineZoomIn : L10n.of(context).gridZoomInWheel,
          v.zoom < v.maxZoom ? () => v.setZoom(v.zoom * 2) : null,
        ),
        const SizedBox(width: PitchGridAxis.gap),
      ],
    );
  }

  /// Painted labels use the app font, like the widgets around them.
  String? get _fontFamily => Theme.of(context).textTheme.bodyMedium?.fontFamily;

  Widget _content(bool rail) {
    final rows = _rows;
    return Row(
      children: [
        // Piano keys (same scroll as the rows). Tap = audition only; vertical
        // drag moves the pitch window (the pads' range) as before.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp:
              widget.onPreview == null || rows.isEmpty
                  ? null
                  : (d) {
                    final keys =
                        _keysKey.currentContext?.findRenderObject()
                            as RenderBox?;
                    if (keys == null) return;
                    final axis = PitchGridAxis(
                      steps: widget.steps,
                      rows: rows.length,
                      size: keys.size,
                    );
                    final y = keys.globalToLocal(d.globalPosition).dy;
                    widget.onPreview!(rows[axis.rowAt(y)]);
                  },
          onVerticalDragStart:
              widget.onWindowChanged == null
                  ? null
                  : (_) {
                    _winAccum = 0;
                    _winOffset = widget.windowOffset;
                  },
          onVerticalDragUpdate:
              widget.onWindowChanged == null
                  ? null
                  : (d) {
                    _winAccum += d.delta.dy;
                    const sens = 24.0; // px per pitch step
                    // drag down → reveal higher pitches (offset increases)
                    while (_winAccum.abs() >= sens) {
                      final dir = _winAccum > 0 ? 1 : -1;
                      _winAccum -= dir * sens;
                      _winOffset = (_winOffset + dir).clamp(
                        0,
                        widget.maxOffset,
                      );
                      widget.onWindowChanged!(_winOffset);
                    }
                  },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // scroll affordance rail: ▲ higher / grip / ▼ lower. The
              // arrow lights up while there's more range in that direction.
              if (rail)
                SizedBox(
                  width: PitchGridAxis.railWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up,
                        size: 13,
                        color:
                            widget.windowOffset < widget.maxOffset
                                ? widget.accent
                                : LT.t3.withValues(alpha: 0.25),
                      ),
                      Icon(
                        Icons.drag_indicator,
                        size: 11,
                        color: LT.t3.withValues(alpha: 0.4),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 13,
                        color:
                            widget.windowOffset > 0
                                ? widget.accent
                                : LT.t3.withValues(alpha: 0.25),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                key: const ValueKey('pitch-grid-keys'),
                width:
                    widget.look?.keysWidth ??
                    (widget.pianoKeys
                        ? PitchGridAxis.pianoKeysWidth
                        : PitchGridAxis.keysWidth),
                child: CustomPaint(
                  key: _keysKey,
                  size: Size.infinite,
                  painter:
                      widget.pianoKeys
                          ? PianoKeysPainter(
                            rows: rows,
                            picked: {for (final n in widget.selected) n.midi},
                            fontFamily: _fontFamily,
                          )
                          : _KeysPainter(
                            rows: rows,
                            accent: widget.accent,
                            fontFamily: _fontFamily,
                          ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: PitchGridAxis.gap),
        Expanded(
          // ui-009 F.5: the cursor over a note's length handle (desktop)
          child: MouseRegion(
            key: const ValueKey('pitch-grid-lane-cursor'),
            cursor: _cursor,
            child: Listener(
            key: const ValueKey('pitch-grid-lane'),
            onPointerHover: widget.cursorAt == null ? null : _hover,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: (event) {
              if (_mode == 'pinch') {
                if (event.pointer == _pointer || event.pointer == _pointer2) {
                  _endPinch();
                }
                return;
              }
              if (event.pointer != _pointer) return;
              _pointer = null;
              _longPress?.cancel();
              _longPress = null;
              _routed = false;
              widget.onGestureCancel?.call();
              _pulse.stop();
              setState(() => _draft = null);
              _mode = null;
            },
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: _pulse,
              builder:
                  (_, __) => CustomPaint(
                    key: _laneKey,
                    size: Size.infinite,
                    painter: _GridPainter(
                      rows: rows,
                      // snapshots: the host mutates both in place
                      // (pitchNotes.addAll, _selected.add), so the
                      // painter must not alias them for shouldRepaint
                      notes: List.of(widget.notes),
                      selected: Set.of(widget.selected),
                      marquee: widget.marquee,
                      strokeMarks: widget.strokeMarks,
                      stringMarks: widget.stringMarks,
                      warnNotes: Set.of(widget.warnNotes),
                      draft: _draft,
                      playStep: widget.playStep,
                      steps: widget.steps,
                      view: _view.view,
                      accent: widget.accent,
                      pulse: _draft != null ? _pulse.value : 0,
                      fontFamily: _fontFamily,
                      keyHighlight: widget.keyHighlight,
                    ),
                  ),
            ),
          ),
          ),
        ),
      ],
    );
  }

  final GlobalKey _keysKey = GlobalKey(debugLabel: 'pitch-grid-keys');
}

const double _kHBarHeight = 10;

/// Horizontal scroll strip under a zoomed grid: drag the thumb (or click the
/// track) to pan.
class _HBar extends StatelessWidget {
  const _HBar({required this.view});
  final PitchGridView view;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      final v = view.view;
      final steps = view.steps;
      final thumbW = math.max(24.0, v.length / steps * w);
      final track = math.max(1.0, w - thumbW);
      final maxStart = math.max(1e-9, steps - v.length);
      final left = v.start / maxStart * track;
      return GestureDetector(
        key: const ValueKey('grid-hscroll'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate:
            (d) => view.panBy(d.delta.dx / track * maxStart),
        onTapUp: (d) {
          final x = d.localPosition.dx;
          if (x < left) view.panBy(-v.length);
          if (x > left + thumbW) view.panBy(v.length);
        },
        child: CustomPaint(
          size: Size.infinite,
          painter: _HBarPainter(left, thumbW),
        ),
      );
    },
  );
}

class _HBarPainter extends CustomPainter {
  _HBarPainter(this.left, this.width);
  final double left, width;
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 2, size.width, h - 4),
        const Radius.circular(3),
      ),
      Paint()..color = LT.surface2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 2, width, h - 4),
        const Radius.circular(3),
      ),
      Paint()..color = LT.t3,
    );
  }

  @override
  bool shouldRepaint(_HBarPainter old) =>
      old.left != left || old.width != width;
}

/// Bar numbers + beat ticks over the lane (sticky above the vertical scroll).
/// Labels are thinned by measured width so they never overlap.
class _GridRuler extends StatelessWidget {
  const _GridRuler({
    super.key,
    required this.steps,
    required this.view,
    required this.playStep,
    required this.accent,
    required this.onFit,
  });
  final int steps;
  final TimelineView view;
  final double playStep;
  final Color accent;
  final VoidCallback onFit;

  static const _barStyle = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    color: LT.t1,
  );
  static const _beatStyle = TextStyle(fontSize: 9, color: LT.t3);

  static double _textWidth(String s, TextStyle style) =>
      (TextPainter(text: TextSpan(text: s, style: style),
              textDirection: TextDirection.ltr)
            ..layout())
          .width;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // measure with exactly the style the labels render with
      final base = DefaultTextStyle.of(context).style;
      final barStyle = base.merge(_barStyle);
      final beatStyle = base.merge(_beatStyle);
      final axis = PitchGridAxis(
        steps: steps,
        rows: 0,
        size: Size(c.maxWidth, 0),
        view: view,
      );
      final bars = (steps / _kStepsPerBar).ceil();
      final barW = _kStepsPerBar * axis.pxPerStep;
      final beatW = kStepsPerBeat * axis.pxPerStep;
      final labelW = _textWidth('$bars', barStyle) + 8;
      var stride = 1;
      while (stride * barW < labelW && stride < bars) {
        stride *= 2;
      }
      final beatLabelW = _textWidth('$bars.4', beatStyle) + 8;
      final beatLabels = stride == 1 && beatW >= math.max(labelW, beatLabelW);
      final labels = <Widget>[];
      final first = math.max(0, (view.start / _kStepsPerBar).floor());
      for (var bar = first; bar < bars && bar * _kStepsPerBar < view.end; bar++) {
        final x = axis.x(bar * _kStepsPerBar);
        if (bar % stride == 0 && x >= -.5) {
          final text = '${bar + 1}';
          if (x + 3 + _textWidth(text, barStyle) <= c.maxWidth) {
            labels.add(
              Positioned(
                left: x + 3,
                top: 2,
                child: Text(
                  text,
                  key: ValueKey('grid-ruler-bar-${bar + 1}'),
                  style: barStyle,
                  textScaler: TextScaler.noScaling,
                ),
              ),
            );
          }
        }
        if (beatLabels) {
          for (var b = 1; b < kBeatsPerBar; b++) {
            final bx = axis.x(bar * _kStepsPerBar + b * kStepsPerBeat);
            final text = '${bar + 1}.${b + 1}';
            if (bx < 0 || bx + 3 + _textWidth(text, beatStyle) > c.maxWidth) {
              continue;
            }
            labels.add(
              Positioned(
                left: bx + 3,
                top: 3,
                child: Text(
                  text,
                  key: ValueKey('grid-ruler-beat-${bar + 1}-${b + 1}'),
                  style: beatStyle,
                  textScaler: TextScaler.noScaling,
                ),
              ),
            );
          }
        }
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: onFit,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RulerPainter(
                    steps: steps,
                    view: view,
                    playStep: playStep,
                    accent: accent,
                  ),
                ),
              ),
              ...labels,
            ],
          ),
        ),
      );
    },
  );
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.steps,
    required this.view,
    required this.playStep,
    required this.accent,
  });
  final int steps;
  final TimelineView view;
  final double playStep;
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = PitchGridAxis(
      steps: steps,
      rows: 0,
      size: Size(size.width, 0),
      view: view,
    );
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = LT.surface2);
    canvas.drawLine(
      Offset(0, h - .5),
      Offset(size.width, h - .5),
      Paint()..color = LT.borderStrong,
    );
    final bar = Paint()
      ..color = LT.t2
      ..strokeWidth = 1.5;
    final beat = Paint()
      ..color = LT.t3
      ..strokeWidth = 1;
    final sub = Paint()
      ..color = LT.t3.withValues(alpha: .5)
      ..strokeWidth = 1;
    final showSub = axis.pxPerStep >= 5;
    for (var s = math.max(0, view.start.floor()); s <= math.min(steps, view.end.ceil()); s++) {
      final x = axis.x(s);
      if (s % _kStepsPerBar == 0) {
        canvas.drawLine(Offset(x, 0), Offset(x, h), bar);
      } else if (s % kStepsPerBeat == 0) {
        canvas.drawLine(Offset(x, h * .55), Offset(x, h), beat);
      } else if (showSub) {
        canvas.drawLine(Offset(x, h * .8), Offset(x, h), sub);
      }
    }
    // playhead marker (same projection as the lane's playhead column)
    final px = axis.x(playStep % math.max(1, steps));
    if (px >= -6 && px <= size.width + 6) {
      final path = Path()
        ..moveTo(px - 5, h - 7)
        ..lineTo(px + 5, h - 7)
        ..lineTo(px, h)
        ..close();
      canvas.drawPath(path, Paint()..color = LT.t1);
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.steps != steps ||
      old.view.start != view.start ||
      old.view.end != view.end ||
      old.playStep != playStep ||
      old.accent != accent;
}

bool _isBlack(int midi) => const {1, 3, 6, 8, 10}.contains(midi % 12);

/// Piano keys: one per grid row (same height), white/black shapes, C names
/// with the octave on every C (all white keys when rows are tall enough).
class _KeysPainter extends CustomPainter {
  _KeysPainter({required this.rows, required this.accent, this.fontFamily});
  final List<Rung> rows;
  final String? fontFamily;
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;
    final axis = PitchGridAxis(steps: 1, rows: rows.length, size: size);
    final rowH = axis.rowHeight;
    final white = Paint()..color = const Color(0xFFD4D4D8);
    final cWhite = Paint()..color = const Color(0xFFF4F4F5);
    final black = Paint()..color = const Color(0xFF18181B);
    final seam = Paint()
      ..color = const Color(0xFF71717A)
      ..strokeWidth = 1;
    // white key bed
    canvas.drawRect(Offset.zero & size, white);
    for (var r = 0; r < rows.length; r++) {
      final midi = rows[r].midi;
      final top = axis.y(r);
      if (!_isBlack(midi) && midi % 12 == 0) {
        canvas.drawRect(Rect.fromLTWH(0, top, size.width, rowH), cWhite);
      }
      // seams between adjacent white keys (B|C and E|F) and octave line
      if (midi % 12 == 0 || midi % 12 == 5) {
        canvas.drawLine(
          Offset(0, top + rowH),
          Offset(size.width, top + rowH),
          seam,
        );
      }
    }
    for (var r = 0; r < rows.length; r++) {
      final midi = rows[r].midi;
      if (!_isBlack(midi)) continue;
      final top = axis.y(r);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, top + .5, size.width * .62, rowH - 1),
          topRight: const Radius.circular(2),
          bottomRight: const Radius.circular(2),
        ),
        black,
      );
      // white-key seam continuing behind the black key
      canvas.drawLine(
        Offset(size.width * .62, top + rowH / 2),
        Offset(size.width, top + rowH / 2),
        seam,
      );
    }
    final allWhite = rowH >= 16;
    final fontSize = rowH >= 14 ? 9.0 : math.max(6.0, rowH * .65);
    for (var r = 0; r < rows.length; r++) {
      final n = rows[r];
      final isC = n.midi % 12 == 0;
      if (_isBlack(n.midi) || (!isC && !allWhite)) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: n.name,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: isC ? FontWeight.w800 : FontWeight.w500,
            color: isC ? LT.bg : const Color(0xFF52525B),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 3);
      tp.paint(
        canvas,
        Offset(
          size.width - 3 - tp.width,
          axis.y(r) + (rowH - tp.height) / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_KeysPainter old) =>
      !listEquals(old.rows, rows) ||
      old.accent != accent ||
      old.fontFamily != fontFamily;
}

/// One key of the desktop key gutter (ui-009 H). [rect] is in the gutter's
/// coordinates: a white key may reach half a row into the black-key rows
/// beside it; a black key is short and sits in the middle of its own row.
class PianoKey {
  const PianoKey(this.row, this.midi, this.black, this.rect);
  final int row, midi;
  final bool black;
  final Rect rect;
}

/// The keys for [midis] (top row first), [rowHeight] px rows, in a gutter
/// [width] wide.
///
/// A white key grows half a row into the row above / below only when that
/// row is the black key right next to it AND the black key's other
/// neighbour is shown as well, the way the keys interlock on a piano. With
/// rows hidden ("only notes in the key") nothing interlocks: every key keeps
/// its own row and a black-key pitch in the key is a neon key on its row.
List<PianoKey> pianoKeys(List<int> midis, double rowHeight, double width) {
  bool black(int m) => const {1, 3, 6, 8, 10}.contains(m % 12);
  // rows of black keys that sit between both of their white neighbours
  bool between(int r) =>
      r > 0 &&
      r < midis.length - 1 &&
      black(midis[r]) &&
      midis[r - 1] == midis[r] + 1 &&
      midis[r + 1] == midis[r] - 1;
  return [
    for (var r = 0; r < midis.length; r++)
      if (black(midis[r]))
        PianoKey(
          r,
          midis[r],
          true,
          Rect.fromLTWH(
            0,
            r * rowHeight + rowHeight * .15,
            PianoKeysPainter.blackWidth,
            rowHeight * .7,
          ),
        )
      else
        PianoKey(
          r,
          midis[r],
          false,
          Rect.fromLTRB(
            0,
            r * rowHeight - (r > 0 && between(r - 1) ? rowHeight / 2 : 0),
            width,
            (r + 1) * rowHeight +
                (r < midis.length - 1 && between(r + 1) ? rowHeight / 2 : 0),
          ),
        ),
  ];
}

/// The desktop key gutter (ui-009 H): dark white keys with 2 px between
/// them, short neon keys for the black ones, every key named.
class PianoKeysPainter extends CustomPainter {
  PianoKeysPainter({required this.rows, required this.picked, this.fontFamily});
  final List<Rung> rows;

  /// Pitches that hold a picked note: their keys are lit.
  final Set<int> picked;
  final String? fontFamily;

  static const double blackWidth = 36;

  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;
    final rowH = size.height / rows.length;
    canvas.drawRect(Offset.zero & size, Paint()..color = LT.bg);
    final keys = pianoKeys([for (final r in rows) r.midi], rowH, size.width);
    final white = Paint()..color = LT.surface3;
    final whitePicked = Paint()
      ..color = Color.alphaBlend(LT.lime.withValues(alpha: .16), LT.surface3);
    final neon = Paint()..color = LT.lime;
    const corner = Radius.circular(2);
    for (final key in keys.where((k) => !k.black)) {
      // 2 px of background between two keys: 1 px off each
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(0, key.rect.top + 1, size.width, key.rect.bottom - 1),
          topRight: corner,
          bottomRight: corner,
        ),
        picked.contains(key.midi) ? whitePicked : white,
      );
    }
    for (final key in keys.where((k) => k.black)) {
      // the gap between the two white keys runs behind the neon key
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          key.rect,
          topRight: corner,
          bottomRight: corner,
        ),
        neon,
      );
    }
    final fontSize = rowH >= 16 ? 9.0 : math.max(6.0, rowH * .55);
    for (final key in keys) {
      final rung = rows[key.row];
      final isC = rung.midi % 12 == 0;
      final lit = picked.contains(rung.midi);
      final tp = TextPainter(
        text: TextSpan(
          text: rung.name,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight:
                key.black || isC || lit ? FontWeight.w800 : FontWeight.w500,
            color:
                key.black
                    ? LT.bg
                    : lit
                    ? LT.lime
                    : isC
                    ? LT.t1
                    : LT.t2,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // the name sits on the key's own row (not on the part that reaches
      // into the next row): right for a white key, centred on a neon one
      final y = key.row * rowH + (rowH - tp.height) / 2;
      final x =
          key.black
              ? math.max(1.0, (blackWidth - tp.width) / 2)
              : size.width - 5 - tp.width;
      tp.paint(canvas, Offset(x, y));
    }
  }

  @override
  bool shouldRepaint(PianoKeysPainter old) =>
      !listEquals(old.rows, rows) ||
      !setEquals(old.picked, picked) ||
      old.fontFamily != fontFamily;
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.rows,
    required this.notes,
    required this.draft,
    required this.playStep,
    required this.steps,
    required this.view,
    required this.accent,
    required this.pulse,
    required this.selected,
    this.marquee,
    this.strokeMarks = false,
    this.stringMarks = false,
    this.warnNotes = const {},
    this.fontFamily,
    this.keyHighlight,
  });

  final String? fontFamily;
  final PitchKeyHighlight? keyHighlight;
  final List<Rung> rows;
  final List<PitchNote> notes;
  final _Draft? draft;
  final double playStep;
  final int steps;
  final TimelineView view;
  final Color accent;
  final double pulse; // 0..1 while a hold-drag is active
  final Set<PitchNote> selected;
  final Rect? marquee;
  final bool strokeMarks;
  final bool stringMarks;
  final Set<PitchNote> warnNotes;

  void _label(Canvas canvas, String text, Offset at, Color color, {
    bool right = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(right ? at.dx - tp.width : at.dx, at.dy - tp.height / 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty || size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    final axis = PitchGridAxis(
      steps: steps,
      rows: rows.length,
      size: size,
      view: view,
    );
    final w = size.width, h = size.height;
    final rowH = axis.rowHeight;
    final stepW = axis.pxPerStep;
    final gap = rowH >= 16 ? 2.5 : 1.5;

    // rows: black-key rows darker, octave (C) boundary line
    final whiteRow = Paint()..color = LT.surface2;
    final blackRow = Paint()..color = LT.surface;
    final rowSep = Paint()..color = LT.bg;
    final octave = Paint()..color = LT.borderStrong;
    // ui-001 stage 5 (desktop): rows by the song's key instead of the
    // piano's black / white keys
    final key = keyHighlight;
    final outOfKey = Paint()..color = LT.laneOutOfKey;
    final rootRow =
        Paint()..color = Color.alphaBlend(LT.lime.withValues(alpha: .06), LT.surface2);
    for (var r = 0; r < rows.length; r++) {
      final top = axis.y(r);
      final pc = rows[r].midi % 12;
      canvas.drawRect(
        Rect.fromLTWH(0, top, w, rowH),
        key == null
            ? (_isBlack(rows[r].midi) ? blackRow : whiteRow)
            : pc == key.root
            ? rootRow
            : key.pitchClasses.contains(pc)
            ? whiteRow
            : outOfKey,
      );
      canvas.drawRect(Rect.fromLTWH(0, top + rowH - 1, w, 1), rowSep);
      if (rows[r].midi % 12 == 0) {
        canvas.drawRect(Rect.fromLTWH(0, top + rowH - 1, w, 1), octave);
      }
    }
    // the note name at the left of every in-key row (root in lime)
    if (key != null && rowH >= 10) {
      for (var r = 0; r < rows.length; r++) {
        final pc = rows[r].midi % 12;
        if (!key.pitchClasses.contains(pc)) continue;
        final tp = _rowName(rows[r].name, pc == key.root);
        tp.paint(canvas, Offset(4, axis.y(r) + (rowH - tp.height) / 2));
      }
    }
    // alternate-bar tint, then sub / beat / bar lines (weak → strong)
    final altBar = Paint()..color = Colors.white.withValues(alpha: .025);
    for (var b = 0; b * _kStepsPerBar < steps; b++) {
      if (b.isOdd) {
        final x0 = axis.x(b * _kStepsPerBar);
        final x1 = axis.x(math.min(steps, (b + 1) * _kStepsPerBar));
        if (x1 >= 0 && x0 <= w) {
          canvas.drawRect(Rect.fromLTRB(x0, 0, x1, h), altBar);
        }
      }
    }
    final subLine = Paint()..color = Colors.white.withValues(alpha: .045);
    final beatLine = Paint()..color = Colors.white.withValues(alpha: .14);
    final barLine = Paint()..color = Colors.white.withValues(alpha: .38);
    final showSub = stepW >= 6;
    for (
      var s = math.max(0, view.start.floor());
      s <= math.min(steps, view.end.ceil());
      s++
    ) {
      final x = axis.x(s);
      if (s % _kStepsPerBar == 0) {
        canvas.drawRect(Rect.fromLTWH(x - .75, 0, 1.5, h), barLine);
      } else if (s % kStepsPerBeat == 0) {
        canvas.drawRect(Rect.fromLTWH(x - .5, 0, 1, h), beatLine);
      } else if (showSub) {
        canvas.drawRect(Rect.fromLTWH(x - .5, 0, 1, h), subLine);
      }
    }

    // playhead cell column
    final cur = playStep.floor() % steps;
    canvas.drawRect(
      Rect.fromLTWH(axis.x(cur), 0, stepW, h),
      Paint()..color = LT.t1.withValues(alpha: 0.08),
    );

    // notes: unselected first, selected on top (their halo stays visible)
    final rowOf = {for (var r = 0; r < rows.length; r++) rows[r].midi: r};
    final ordered = [
      ...notes.where((n) => !selected.contains(n)),
      ...notes.where(selected.contains),
    ];
    for (final n in ordered) {
      final r = rowOf[n.midi];
      if (r == null) continue;
      final start = n.step + n.offsetSteps;
      final left = axis.x(start);
      final width = math.max(1.0, n.soundingSteps * stepW - 2);
      if (left > w || left + width < 0) continue;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, axis.y(r) + gap, width, rowH - gap * 2),
        const Radius.circular(4),
      );
      _note(canvas, n, rect, selected.contains(n));
    }

    if (marquee != null) {
      canvas.drawRect(
        marquee!,
        Paint()..color = Colors.white.withValues(alpha: .08),
      );
      _dashedRect(canvas, marquee!, LT.t1, 1.5, 5, 3);
    }

    // draft preview (active hold-drag) — make the "lengthening" obvious:
    // highlighted row, glowing growing bar, a bright grip at the moving edge,
    // and a length readout. Release places it.
    if (draft != null) {
      final d = draft!;
      final lo = d.a < d.b ? d.a : d.b;
      final hi = d.a < d.b ? d.b : d.a;
      final len = hi - lo + 1;
      final top = axis.y(d.row) + gap;
      final bh = rowH - gap * 2;
      final p = 0.5 + 0.5 * pulse; // 0.5..1 breathing

      // row highlight band
      canvas.drawRect(
        Rect.fromLTWH(0, axis.y(d.row), w, rowH),
        Paint()..color = accent.withValues(alpha: 0.10),
      );

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(axis.x(lo), top, len * stepW - 2, bh),
        const Radius.circular(4),
      );
      // glow + fill
      canvas.drawRRect(
        rect,
        Paint()
          ..color = accent.withValues(alpha: 0.5 * p)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(rect, Paint()..color = accent.withValues(alpha: 0.9));
      canvas.drawRRect(
        rect,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.4 + 0.5 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      // grip at the moving edge (where the finger controls the length)
      final movingRight = d.b >= d.a;
      final gripX = movingRight ? axis.x(hi + 1) : axis.x(lo);
      final cy = top + bh / 2;
      canvas.drawRect(
        Rect.fromLTWH(gripX - 1.5, top - 2, 3, bh + 4),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(gripX, cy),
        7 + 1.5 * pulse,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(Offset(gripX, cy), 3.5, Paint()..color = accent);

      // length readout near the grip
      final tp = TextPainter(
        text: TextSpan(
          text: '$len',
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: LT.bg,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelX = (movingRight ? gripX + 6 : gripX - 6 - tp.width).clamp(
        0.0,
        math.max(0.0, w - tp.width),
      ).toDouble();
      final labelY = (top - tp.height - 2).clamp(
        0.0,
        math.max(0.0, h - tp.height),
      ).toDouble();
      // label chip
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(labelX - 3, labelY - 1, tp.width + 6, tp.height + 2),
          const Radius.circular(4),
        ),
        Paint()..color = accent,
      );
      tp.paint(canvas, Offset(labelX, labelY));
    }
  }

  /// One note. Selected = white fill (hollow when muted) + halo + edge
  /// handles (+ ▼ over tiny notes): never color alone.
  void _note(Canvas canvas, PitchNote n, RRect rect, bool isSelected) {
    if (isSelected) {
      // dark separation ring, then the bright halo
      canvas.drawRRect(
        rect.inflate(3),
        Paint()
          ..color = LT.bg
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawRRect(
        rect.inflate(1.5),
        Paint()
          ..color = LT.t1
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      if (n.muted) {
        canvas.drawRRect(
          rect,
          Paint()..color = LT.t1.withValues(alpha: .16),
        );
      } else {
        canvas.drawRRect(
          rect,
          Paint()
            ..color = LT.t1.withValues(alpha: n.chance < 1 ? math.max(.55, n.chance) : 1),
        );
        // thin accent stripe keeps the track identity
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.bottom - 2.5, rect.width, 2.5),
          Paint()..color = accent,
        );
      }
      final handle = Paint()..color = n.muted ? LT.t1 : LT.bg;
      if (rect.width >= 10) {
        final hh = math.max(4.0, rect.height - 6);
        final ht = rect.center.dy - hh / 2;
        // the right end is the resize grip (StepGrid resizes from the end
        // only); the left end is marked by the outline alone
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(rect.right - 4, ht, 2.5, hh),
            const Radius.circular(1),
          ),
          handle,
        );
      } else {
        // tiny note: a ▼ above it so the selection is findable
        final cx = rect.center.dx;
        final t = rect.top - 4;
        canvas.drawPath(
          Path()
            ..moveTo(cx - 4, t - 5)
            ..lineTo(cx + 4, t - 5)
            ..lineTo(cx, t)
            ..close(),
          Paint()..color = LT.t1,
        );
      }
    } else if (n.muted) {
      // deactivated: hollow outline, no glow — still selectable/editable
      canvas.drawRRect(
        rect,
        Paint()
          ..color = accent.withValues(alpha: .45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    } else if (n.chance < 1) {
      // fades with its play probability
      canvas.drawRRect(
        rect,
        Paint()..color = accent.withValues(alpha: math.max(.25, n.chance)),
      );
    } else {
      canvas.drawRRect(
        rect,
        Paint()
          ..color = accent.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawRRect(rect, Paint()..color = accent);
    }
    if (!isSelected && !n.muted) {
      // hairline so touching notes stay separate
      canvas.drawRRect(
        rect,
        Paint()
          ..color = LT.bg.withValues(alpha: .7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    final ink = isSelected && !n.muted ? LT.bg : Colors.white;
    // wide chance notes show the percent
    if (n.chance < 1 && rect.width >= 30 && rect.height >= 10) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${(n.chance * 100).round()}%',
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - 4);
      tp.paint(canvas, Offset(rect.left + 6, rect.center.dy - tp.height / 2));
    }
    if (n.locked) {
      canvas.drawCircle(
        Offset(rect.left + 3, rect.top + 3),
        2,
        Paint()..color = LT.amber,
      );
    }
    final mark = strokeMarks ? strokeMark(n) : null;
    if (mark != null && rect.height >= 8) {
      final tp = TextPainter(
        text: TextSpan(
          text: mark,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(rect.left + 2, rect.center.dy - tp.height / 2),
      );
    }
    // gt-003: technique markers on guitar tracks — "s" (짧게), "PM" with
    // a dotted outline (팜뮤트 근사), "◇" (하모닉스 근사)
    final art = strokeMarks ? articulationMark(n) : null;
    if (art != null) {
      if (art == 'PM') _dotted(canvas, rect.outerRect, ink);
      if (rect.height >= 8) {
        _label(
          canvas,
          art,
          Offset(rect.left + (mark == null ? 2 : 12), rect.top + 5),
          ink,
        );
      }
    }
    if (stringMarks && n.guitarString != null && rect.height >= 8) {
      _label(
        canvas,
        '${n.guitarString}',
        Offset(rect.right - (isSelected ? 6 : 3), rect.center.dy),
        ink,
        right: true,
      );
    }
    if (warnNotes.contains(n)) {
      canvas.drawRRect(
        rect,
        Paint()
          ..color = LT.amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      _label(
        canvas,
        '!',
        Offset(rect.right - 3, rect.center.dy),
        LT.amber,
        right: true,
      );
    }
  }

  void _dashedRect(
    Canvas canvas,
    Rect r,
    Color color,
    double width,
    double dash,
    double gap,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    for (var x = r.left; x < r.right; x += dash + gap) {
      final e = math.min(x + dash, r.right);
      canvas.drawLine(Offset(x, r.top), Offset(e, r.top), paint);
      canvas.drawLine(Offset(x, r.bottom), Offset(e, r.bottom), paint);
    }
    for (var y = r.top; y < r.bottom; y += dash + gap) {
      final e = math.min(y + dash, r.bottom);
      canvas.drawLine(Offset(r.left, y), Offset(r.left, e), paint);
      canvas.drawLine(Offset(r.right, y), Offset(r.right, e), paint);
    }
  }

  /// A dotted outline (gt-003 palm-tone marker).
  void _dotted(Canvas canvas, Rect r, Color color) =>
      _dashedRect(canvas, r, color, 1.2, 2, 2);

  // laid-out row names (the lane repaints with the playhead: no relayout)
  static final Map<(String, bool), TextPainter> _names = {};
  static TextPainter _rowName(String name, bool root) =>
      _names[(name, root)] ??= TextPainter(
        text: TextSpan(
          text: name,
          style: LTType.mono(
            size: 9,
            color: root ? LT.lime.withValues(alpha: .6) : LT.t2.withValues(alpha: .35),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.keyHighlight != keyHighlight ||
      !listEquals(old.notes, notes) ||
      !setEquals(old.selected, selected) ||
      !listEquals(old.rows, rows) ||
      old.view.start != view.start ||
      old.view.end != view.end ||
      old.accent != accent ||
      old.marquee != marquee ||
      old.strokeMarks != strokeMarks ||
      old.stringMarks != stringMarks ||
      !setEquals(old.warnNotes, warnNotes) ||
      old.draft != draft ||
      old.playStep != playStep ||
      old.steps != steps ||
      old.fontFamily != fontFamily ||
      old.pulse != pulse;
}

/// The roll's vertical scroll rail (2026-11-02): a thin thumb on the right;
/// dragging it moves the rows as far as the thumb travels (fast), a tap on
/// the track jumps there.
class _ScrollRail extends StatefulWidget {
  const _ScrollRail({required this.controller, this.onDragStart});
  static const width = PitchGridAxis.scrollRailWidth;
  final ScrollController controller;
  final VoidCallback? onDragStart;

  @override
  State<_ScrollRail> createState() => _ScrollRailState();
}

class _ScrollRailState extends State<_ScrollRail> {
  static const _width = _ScrollRail.width, _minThumb = 36.0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  ({double top, double size, double travel, double max})? _metrics(double track) {
    final c = widget.controller;
    if (!c.hasClients || !c.position.hasContentDimensions) return null;
    final pos = c.position;
    final max = pos.maxScrollExtent;
    if (max <= 0) return null;
    final size = (track * pos.viewportDimension / (max + pos.viewportDimension))
        .clamp(_minThumb, track)
        .toDouble();
    final travel = track - size;
    return (top: travel * (pos.pixels / max), size: size, travel: travel, max: max);
  }

  void _dragBy(double dy, double track) {
    final m = _metrics(track);
    if (m == null || m.travel <= 0) return;
    final c = widget.controller;
    c.jumpTo((c.position.pixels + dy * m.max / m.travel).clamp(0.0, m.max));
  }

  void _jumpTo(double y, double track) {
    final m = _metrics(track);
    if (m == null || m.travel <= 0) return;
    final f = ((y - m.size / 2) / m.travel).clamp(0.0, 1.0);
    widget.controller.jumpTo(f * m.max);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final track = c.maxHeight;
      final m = _metrics(track);
      return GestureDetector(
        key: const ValueKey('pitch-grid-scroll-rail'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _jumpTo(d.localPosition.dy, track),
        onVerticalDragStart: (_) {
          widget.onDragStart?.call();
          setState(() => _dragging = true);
        },
        onVerticalDragUpdate: (d) => _dragBy(d.delta.dy, track),
        onVerticalDragEnd: (_) => setState(() => _dragging = false),
        onVerticalDragCancel: () => setState(() => _dragging = false),
        child: SizedBox(
          width: _width,
          height: track,
          child:
              m == null
                  ? null
                  : Stack(
                    children: [
                      Positioned(
                        top: m.top + 2,
                        right: 3,
                        child: AnimatedContainer(
                          duration: LTMotion.fast,
                          width: _dragging ? 7 : 5,
                          height: m.size - 4,
                          decoration: BoxDecoration(
                            color:
                                _dragging
                                    ? LT.lime
                                    : LT.t2.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
        ),
      );
    },
  );
}
