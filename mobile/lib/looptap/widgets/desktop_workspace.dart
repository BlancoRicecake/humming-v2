import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/tokens.dart';
import 'desktop_song_sections.dart' show TimelineZoom;
import 'shortcut_help.dart';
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
    this.groove,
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

  /// Ctrl/Cmd+G: the active track's groove sheet (groove-001).
  final VoidCallback? groove;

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
    DesktopShortcutId.groove => groove,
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
  }) : assert(child != null || builder != null);
  final DesktopTimelineMemory? memory;

  /// ui-008 C: the row above the content, built by the caller around this
  /// timeline's zoom (the arrange view's section tools). Null = the plain
  /// "Timeline" zoom row.
  final Widget Function(BuildContext context, TimelineZoom zoom)? toolbar;
  final Widget? child;
  final Widget Function(TimelineView view)? builder;
  final int steps;
  final PlaybackRange? loopRange;
  final double labelWidth;

  /// Folds the timeline to one row (the editor shows a ▾ to bring it back).
  final VoidCallback? onCollapse;

  /// The zoom row above the content and the scroll bar under it ([builder]).
  static const double headerHeight = 32;
  static const double scrollBarHeight = 14;
  @override
  State<DesktopTimeline> createState() => _DesktopTimelineState();
}

class _DesktopTimelineState extends State<DesktopTimeline> {
  final _scroll = ScrollController();
  double _zoom = 1, _laneWidth = 1;
  bool _fittingLoop = false;
  double get _maxZoom => (widget.steps / 16).clamp(4.0, 64.0);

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
      ..start =
          _scroll.hasClients && _laneWidth > 0
              ? _scroll.offset / (_laneWidth * _zoom) * widget.steps
              : 0;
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_fittingLoop && widget.loopRange != null) {
          _fitLoop();
        } else {
          _fitAll();
        }
      });
    }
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
        (start / widget.steps * _laneWidth * _zoom).clamp(
          0.0,
          _scroll.position.maxScrollExtent,
        ),
      );
      setState(() {});
    });
  }

  void _setZoom(double zoom) {
    final start =
        _scroll.hasClients
            ? _scroll.offset / (_laneWidth * _zoom) * widget.steps
            : 0.0;
    _show(zoom, start);
  }

  void _fitAll() => _show(1, 0);
  void _fitLoop() {
    final range = widget.loopRange;
    if (range != null) {
      _show(widget.steps / range.length, range.start.toDouble(), fitLoop: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ko = Localizations.localeOf(context).languageCode == 'ko';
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
                ko ? '타임라인' : 'Timeline',
                style: const TextStyle(color: LT.t2, fontSize: 12),
              ),
              // ui-001 stage 1: the shortcut hint moved to the shortcut help
              // window (F1, Ctrl/Cmd+/) and the top-bar tooltips.
              const Spacer(),
              IconButton(
                key: const ValueKey('timeline-zoom-out'),
                visualDensity: VisualDensity.compact,
                tooltip: ko ? '축소' : 'Zoom out',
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
                tooltip: ko ? '확대' : 'Zoom in',
                onPressed: _zoom < _maxZoom ? () => _setZoom(_zoom + .5) : null,
                icon: const Icon(Icons.add, size: 16),
              ),
              TextButton(
                key: const ValueKey('timeline-fit-loop'),
                onPressed: widget.loopRange == null ? null : _fitLoop,
                child: Text(
                  ko ? '반복 구간 확대' : 'Fit loop',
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
                  ko ? '전체 보기' : 'Fit',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (widget.onCollapse != null)
                IconButton(
                  key: const ValueKey('timeline-collapse'),
                  visualDensity: VisualDensity.compact,
                  tooltip: ko ? '타임라인 접기' : 'Hide timeline',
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
                final start =
                    _scroll.offset / (_laneWidth * _zoom) * widget.steps;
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
              return Column(
                children: [
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _scroll,
                      builder: (context, _) {
                        final start =
                            _scroll.hasClients
                                ? _scroll.offset.clamp(
                                      0.0,
                                      _laneWidth * (_zoom - 1),
                                    ) /
                                    (_laneWidth * _zoom) *
                                    widget.steps
                                : 0.0;
                        return widget.builder!(
                          TimelineView(start, start + widget.steps / _zoom),
                        );
                      },
                    ),
                  ),
                  // A thin scroll extent drives the projection above; labels never
                  // become part of the horizontally scrolled content.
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
                          width: widget.labelWidth + 8 + _laneWidth * _zoom,
                          height: 14,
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

/// Phone / tablet: the handle between the track list and the editing pad.
/// A finger-sized strip (28 px tall) with a visible grip; drag up/down,
/// double-tap to go back to the default split.
class PhoneSplitHandle extends StatelessWidget {
  const PhoneSplitHandle({
    super.key,
    required this.onDelta,
    required this.onEnd,
    required this.onReset,
  });
  final ValueChanged<double> onDelta;
  final VoidCallback onEnd;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final ko = Localizations.localeOf(context).languageCode == 'ko';
    return Semantics(
      label: ko ? '트랙과 편집 영역 크기 조절' : 'Resize tracks and editor',
      hint:
          ko ? '위아래로 끌기 · 두 번 눌러 초기화' : 'Drag up or down · double-tap to reset',
      child: GestureDetector(
        key: const ValueKey('phone-split-handle'),
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) => onDelta(d.delta.dy),
        onVerticalDragEnd: (_) => onEnd(),
        onDoubleTap: onReset,
        child: SizedBox(
          height: 28,
          width: double.infinity,
          child: Center(
            child: Container(
              width: 56,
              height: 5,
              decoration: BoxDecoration(
                color: LT.borderStrong,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopSplitHandle extends StatelessWidget {
  const DesktopSplitHandle({
    super.key,
    required this.onDelta,
    required this.onReset,
  });
  final ValueChanged<double> onDelta;
  final VoidCallback onReset;
  static const double height = 14;
  static const double _keyStep = 24;

  @override
  Widget build(BuildContext context) {
    final ko = Localizations.localeOf(context).languageCode == 'ko';
    return Semantics(
      label: ko ? '작업 영역 크기 조절' : 'Resize workspace',
      onIncrease: () => onDelta(_keyStep),
      onDecrease: () => onDelta(-_keyStep),
      child: Tooltip(
        message:
            ko
                ? '위아래로 끌어 크기 조절 · 두 번 클릭해 초기화'
                : 'Drag to resize · Double-click to reset',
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
  }
}
