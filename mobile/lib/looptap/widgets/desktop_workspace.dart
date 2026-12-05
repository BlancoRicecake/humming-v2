import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior, PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';
import 'desktop_song_sections.dart' show TimelineZoom;
import '../layout_mode.dart';
import 'shortcut_help.dart';
import 'touch_target.dart';
import '../music/audition.dart';
import '../music/timeline_view.dart';

class DesktopCommands extends StatelessWidget {
  const DesktopCommands({
    super.key,
    required this.enabled,
    required this.play,
    required this.record,
    required this.save,
    required this.undo,
    required this.redo,
    required this.child,
    this.playAll,
    this.duplicateLinked,
    this.rangeLoop,
    this.mixer,
    this.help,
    this.viewToggle,
    this.openEditor,
    this.renameTrack,
    this.inspector,
    this.hum,
    this.focusNode,
  });

  /// ui-001 stage 5: Ctrl/Cmd+Shift+H opens humming for the active track
  /// (a focused grid with notes to edit keeps it for humanize).
  final VoidCallback? hum;

  /// ui-001 stage 4: Ctrl/Cmd+I opens / closes the inspector.
  final VoidCallback? inspector;
  final bool enabled;

  /// Enter edits the selected track,
  /// only when nothing more specific (a button, a field, the piano roll)
  /// holds the keyboard focus.
  final VoidCallback? viewToggle, openEditor;

  /// ui-008 F: F2 renames the selected track on its row.
  final VoidCallback? renameTrack;

  /// The commands' own focus node (the editor moves the focus back here when
  /// a view switch removes the focused surface).
  final FocusNode? focusNode;
  final VoidCallback play, record, save, undo, redo;

  /// ui-007: Shift+Space plays the whole song (the top bar's A button).
  final VoidCallback? playAll;

  /// Ctrl/Cmd+Shift+D: linked duplicate of the active section (AR-001).
  final VoidCallback? duplicateLinked;

  /// ui-001 stage 1: Ctrl/Cmd+L range loop, Ctrl/Cmd+M mixer, F1 and
  /// Ctrl/Cmd+/ shortcut help. A focused piano roll with a selection keeps its
  /// own Ctrl/Cmd+L (legato) — the grid handles it before it reaches here.
  final VoidCallback? rangeLoop, mixer, help;
  final Widget child;

  VoidCallback? _action(DesktopShortcutId id) => switch (id) {
    DesktopShortcutId.play => play,
    DesktopShortcutId.playAll => playAll,
    DesktopShortcutId.record => record,
    DesktopShortcutId.save => save,
    DesktopShortcutId.undo => undo,
    DesktopShortcutId.redo => redo,
    DesktopShortcutId.duplicateLinked => duplicateLinked,
    DesktopShortcutId.rangeLoop => rangeLoop,
    DesktopShortcutId.mixer => mixer,
    DesktopShortcutId.help => help,
    DesktopShortcutId.viewToggle => viewToggle,
    DesktopShortcutId.openEditor => openEditor,
    DesktopShortcutId.renameTrack => renameTrack,
    DesktopShortcutId.inspector => inspector,
    DesktopShortcutId.hum => hum,
  };

  /// The registered shortcut [event] triggers, from [kDesktopShortcuts].
  static DesktopShortcutId? match(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed) return null;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    for (final s in kDesktopShortcuts) {
      if (s.command != command || s.shift != keyboard.isShiftPressed) continue;
      if (s.letter ? _letter(event, s.key) : event.logicalKey == s.key) {
        return s.id;
      }
    }
    return null;
  }

  /// Whether [event] is the shortcut [letter] (a-z): see [shortcutKey].
  static bool _letter(KeyEvent event, LogicalKeyboardKey letter) =>
      shortcutKey(event) == letter;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Focus(
      autofocus: true,
      focusNode: focusNode,
      onKeyEvent: (node, event) {
        if (ModalRoute.of(context)?.isCurrent == false) {
          return KeyEventResult.ignored;
        }
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused?.findAncestorWidgetOfExactType<EditableText>() != null) {
          return KeyEventResult.ignored;
        }
        final id = match(event);
        final action = id == null ? null : _action(id);
        if (action == null) return KeyEventResult.ignored;
        // Space activates a focused native button. Keep playback's global
        // Space shortcut for the command area and music editing surfaces.
        if (id == DesktopShortcutId.play && focused != null) {
          var button = false;
          focused.visitAncestorElements((element) {
            final widget = element.widget;
            button =
                widget is ButtonStyleButton ||
                widget is IconButton ||
                widget is InkResponse ||
                widget is PopupMenuButton;
            return !button;
          });
          if (button) return KeyEventResult.ignored;
        }
        if (id == DesktopShortcutId.openEditor &&
            FocusManager.instance.primaryFocus != node) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) action();
        return KeyEventResult.handled;
      },
      child: child,
    );
  }
}

/// ui-001 stage 3: the timeline's zoom / scroll kept by the editor while the
/// edit view replaces the timeline, so the arrange view comes back as it was
/// (same section length; a different length starts from the whole section).
class DesktopTimelineMemory {
  double zoom = 1, start = 0;
  bool fitLoop = false;
  int? steps;
}

/// The scrollbar controls a shared time projection. Track labels stay fixed
/// while the ruler, notes, clips and playhead pan together.
class DesktopTimeline extends StatefulWidget {
  const DesktopTimeline({
    super.key,
    this.child,
    this.builder,
    this.steps = 64,
    this.loopRange,
    this.labelWidth = 220,
    this.onCollapse,
    this.memory,
    this.toolbar,
    this.minBarWidth,
    this.focus,
    this.contentHeight,
  }) : assert(child != null || builder != null);
  final DesktopTimelineMemory? memory;

  /// ui-008 C: the row above the content, built by the caller around this
  /// timeline's zoom (the arrange view's section tools). Null = the plain
  /// "Timeline" zoom row.
  final Widget Function(BuildContext context, TimelineZoom zoom)? toolbar;

  /// ui-008 H (the arrange view's whole-song timeline). Non-null: 100 % shows
  /// the whole song, but a bar is never narrower than this many px (a long
  /// song scrolls sideways at 100 %); Ctrl/Cmd + wheel zooms around the
  /// pointer and Shift + wheel scrolls sideways.
  final double? minBarWidth;

  /// The selected section's steps (start, end): the zoom buttons zoom around
  /// its centre and keep it in view.
  final (int start, int end)? focus;

  /// The content's own height (header + rows): the scroll bar sits right
  /// under it instead of at the bottom of the room. Null = the content fills
  /// the room.
  final double? contentHeight;
  final Widget? child;
  final Widget Function(TimelineView view)? builder;
  final int steps;
  final PlaybackRange? loopRange;
  final double labelWidth;

  /// Folds the timeline to one row (the editor shows a ▾ to bring it back).
  final VoidCallback? onCollapse;

  /// The zoom row above the content and the scroll bar under it ([builder]).
  static const double headerHeight = 32;
  /// (ui-029 C: 28 on a tablet: the strip is dragged with a finger.)
  static double get scrollBarHeight => touchSize(14, 28);
  @override
  State<DesktopTimeline> createState() => _DesktopTimelineState();
}

class _DesktopTimelineState extends State<DesktopTimeline> {
  final _scroll = ScrollController();
  // [_zoom] is what the user sees (1 = 100 %); the projection uses [_ez].
  double _zoom = 1, _laneWidth = 1;
  bool _fittingLoop = false;
  double get _maxZoom => (widget.steps / 16).clamp(4.0, 64.0);

  /// ui-008 H.1: how much wider than the lane 100 % is (1 = the song fits;
  /// more when its bars would be narrower than [DesktopTimeline.minBarWidth]).
  double get _base {
    final min = widget.minBarWidth;
    if (min == null || _laneWidth <= 1) return 1;
    return math.max(1.0, widget.steps / 16 * min / _laneWidth);
  }

  /// The effective zoom: content width = lane width x this.
  double get _ez => _zoom * _base;

  /// The first step in view.
  double get _start =>
      _scroll.hasClients && _laneWidth > 0
          ? _scroll.offset / (_laneWidth * _ez) * widget.steps
          : 0.0;

  @override
  void initState() {
    super.initState();
    final m = widget.memory;
    if (m != null && m.steps == widget.steps && (m.zoom != 1 || m.start != 0)) {
      _zoom = m.zoom.clamp(1.0, _maxZoom);
      _fittingLoop = m.fitLoop;
      final start = m.start;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _show(_zoom, start, fitLoop: _fittingLoop);
      });
    }
    _scroll.addListener(_remember);
  }

  void _remember() {
    final m = widget.memory;
    if (m == null) return;
    m
      ..zoom = _zoom
      ..fitLoop = _fittingLoop
      ..steps = widget.steps
      ..start = _start;
  }

  @override
  void dispose() {
    _scroll.removeListener(_remember);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(DesktopTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.steps != widget.steps ||
        (_fittingLoop &&
            (oldWidget.loopRange?.start != widget.loopRange?.start ||
                oldWidget.loopRange?.end != widget.loopRange?.end))) {
      // ui-008 H: the whole-song timeline keeps its zoom when the song's
      // length changes (a section added, resized, repeated) and keeps the
      // selected section in view
      final song = widget.minBarWidth != null;
      final start = _start;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (song) {
          _show(_zoom, _revealed(_zoom, start));
        } else if (_fittingLoop && widget.loopRange != null) {
          _fitLoop();
        } else {
          _fitAll();
        }
      });
    }
  }

  /// [start] moved just enough for the selected section to be in view at
  /// [zoom] (its start, when it is longer than the view).
  double _revealed(double zoom, double start) {
    final focus = widget.focus;
    if (focus == null) return start;
    final view = widget.steps / (zoom * _base);
    final (from, to) = focus;
    if (to - from >= view || from < start) return from.toDouble();
    if (to > start + view) return to - view;
    return start;
  }

  void _show(double zoom, double start, {bool fitLoop = false}) {
    setState(() {
      _zoom = zoom.clamp(1.0, _maxZoom);
      _fittingLoop = fitLoop;
    });
    _remember();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(
        (start / widget.steps * _laneWidth * _ez).clamp(
          0.0,
          _scroll.position.maxScrollExtent,
        ),
      );
      setState(() {});
    });
  }

  void _setZoom(double zoom) {
    final next = zoom.clamp(1.0, _maxZoom);
    final focus = widget.focus;
    if (focus == null) {
      _show(next, _start);
      return;
    }
    // ui-008 H.2: around the selected section's centre; it stays in view
    final view = widget.steps / (next * _base);
    final (from, to) = focus;
    _show(next, to - from >= view ? from.toDouble() : (from + to) / 2 - view / 2);
  }

  /// ui-008 H.3: zoom by [factor] keeping the step under [fraction] of the
  /// lane (0 = its left edge) where it is.
  void _zoomAt(double fraction, double factor) {
    final next = (_zoom * factor).clamp(1.0, _maxZoom);
    if (next == _zoom) return;
    final anchor = _start + fraction * widget.steps / _ez;
    _show(next, anchor - fraction * widget.steps / (next * _base));
  }

  void _wheel(PointerScrollEvent e) {
    final keys = HardwareKeyboard.instance;
    final delta = e.scrollDelta.dy != 0 ? e.scrollDelta.dy : e.scrollDelta.dx;
    if (delta == 0) return;
    if (keys.isControlPressed || keys.isMetaPressed) {
      final x = e.localPosition.dx - widget.labelWidth - 8;
      _zoomAt((x / _laneWidth).clamp(0.0, 1.0), delta < 0 ? 1.25 : .8);
    } else if (keys.isShiftPressed && _scroll.hasClients) {
      _scroll.jumpTo(
        (_scroll.offset + delta).clamp(0.0, _scroll.position.maxScrollExtent),
      );
    }
  }

  // ui-029 C: two fingers on a tablet: spreading them zooms (where they
  // are), moving them together moves the timeline. (A PC: Ctrl + wheel and
  // Shift + wheel.) One finger stays what a mouse drag is.
  final Map<int, Offset> _fingers = {};
  double _pinchDistance = 0, _pinchMiddle = 0;

  void _fingerDown(PointerDownEvent e) {
    if (!LayoutMode.touch || e.kind != PointerDeviceKind.touch) return;
    _fingers[e.pointer] = e.localPosition;
    if (_fingers.length == 2) _pinchFrom();
  }

  void _pinchFrom() {
    final at = _fingers.values.toList();
    _pinchDistance = (at[0] - at[1]).distance;
    _pinchMiddle = (at[0].dx + at[1].dx) / 2;
  }

  void _fingerMove(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.localPosition;
    if (_fingers.length != 2) return;
    final at = _fingers.values.toList();
    final distance = (at[0] - at[1]).distance, middle = (at[0].dx + at[1].dx) / 2;
    // (the two fingers report one at a time: moving both the same way must
    // not read as a pinch, so the distance has to change by more than a
    // finger's step)
    if (_pinchDistance > 24 && distance > 24 && (distance - _pinchDistance).abs() > 24) {
      final x = middle - widget.labelWidth - 8;
      _zoomAt((x / _laneWidth).clamp(0.0, 1.0), distance / _pinchDistance);
      _pinchDistance = distance;
    }
    final dx = middle - _pinchMiddle;
    if (dx.abs() >= 1 && _scroll.hasClients) {
      _scroll.jumpTo((_scroll.offset - dx).clamp(0.0, _scroll.position.maxScrollExtent));
      _pinchMiddle = middle;
    }
  }

  void _fingerUp(PointerEvent e) {
    if (_fingers.remove(e.pointer) != null && _fingers.length == 2) _pinchFrom();
  }

  void _fitAll() => _show(1, 0);
  void _fitLoop() {
    final range = widget.loopRange;
    if (range != null) {
      _show(widget.steps / range.length / _base, range.start.toDouble(), fitLoop: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.toolbar != null)
          widget.toolbar!(
            context,
            TimelineZoom(
              label: '${(_zoom * 100).round()}%',
              zoomOut: _zoom > 1 ? () => _setZoom(_zoom - .5) : null,
              zoomIn: _zoom < _maxZoom ? () => _setZoom(_zoom + .5) : null,
              fit: _fitAll,
            ),
          )
        else
        SizedBox(
          height: DesktopTimeline.headerHeight,
          child: Row(
            children: [
              Text(
                L10n.of(context).workspaceTimeline,
                style: const TextStyle(color: LT.t2, fontSize: 12),
              ),
              // ui-001 stage 1: the shortcut hint moved to the shortcut help
              // window (F1, Ctrl/Cmd+/) and the top-bar tooltips.
              const Spacer(),
              IconButton(
                key: const ValueKey('timeline-zoom-out'),
                visualDensity: VisualDensity.compact,
                tooltip: L10n.of(context).timelineZoomOut,
                onPressed: _zoom > 1 ? () => _setZoom(_zoom - .5) : null,
                icon: const Icon(Icons.remove, size: 16),
              ),
              Text(
                '${(_zoom * 100).round()}%',
                style: const TextStyle(fontSize: 11),
              ),
              IconButton(
                key: const ValueKey('timeline-zoom-in'),
                visualDensity: VisualDensity.compact,
                tooltip: L10n.of(context).timelineZoomIn,
                onPressed: _zoom < _maxZoom ? () => _setZoom(_zoom + .5) : null,
                icon: const Icon(Icons.add, size: 16),
              ),
              TextButton(
                key: const ValueKey('timeline-fit-loop'),
                onPressed: widget.loopRange == null ? null : _fitLoop,
                child: Text(
                  L10n.of(context).workspaceFitLoop,
                  style: TextStyle(
                    fontSize: 11,
                    color: _fittingLoop ? LT.lime : null,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('timeline-fit-all'),
                onPressed: _fitAll,
                child: Text(
                  L10n.of(context).workspaceFitAll,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (widget.onCollapse != null)
                IconButton(
                  key: const ValueKey('timeline-collapse'),
                  visualDensity: VisualDensity.compact,
                  tooltip: L10n.of(context).workspaceHideTimeline,
                  onPressed: widget.onCollapse,
                  icon: const Icon(Icons.expand_less, size: 18),
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (widget.builder == null) {
                _laneWidth = constraints.maxWidth;
                return Scrollbar(
                  controller: _scroll,
                  thumbVisibility: true,
                  trackVisibility: true,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  notificationPredicate:
                      (n) => n.metrics.axis == Axis.horizontal,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: constraints.maxWidth * _zoom,
                      height: constraints.maxHeight - 12,
                      child: widget.child,
                    ),
                  ),
                );
              }
              final width = (constraints.maxWidth - widget.labelWidth - 8)
                  .clamp(1.0, double.infinity);
              if (width != _laneWidth &&
                  _scroll.hasClients &&
                  _scroll.offset > 0) {
                final start = _start;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  if (_fittingLoop && widget.loopRange != null) {
                    _fitLoop();
                  } else {
                    _show(_zoom, start);
                  }
                });
              }
              _laneWidth = width;
              final song = widget.minBarWidth != null;
              Widget content = AnimatedBuilder(
                animation: _scroll,
                builder: (context, _) {
                  final start =
                      _scroll.hasClients
                          ? _scroll.offset.clamp(
                                0.0,
                                _laneWidth * (_ez - 1),
                              ) /
                              (_laneWidth * _ez) *
                              widget.steps
                          : 0.0;
                  return widget.builder!(
                    TimelineView(start, start + widget.steps / _ez),
                  );
                },
              );
              if (song) {
                // Ctrl / Cmd + wheel zooms, Shift + wheel scrolls sideways:
                // the track rows' own (vertical) scrolling leaves both alone
                content = Listener(
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) _wheel(e);
                  },
                  onPointerDown: _fingerDown,
                  onPointerMove: _fingerMove,
                  onPointerUp: _fingerUp,
                  onPointerCancel: _fingerUp,
                  child: ScrollConfiguration(
                    behavior: const _SongWheelBehavior(),
                    child: content,
                  ),
                );
              }
              final height = widget.contentHeight;
              return Column(
                children: [
                  // ui-008 H.4: with a content height the scroll bar sits
                  // right under the last row, not at the bottom of the room
                  if (height == null)
                    Expanded(child: content)
                  else
                    Flexible(child: SizedBox(height: height, child: content)),
                  // A thin scroll extent drives the projection above; labels never
                  // become part of the horizontally scrolled content.
                  // (ui-008 H.4: the whole-song timeline hides it while the
                  // song fits.)
                  if (!song || _ez > 1.0001)
                  SizedBox(
                    height: DesktopTimeline.scrollBarHeight,
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      trackVisibility: true,
                      scrollbarOrientation: ScrollbarOrientation.bottom,
                      notificationPredicate:
                          (n) => n.metrics.axis == Axis.horizontal,
                      child: SingleChildScrollView(
                        key: const ValueKey('timeline-scroll'),
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: widget.labelWidth + 8 + _laneWidth * _ez,
                          height: DesktopTimeline.scrollBarHeight,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// ui-008 H.3: inside the whole-song timeline Ctrl / Cmd (zoom) are wheel
/// modifiers like Shift (sideways): a vertical list under the pointer does
/// not scroll while one of them is held.
class _SongWheelBehavior extends MaterialScrollBehavior {
  const _SongWheelBehavior();

  @override
  Set<LogicalKeyboardKey> get pointerAxisModifiers => {
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
  };
}

class DesktopSplitHandle extends StatelessWidget {
  const DesktopSplitHandle({
    super.key,
    required this.onDelta,
    required this.onReset,
    this.folded = false,
    this.onFold,
    this.foldTooltip,
    this.resizable = true,
  });
  final ValueChanged<double> onDelta;
  final VoidCallback onReset;

  /// (QA 2026-12-05) false: there is no room to resize into (one track: the
  /// list above is as low and as high as it gets). No grip, no "drag to
  /// resize", nothing to drag; the fold button stays.
  final bool resizable;

  /// ui-009 B: a 30 x 16 button beside the grip folds the list above the
  /// handle away / brings it back. Null [onFold] = no button.
  final bool folded;
  final VoidCallback? onFold;
  final String? foldTooltip;
  /// (ui-029 B: 28 on a tablet, for a finger.)
  static double get height => touchSize(16, 28);
  static const double _keyStep = 24;

  @override
  Widget build(BuildContext context) {
    final Widget handle = !resizable
        ? SizedBox(key: const ValueKey('split-handle-fixed'), height: height, width: double.infinity)
        : Semantics(
      label: L10n.of(context).workspaceResize,
      onIncrease: () => onDelta(_keyStep),
      onDecrease: () => onDelta(-_keyStep),
      child: Tooltip(
        message:
            LayoutMode.touch ? L10n.of(context).workspaceResizeHintTouch : L10n.of(context).workspaceResizeHint,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeUpDown,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragUpdate: (details) => onDelta(details.delta.dy),
            onDoubleTap: onReset,
            child: Focus(
              onKeyEvent: (_, event) {
                if (event is KeyUpEvent) return KeyEventResult.ignored;
                if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                  onDelta(-_keyStep);
                } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                  onDelta(_keyStep);
                } else if (event.logicalKey == LogicalKeyboardKey.home) {
                  onReset();
                } else {
                  return KeyEventResult.ignored;
                }
                return KeyEventResult.handled;
              },
              child: Builder(
                builder: (context) => SizedBox(
                  height: height,
                  width: double.infinity,
                  child: Center(
                    child: SizedBox(
                      width: 48,
                      child: Divider(
                        height: 2,
                        thickness: 2,
                        color: Focus.of(context).hasFocus ? LT.lime : LT.borderStrong,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final fold = onFold;
    if (fold == null) return handle;
    // The button sits over the handle, not inside it: inside, its click would
    // wait out the handle's double-click time before it counted.
    return Stack(
      alignment: Alignment.center,
      children: [
        handle,
        Transform.translate(
          // right of the 48 px grip: half the grip + 8 + half the button
          offset: const Offset(24 + 8 + 15, 0),
          child: Tooltip(
            message: foldTooltip ?? '',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('edit-tracks-fold'),
                behavior: HitTestBehavior.opaque,
                onTap: fold,
                child: TouchTarget(height: 28, child: Container(
                  width: 30,
                  height: 16,
                  decoration: BoxDecoration(
                    color: LT.surface2,
                    borderRadius: BorderRadius.circular(LTRadius.chip),
                    border: Border.all(color: LT.border),
                  ),
                  child: Icon(
                    folded ? Icons.expand_more : Icons.expand_less,
                    size: 14,
                    color: LT.t2,
                  ),
                )),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
