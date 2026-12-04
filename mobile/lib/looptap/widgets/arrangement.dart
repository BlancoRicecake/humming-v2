// LoopTap — arrangement strip + sweeping playhead (README §4.3, timeline.jsx).
// One row per track: a fixed label column + a shared musical-time viewport. The
// strip fills its space, or scrolls when there are more rows than fit. A white
// playhead line sweeps across all lanes.
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kDoubleTapSlop, kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';
import '../music/theory.dart';
import '../music/audition.dart';
import '../music/timeline_view.dart';
import '../input_kind.dart';
import '../layout_mode.dart';
import 'desktop_song_sections.dart' show SongSectionBand;
import 'timeline_ruler.dart';
import 'touch_target.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';

class VocalClipDrag {
  const VocalClipDrag(this.trackId, this.clipIndex, this.clip);
  final String trackId;
  final int clipIndex;
  final VocalClip clip;
}

class PitchRange {
  const PitchRange(this.min, this.max);
  final int min;
  final int max;
}

/// ui-008 A: one section instance on the whole-song timeline (a section
/// repeated n times is n spans). [start] and [steps] are song steps.
class SongSpan {
  const SongSpan({
    required this.section,
    required this.index,
    required this.repeat,
    required this.start,
    required this.steps,
    required this.active,
  });
  final Section section;

  /// The section's position in the song.
  final int index;

  /// 0 for the first time the section plays, 1 for its first repeat ...
  final int repeat;
  final int start, steps;

  /// The section being edited.
  final bool active;
  int get end => start + steps;

  /// The section instance under song step [step] (the last one past the end).
  static SongSpan? at(List<SongSpan> spans, double step) {
    for (final s in spans) {
      if (step < s.end) return s;
    }
    return spans.isEmpty ? null : spans.last;
  }
}

/// ui-008 F (desktop): the track rows' names and their menu. With this set a
/// row reads "track name / instrument", has the ⋮ menu (also on a right-click
/// of its name) and fades while muted. Null = the phone rows, as before.
class TrackRowTools {
  const TrackRowTools({
    required this.names,
    required this.renaming,
    required this.onRename,
    required this.hasInstrument,
    required this.onInstrument,
    required this.onDuplicate,
    required this.onClear,
    required this.onDelete,
    required this.hint,
    this.locked = false,
  });

  /// Track id -> the name to show.
  final Map<String, String> names;

  /// The track being renamed in place (null = none).
  final ValueNotifier<String?> renaming;

  /// A blank [name] goes back to the kind's default name.
  final void Function(String id, String name) onRename;
  final bool Function(String id) hasInstrument;
  final ValueChanged<String> onInstrument, onDuplicate, onClear, onDelete;

  /// The row tooltip's last line (how to open the note editor).
  final String hint;

  /// Song preview / recording: the menu's changes are off.
  final bool locked;
}

/// One span of a lane: [data] drawn [start] steps into the timeline, [steps]
/// long. [dim] = not the edited section. [live] (vocal lanes) = the span the
/// clip-drag layer draws itself, so the painter leaves it out.
class _LaneSpan {
  const _LaneSpan(this.data, this.start, this.steps, {this.dim = false, this.live = false});
  final TrackData data;
  final int start, steps;
  final bool dim, live;
}

const double _defaultLabelW = 220;
const double _gap = 8;
const double _rowGap = 3;
const double _addTrackH = 30;

class Arrangement extends StatelessWidget {
  const Arrangement({
    super.key,
    required this.section,
    required this.tracks,
    required this.activeId,
    required this.mutes,
    required this.onSelect,
    required this.onToggleMute,
    required this.playStep,
    required this.steps,
    required this.ranges,
    this.onSeek,
    this.onAddTrack,
    this.onReorder,
    this.onMoveClip,
    this.onConvertClip,
    this.playing = false,
    this.solos = const {},
    this.bypassSolo = false,
    this.onToggleSolo,
    this.loopRange,
    this.view,
    this.labelWidth = _defaultLabelW,
    this.onLabelWidthChanged,
    this.instrumentNames = const {},
    this.sectionBand,
    this.soloHeader,
    this.headerActions = const [],
    this.onLoopRange,
    this.loopRangeEnabled = true,
    this.rowHeight = _rowH,
    this.minRowHeight,
    this.onOpenTrack,
    this.onDeleteTrack,
    this.song,
    this.playOffset = 0,
    this.onLanePress,
    this.bandLeading,
    this.tools,
    this.thinHeader,
    this.firstRowNote,
    this.thinLabel,
    this.showHeader = true,
    this.touchRows = false,
    this.addTrackHeight = _addTrackH,
    this.phoneNames,
    this.onLabelLongPress,
  });

  /// ui-020 G (phone): track id -> the name the desktop shows (Melody, Bass,
  /// Drums, Sample Pad, Vocal, or the user's own). With this a row reads
  /// "name / instrument" (a vocal lane: the name alone). Null = the old
  /// phone rows ("instrument / track kind").
  final Map<String, String>? phoneNames;

  /// ui-020 C (phone): a long press on a track's name (the track window).
  final ValueChanged<String>? onLabelLongPress;

  /// ui-020 C (phone arrange view): false = no header row at all (no "Tracks"
  /// label, no ruler): the rows start at the top.
  final bool showHeader;

  /// ui-020 C (phone arrange view): the Solo and mute buttons of a row are
  /// 36 px wide and as tall as the row (40): finger-sized, and the 170 px
  /// label still has room for a name like "Sample Pad".
  final bool touchRows;

  /// The "+ Track" footer's height (ui-020 C: 40 on the phone).
  final double addTrackHeight;

  /// ui-009 A (desktop edit view): the thin track list. Non-null = a one-line
  /// 28 px header ([thinLabel] over the names, [thinHeader] over the lanes)
  /// with no section band and no ruler, and one-line 26 px rows.
  final Widget? thinHeader, thinLabel;

  /// ui-006 D: a note drawn just under the first track row, over the lane
  /// area (the "double-click the row" bubble of an empty editor's first
  /// track). It takes no clicks.
  final Widget? firstRowNote;
  bool get _thin => thinHeader != null;

  /// The thin header's height.
  static const double thinHeaderHeight = 28;

  /// A thin row's height: 23 px (26 with the gap under it: WO-04 "트랙 줄
  /// 높이 26, 안쪽 줄 22"), or more when the text is larger.
  /// (ui-029 B: 33 on a tablet, 36 with the gap, for a finger.)
  static double thinRowHeightFor(TextScaler scaler) =>
      math.max(LayoutMode.touch ? 33.0 : 23.0, scaler.scale(13) * 1.4 + 4);

  /// ui-008 F (desktop): track names, the row menu, the muted look.
  final TrackRowTools? tools;

  /// ui-008 B: fixed at the right end of the label column, level with the
  /// section band (the add-section button: it never scrolls with the band).
  final Widget? bandLeading;

  /// ui-008 A (desktop arrange view): non-null = the lanes show the whole
  /// song, one span per section instance in song order, and [section] is the
  /// edited one. [steps], [view], [loopRange] and seeks are then in song
  /// steps; [playStep] + [playOffset] is the playhead's song step. Null = one
  /// section, as before.
  final List<SongSpan>? song;
  final double playOffset;

  /// A press on the lane area: the timeline step under it (null = on the
  /// label column). Reported before the row's own click / double-click.
  final ValueChanged<double?>? onLanePress;

  /// 2026-11-12 (desktop edit view): non-null = the rows share the lane area's
  /// height, each between this and [rowHeight], so the tracks stay in view
  /// while the timeline / editor split moves. Below the two-line height a
  /// row shows the track name only. Null = fixed [rowHeight] rows.
  final double? minRowHeight;

  /// The header above the lanes when a section band is shown (desktop).
  /// (The band, 4, the ruler's 16. ui-029 B: the band is higher on a
  /// tablet.)
  static double get bandHeaderHeight => SongSectionBand.height + 20;

  /// Row height limits for [min] .. [max] at this text scale (a row never
  /// gets shorter than its text).
  static ({double lo, double hi, double twoLine}) fitRowLimits(
    TextScaler scaler, {
    required double min,
    required double max,
  }) {
    final twoLine = (scaler.scale(12) + scaler.scale(10)) * 1.5 + 6;
    final lo = math.max(min, scaler.scale(12) * 1.5 + 6);
    return (lo: lo, hi: math.max(math.max(max, twoLine), lo), twoLine: twoLine);
  }

  /// A fixed row's height: [rowHeight], or more when the text is larger.
  static double fixedRowHeightFor(TextScaler scaler, double rowHeight) =>
      ((scaler.scale(12) + scaler.scale(10)) * 1.5 + 6).clamp(rowHeight, double.infinity);

  /// The lane area's height with [tracks] rows of [rowHeight] (and the add
  /// track footer).
  static double lanesHeightFor(int tracks, double rowHeight, {required bool addTrack}) =>
      tracks * (rowHeight + _rowGap) + (addTrack ? _rowGap + _addTrackH : 0);

  /// ui-001 stage 3: track row height (the desktop arrange view uses 64).
  final double rowHeight;

  /// ui-001 stage 3 (desktop arrange view): double-click a track row = edit
  /// that track. A single click still selects at once (no double-tap wait).
  final ValueChanged<String>? onOpenTrack;
  final ValueChanged<String>? onDeleteTrack;

  /// ui-001 stage 2 (desktop): the section band drawn in the top 16 px of a
  /// 36 px header row, above a 16 px ruler that sets the loop range by drag
  /// ([onLoopRange]). [soloHeader] (only while a Solo is active) and
  /// [headerActions] sit in the label column. Null band = the phone 28 px row.
  final Widget? sectionBand;
  final Widget? soloHeader;
  final List<Widget> headerActions;
  final ValueChanged<PlaybackRange>? onLoopRange;

  /// False while recording / counting in / previewing the song.
  final bool loopRangeEnabled;

  final Section section;
  final TimelineView? view;
  TimelineView get visible => view ?? TimelineView(0, steps.toDouble());
  final double labelWidth;
  final ValueChanged<double>? onLabelWidthChanged;
  final Map<String, String> instrumentNames;

  /// Ordered track metas to render (base 6 + added instances).
  final List<TrackMeta> tracks;
  final String activeId;
  final Map<String, bool> mutes;
  final Set<String> solos;
  final bool bypassSolo;
  final ValueChanged<String>? onToggleSolo;
  final PlaybackRange? loopRange;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onToggleMute;

  /// The play head position, as a listenable so that moving it repaints only
  /// the head — not the reorderable lane list under it (audit C22).
  final ValueListenable<double> playStep;
  final int steps;
  final Map<String, PitchRange> ranges;

  /// Scrub the playhead by dragging across the lanes (null = read-only).
  final ValueChanged<double>? onSeek;

  /// Open the add-track picker (footer button); null hides it (song-preview).
  final VoidCallback? onAddTrack;

  /// Long-press-drag reorder of the rows; null disables (song-preview).
  final void Function(int oldIndex, int newIndex)? onReorder;

  /// Hold-and-drag a vocal/audio clip chunk along its lane to retime it
  /// ([newStartStep]); null disables. The chunk snaps to other chunks' edges and
  /// the playhead.
  final void Function(String trackId, int clipIndex, int newStartStep)?
  onMoveClip;

  /// Whether the transport is playing — the reorder slow-mo is skipped while
  /// playing so the global timeDilation never dips the music tempo.
  final bool playing;
  final void Function(VocalClipDrag clip, String targetTrack)? onConvertClip;

  static const double _rowH = 44.0;

  static final TrackData _noData = TrackData();

  /// Whole-song mode: track [m]'s data in every section instance. The edited
  /// section's first instance of a vocal lane is left to the clip-drag layer.
  List<_LaneSpan>? _spansFor(TrackMeta m) {
    final all = song;
    if (all == null) return null;
    final drag = m.kind == TrackKind.vocal && onMoveClip != null;
    return [
      for (final s in all)
        _LaneSpan(
          s.section.tracks[m.id] ?? _noData,
          s.start,
          s.steps,
          dim: !s.active,
          live: drag && s.active && s.repeat == 0,
        ),
    ];
  }

  /// The edited section's first instance (whole-song mode).
  SongSpan? get _liveSpan {
    for (final s in song ?? const <SongSpan>[]) {
      if (s.active && s.repeat == 0) return s;
    }
    return null;
  }

  _Row _rowFor(int i, {bool compact = false}) {
    final m = tracks[i];
    return _Row(
      compact: compact,
      meta: m,
      labelWidth: labelWidth,
      view: visible,
      instrument: instrumentNames[m.id],
      data: section.tracks[m.id] ?? TrackData(),
      spans: _spansFor(m),
      selected: m.id == activeId,
      muted: mutes[m.id] ?? false,
      audible: trackIsAudible(m.id, mutes, solos, bypassSolo: bypassSolo),
      solo: solos.contains(m.id),
      onToggleSolo: onToggleSolo == null ? null : () => onToggleSolo!(m.id),
      onSelect: () => onSelect(m.id),
      onDelete: onDeleteTrack == null ? null : () => onDeleteTrack!(m.id),
      onToggleMute: () => onToggleMute(m.id),
      steps: steps,
      range: ranges[m.id],
      onConvertClip: onConvertClip,
      // long-press the label chip to drag-reorder (null = disabled).
      reorderIndex: onReorder == null ? null : i,
      playStep: playStep,
      onMoveClip:
          onMoveClip == null ? null : (ci, st) => onMoveClip!(m.id, ci, st),
      onOpen: onOpenTrack == null ? null : () => onOpenTrack!(m.id),
      liveSpan: _liveSpan,
      tools: tools,
      oneLine: _thin,
      touch: touchRows,
      phoneName: phoneNames == null ? null : phoneNames![m.id] ?? m.label,
      onLongPress: onLabelLongPress == null ? null : () => onLabelLongPress!(m.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final fit =
        minRowHeight == null
            ? null
            : fitRowLimits(scaler, min: minRowHeight!, max: rowHeight);
    final fixedRowHeight = _thin ? thinRowHeightFor(scaler) : fixedRowHeightFor(scaler, rowHeight);
    Widget lanesAt(double rowHeight, {bool compact = false}) {
    // Playhead spans only the actual lanes (not the empty space / footer below).
    final lanesHeight = tracks.length * (rowHeight + _rowGap);
    return ClipRect(
      child: LayoutBuilder(builder: (context, box) => Listener(
        // ui-008 A: which section a click on a lane is in (the row's own
        // click / double-click follows)
        onPointerDown: onLanePress == null ? null : (e) {
          final x = e.localPosition.dx - labelWidth - _gap;
          final width = box.maxWidth - labelWidth - _gap;
          onLanePress!(x < 0 || width <= 0 || e.localPosition.dy > lanesHeight ? null : visible.stepAt(x / width));
        },
        child: Stack(
        children: [
          // Fixed-height rows in a reorderable list — long-press a label chip to
          // drag it up/down; the others animate out of the way. The "+ Track"
          // footer sits right under the last chip (non-reorderable).
          ReorderableListView.builder(
            padding: EdgeInsets.zero,
            buildDefaultDragHandles: false,
            itemCount: tracks.length,
            onReorderItem: onReorder ?? (_, __) {},
            // Flutter hardcodes the reorder animation at 250ms with no knob, so we
            // slow it ~25% (×1.33) for the duration of the drag, restoring normal
            // speed on drop. timeDilation is global, so we only apply it while
            // stopped — never dipping the music tempo during playback.
            onReorderStart: (_) {
              if (!playing) timeDilation = 1.33;
            },
            onReorderEnd: (_) => timeDilation = 1.0,
            proxyDecorator:
                (child, index, anim) =>
                    Material(type: MaterialType.transparency, child: child),
            footer:
                onAddTrack == null
                    ? null
                    : _AddTrackRow(onTap: onAddTrack!, labelWidth: labelWidth, height: addTrackHeight),
            itemBuilder:
                (context, i) => Padding(
                  key: ValueKey(tracks[i].id),
                  padding: EdgeInsets.only(bottom: _rowGap),
                  child: SizedBox(height: rowHeight, child: _rowFor(i, compact: compact)),
                ),
          ),
          if (firstRowNote != null && tracks.isNotEmpty)
            Positioned(
              left: labelWidth + _gap + 8,
              top: rowHeight + 2,
              child: IgnorePointer(child: firstRowNote!),
            ),
          // ui-008 A: the edited section's tint and the section boundaries
          if (song != null)
            Positioned(
              left: labelWidth + _gap,
              right: 0,
              top: 0,
              height: lanesHeight,
              child: IgnorePointer(
                child: CustomPaint(
                  key: const ValueKey('song-spans'),
                  painter: _SongSpansPainter(view: visible, spans: song!),
                ),
              ),
            ),
          // playhead spanning the lane area — draggable to scrub when onSeek is set.
          Positioned(
            left: labelWidth + _gap,
            right: 0,
            top: 0,
            height: lanesHeight,
            child: LayoutBuilder(
              builder: (context, c) {
                void seek(Offset p) =>
                    onSeek?.call(visible.stepAt(p.dx / c.maxWidth));
                // Only the head listens to the clock, so the lane list below is
                // not rebuilt every frame (audit C22).
                final line = ValueListenableBuilder<double>(
                  valueListenable: playStep,
                  builder:
                      (context, local, _) {
                        final ps = local + playOffset;
                        return Stack(
                        children: [
                          if (loopRange != null)
                            Positioned(
                              left:
                                  visible
                                      .fraction(loopRange!.start)
                                      .clamp(0.0, 1.0) *
                                  c.maxWidth,
                              width:
                                  (visible
                                          .fraction(loopRange!.end)
                                          .clamp(0.0, 1.0) -
                                      visible
                                          .fraction(loopRange!.start)
                                          .clamp(0.0, 1.0)) *
                                  c.maxWidth,
                              top: 0,
                              bottom: 0,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: LT.lime.withValues(alpha: .06),
                                    border: Border.symmetric(
                                      vertical: BorderSide(
                                        color: LT.lime.withValues(alpha: .5),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (ps >= visible.start && ps < visible.end)
                            Positioned(
                              key: const ValueKey('timeline-playhead'),
                              left: visible.fraction(ps) * c.maxWidth,
                              top: 0,
                              bottom: 0,
                              child: Container(
                                width: 2,
                                decoration: BoxDecoration(
                                  color: LT.t1.withValues(alpha: 0.9),
                                  boxShadow: [
                                    BoxShadow(color: LT.t1, blurRadius: 6),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                      },
                );
                if (onSeek == null) return IgnorePointer(child: line);
                // Horizontal drag scrubs; taps still fall through to lane rows
                // (translucent) so tapping a lane keeps selecting its track.
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  // (ui-029 C: two fingers move the timeline: nothing is
                  // scrubbed under them)
                  onHorizontalDragStart: (d) {
                    if (InputKind.instance.fingers < 2) seek(d.localPosition);
                  },
                  onHorizontalDragUpdate: (d) {
                    if (InputKind.instance.fingers < 2) seek(d.localPosition);
                  },
                  child: line,
                );
              },
            ),
          ),
        ],
      ),
      )),
    );
    }
    final lanes =
        fit == null
            ? lanesAt(fixedRowHeight)
            : LayoutBuilder(
              builder: (context, c) {
                // whole px rows that share the lane area (less the add
                // track row under them)
                final room =
                    c.maxHeight -
                    (onAddTrack == null ? 0 : _rowGap + _addTrackH);
                final row =
                    tracks.isEmpty
                        ? fit.hi
                        : (room / tracks.length - _rowGap)
                            .floorToDouble()
                            .clamp(fit.lo, fit.hi);
                return lanesAt(row, compact: row < fit.twoLine);
              },
            );
    final labelRow = Row(
      children: [
        Expanded(
          child: Text(
            L10n.of(context).arrangeHeaderTracks,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: LT.t2),
          ),
        ),
        ...headerActions,
        if (onLabelWidthChanged != null)
          Tooltip(
            message:
                L10n.of(context).arrangeResizeLabels,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                key: const ValueKey('track-label-resize'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate:
                    (d) => onLabelWidthChanged!(
                      labelWidth + d.delta.dx,
                    ),
                child: SizedBox(
                  width: touchSize(16, 28),
                  height: 28,
                  child: const Icon(
                    Icons.drag_indicator,
                    size: 13,
                    color: LT.t3,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    final ruler = TimelineRuler(
      view: visible,
      steps: steps,
      loopRange: loopRange,
      onSeek: onSeek,
      onRange: sectionBand == null ? null : onLoopRange,
      rangeEnabled: loopRangeEnabled,
    );
    final header =
        _thin
            ? SizedBox(
              key: const ValueKey('arrangement-thin-header'),
              height: thinHeaderHeight,
              child: Row(
                children: [
                  SizedBox(width: labelWidth, child: thinLabel),
                  const SizedBox(width: _gap),
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: thinHeader)),
                ],
              ),
            )
            : sectionBand == null
            ? SizedBox(
              height: 28,
              child: Row(
                children: [
                  SizedBox(width: labelWidth, child: labelRow),
                  const SizedBox(width: _gap),
                  Expanded(child: ruler),
                ],
              ),
            )
            : SizedBox(
              key: const ValueKey('arrangement-header'),
              height: bandHeaderHeight,
              child: Row(
                children: [
                  SizedBox(
                    width: labelWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: SongSectionBand.height,
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: soloHeader ?? const SizedBox.shrink(),
                                ),
                              ),
                              if (bandLeading != null) bandLeading!,
                            ],
                          ),
                        ),
                        Expanded(child: ClipRect(child: OverflowBox(maxHeight: 28, child: labelRow))),
                      ],
                    ),
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: Column(
                      children: [
                        sectionBand!,
                        const SizedBox(height: 4),
                        Expanded(child: ruler),
                      ],
                    ),
                  ),
                ],
              ),
            );
    if (!showHeader) return lanes;
    return Column(
      children: [
        header,
        Expanded(child: lanes),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.meta,
    required this.data,
    required this.selected,
    required this.muted,
    required this.onSelect,
    required this.onToggleMute,
    required this.steps,
    required this.range,
    required this.playStep,
    required this.labelWidth,
    required this.view,
    this.instrument,
    this.reorderIndex,
    this.solo = false,
    this.audible = true,
    this.onToggleSolo,
    this.onMoveClip,
    this.onConvertClip,
    this.onOpen,
    this.onDelete,
    this.compact = false,
    this.spans,
    this.liveSpan,
    this.tools,
    this.oneLine = false,
    this.touch = false,
    this.phoneName,
    this.onLongPress,
  });

  final TrackRowTools? tools;

  /// ui-020 G (phone): the track's name as the desktop shows it.
  final String? phoneName;

  /// ui-020 C (phone): a long press on the name.
  final VoidCallback? onLongPress;

  /// ui-020 C (phone): finger-sized Solo and mute buttons.
  final bool touch;

  /// ui-009 A: a thin row: the track's name and its instrument on one line.
  final bool oneLine;

  /// ui-008 F: the row menu (the ⋮ button and a right-click on the name).
  List<Widget> _menu(BuildContext context, TrackRowTools t) {
    final l = L10n.of(context);
    final id = meta.id;
    MenuItemButton item(String key, IconData icon, String label, VoidCallback? onTap, {Color? color, String? keys}) => MenuItemButton(
      key: ValueKey('track-menu-$key-$id'),
      leadingIcon: Ms(icon, size: 18, color: onTap == null ? LT.t3 : color ?? LT.t2),
      trailingIcon: keys == null || !InputKind.instance.keys ? null : Text(keys, style: LTType.mono(size: 11, color: LT.t3)),
      onPressed: onTap,
      child: Text(label, style: color == null || onTap == null ? null : TextStyle(color: color)),
    );
    VoidCallback? unlessLocked(VoidCallback f) => t.locked ? null : f;
    return [
      item('rename', Icons.edit_outlined, l.trackMenuRename, unlessLocked(() => t.renaming.value = id), keys: 'F2'),
      if (t.hasInstrument(id)) item('instrument', Icons.piano, l.trackMenuInstrument, unlessLocked(() => t.onInstrument(id))),
      item('duplicate', Icons.copy_outlined, l.trackMenuDuplicate, unlessLocked(() => t.onDuplicate(id))),
      const Divider(height: 9),
      item('clear', Icons.backspace_outlined, l.trackMenuClear, unlessLocked(() => t.onClear(id))),
      item('delete', Icons.delete_outline, l.trackMenuDelete, unlessLocked(() => t.onDelete(id)), color: LT.danger),
    ];
  }

  /// ui-008 A (whole-song mode): the lane's spans, and the edited section's
  /// first instance (where clips can be dragged). Null = [data] alone.
  final List<_LaneSpan>? spans;
  final SongSpan? liveSpan;

  /// A short row: the track name only (no second line).
  final bool compact;

  /// Double-click on the row (null = off).
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;
  final TrackMeta meta;
  final double labelWidth;
  final TimelineView view;
  final String? instrument;
  final TrackData data;
  final bool selected;
  final bool muted;
  final bool solo, audible;
  final VoidCallback? onToggleSolo;
  final VoidCallback onSelect;
  final VoidCallback onToggleMute;
  final int steps;
  final PitchRange? range;

  /// Index in the reorderable list; non-null → the chip is a long-press drag
  /// handle for reordering.
  final int? reorderIndex;

  /// Only read at drag time (to snap a clip to the head) — never in build.
  final ValueListenable<double> playStep;
  final void Function(int clipIndex, int newStartStep)? onMoveClip;
  final void Function(VocalClipDrag clip, String targetTrack)? onConvertClip;

  @override
  Widget build(BuildContext context) {
    final t = tools;
    // ui-008 F (desktop): the track's name large, its instrument small (a
    // vocal lane has none). Phones keep "instrument / track kind".
    final phone = phoneName;
    final name =
        t != null
            ? t.names[meta.id] ?? meta.label
            : phone ?? data.label ?? instrument ?? meta.label;
    final detail =
        t != null || phone != null
            ? (meta.kind == TrackKind.vocal ? '' : instrument ?? '')
            : instrument != null && instrument != name
            ? instrument!
            : meta.label;
    Widget chipWith(MenuController? menu) {
    Widget chip = Tooltip(
      // (ui-020: the phone row says both itself, and its long press opens
      // the track window, not a tooltip)
      // (ui-029 C: on a tablet the long press moves the row: no tooltip)
      message: phone != null || (LayoutMode.touch && reorderIndex != null) ? '' : t == null ? '$name\n$detail' : '${detail.isEmpty ? name : '$name · $detail'}\n${t.hint}',
      waitDuration: t == null ? Duration.zero : const Duration(milliseconds: 700),
      child: Container(
        key: ValueKey('track-label-${meta.id}'),
        width: labelWidth,
        padding: touch ? const EdgeInsets.only(left: 6) : const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? meta.color.withValues(alpha: 0.12) : LT.surface,
          borderRadius: BorderRadius.circular(LTRadius.chip),
          border: Border.all(color: selected ? meta.color : LT.border),
        ),
        child: Row(
          children: [
            if (reorderIndex != null) ...[
              Icon(
                Icons.drag_indicator,
                size: 11,
                color: LT.t3.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 1),
            ],
            Ms(meta.icon, size: touch ? 14 : 11, color: selected || touch ? meta.color : LT.t2),
            SizedBox(width: touch ? 6 : 5),
            if (oneLine && t != null)
              Expanded(
                child: ValueListenableBuilder<String?>(
                  valueListenable: t.renaming,
                  builder:
                      (context, renaming, _) =>
                          renaming == meta.id
                              ? _TrackRenameField(
                                initial: name,
                                onDone: (typed) {
                                  t.renaming.value = null;
                                  if (typed != null && typed.trim() != name) {
                                    t.onRename(meta.id, typed.trim());
                                  }
                                },
                              )
                              : Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      name,
                                      key: ValueKey('track-name-${meta.id}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: LTType.inter(
                                        size: 12,
                                        weight: FontWeight.w800,
                                        color: selected ? LT.t1 : LT.t2,
                                      ),
                                    ),
                                  ),
                                  if (detail.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        detail,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: LTType.inter(size: 10, color: LT.t3),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                ),
              )
            else
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (t != null)
                    ValueListenableBuilder<String?>(
                      valueListenable: t.renaming,
                      builder:
                          (context, renaming, _) =>
                              renaming == meta.id
                                  ? _TrackRenameField(
                                    initial: name,
                                    onDone: (typed) {
                                      t.renaming.value = null;
                                      if (typed != null && typed.trim() != name) {
                                        t.onRename(meta.id, typed.trim());
                                      }
                                    },
                                  )
                                  : Text(
                                    name,
                                    key: ValueKey('track-name-${meta.id}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: LTType.inter(
                                      size: 13,
                                      weight: FontWeight.w800,
                                      color: selected ? LT.t1 : LT.t2,
                                    ),
                                  ),
                    )
                  else
                  Text(
                    name,
                    key: ValueKey('track-name-${meta.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(
                      size: 12,
                      weight: FontWeight.w700,
                      color: selected ? LT.t1 : LT.t2,
                    ),
                  ),
                  if (detail != name && detail.isNotEmpty && !compact)
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 10, color: LT.t3),
                    ),
                ],
              ),
            ),
            if (onToggleSolo != null)
              Tooltip(
                message: L10n.of(context).mixerSolo,
                child: GestureDetector(
                  key: ValueKey('solo-${meta.id}'),
                  onTap: onToggleSolo,
                  behavior: HitTestBehavior.opaque,
                  // (ui-029 B: the desktop row on a tablet: 44 wide, the
                  // row's height)
                  child: SizedBox(
                    width: touch ? 36 : touchSize(22),
                    height: touch || LayoutMode.touch ? double.infinity : 32,
                    child: Center(
                      child: Text(
                        'S',
                        style: TextStyle(
                          fontSize: touch ? 13 : 12,
                          fontWeight: FontWeight.w800,
                          color: solo ? LT.lime : LT.t3,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (t == null && touch)
              Tooltip(
                message: L10n.of(context).mixerMute,
                child: GestureDetector(
                  key: ValueKey('mute-${meta.id}'),
                  onTap: onToggleMute,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 36,
                    height: double.infinity,
                    child: Center(
                      child: Ms(
                        muted ? LtIcons.volumeOff : LtIcons.volumeUp,
                        size: 16,
                        color: muted ? LT.danger : LT.t2,
                      ),
                    ),
                  ),
                ),
              )
            else if (t == null)
            GestureDetector(
              key: ValueKey('mute-${meta.id}'),
              onTap: onToggleMute,
              behavior: HitTestBehavior.opaque,
              child: Ms(
                muted ? LtIcons.volumeOff : LtIcons.volumeUp,
                size: 11,
                color: muted ? LT.t3 : LT.t2,
              ),
            )
            else ...[
              Tooltip(
                message: L10n.of(context).inspectorMute,
                child: GestureDetector(
                  key: ValueKey('mute-${meta.id}'),
                  onTap: onToggleMute,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: touchSize(22),
                    height: LayoutMode.touch ? double.infinity : 32,
                    child: Center(
                      child: Ms(
                        muted ? LtIcons.volumeOff : LtIcons.volumeUp,
                        size: 13,
                        color: muted ? LT.danger : LT.t2,
                      ),
                    ),
                  ),
                ),
              ),
              if (menu != null)
                Tooltip(
                  message: L10n.of(context).trackMenuTip,
                  child: GestureDetector(
                    key: ValueKey('track-menu-${meta.id}'),
                    onTap: () => menu.isOpen ? menu.close() : menu.open(),
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      width: touchSize(22),
                      height: LayoutMode.touch ? double.infinity : 32,
                      child: const Center(child: Ms(Icons.more_vert, size: 15, color: LT.t2)),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
    // long-press the chip → start a reorder drag.
    if (reorderIndex != null) {
      chip = ReorderableDelayedDragStartListener(
        index: reorderIndex!,
        child: chip,
      );
    } else if (onLongPress != null) {
      // ui-020 C (phone): the track window
      chip = GestureDetector(onLongPress: onLongPress, child: chip);
    }
    return chip;
    }

    Widget chip;
    if (t != null) {
      // ui-008 F: the ⋮ button and a right-click on the name open one menu
      chip = MenuAnchor(
        style: const MenuStyle(
          backgroundColor: WidgetStatePropertyAll(LT.surface),
          side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
        ),
        menuChildren: _menu(context, t),
        builder:
            (_, controller, _) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onSecondaryTapDown: (details) => controller.open(position: details.localPosition),
              child: chipWith(controller),
            ),
      );
    } else {
      chip = chipWith(null);
    }
    if (t == null && onDelete != null) {
      chip = MenuAnchor(
        menuChildren: [
          MenuItemButton(key: ValueKey('delete-track-${meta.id}'),
            leadingIcon: const Icon(Icons.delete_outline, color: LT.danger),
            onPressed: onDelete,
            child: Text(L10n.of(context).trackMenuDelete)),
        ],
        builder: (_, controller, child) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onSecondaryTapDown: (details) => controller.open(position: details.localPosition),
          child: child,
        ),
        child: chip,
      );
    }
    final open = onOpen;
    Widget tapArea({required Widget child}) =>
        open == null
            ? GestureDetector(onTap: onSelect, behavior: HitTestBehavior.opaque, child: child)
            : _RowClicks(
              key: ValueKey('track-row-${meta.id}'),
              onClick: onSelect,
              onDouble: open,
              child: child,
            );
    final row = tapArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          chip,
          const SizedBox(width: _gap),
          // lane (fills the row height)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: audible ? LT.bg : LT.surface3,
                borderRadius: BorderRadius.circular(LTRadius.chip),
                border: Border.all(
                  color:
                      selected ? meta.color.withValues(alpha: 0.4) : LT.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child:
                  spans != null
                      ? _songLane()
                      : (meta.kind == TrackKind.vocal && onMoveClip != null)
                      ? _VocalLane(
                        meta: meta,
                        view: view,
                        data: data,
                        steps: steps,
                        playStep: playStep,
                        onMove: onMoveClip!,
                        canConvert: onConvertClip != null,
                      )
                      : CustomPaint(
                        painter: _LanePainter(
                          meta: meta,
                          view: view,
                          data: data,
                          steps: steps,
                          range: range,
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
    // ui-008 F.5 (desktop): a muted track's whole row is faded
    final shown = t != null && muted ? Opacity(opacity: .5, child: row) : row;
    if (onConvertClip == null || meta.kind != TrackKind.pitched) return shown;
    return _convertTarget(shown);
  }

  /// ui-008 A: the whole song in one lane. Every section instance is painted
  /// in place; on a vocal lane the edited section's first instance is the
  /// usual clip-drag layer, laid over its own part of the lane.
  Widget _songLane() {
    final painted = CustomPaint(
      painter: _LanePainter(
        meta: meta,
        view: view,
        data: data,
        steps: steps,
        range: range,
        spans: spans,
      ),
      child: const SizedBox.expand(),
    );
    final live = liveSpan;
    if (meta.kind != TrackKind.vocal || onMoveClip == null || live == null) {
      return painted;
    }
    final from = math.max(view.start, live.start.toDouble());
    final to = math.min(view.end, live.end.toDouble());
    if (to <= from) return painted;
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          Positioned.fill(child: painted),
          Positioned(
            left: view.fraction(from) * c.maxWidth,
            width: (to - from) / view.length * c.maxWidth,
            top: 0,
            bottom: 0,
            child: _VocalLane(
              meta: meta,
              // the same projection, in the section's own steps
              view: TimelineView(from - live.start, to - live.start),
              data: data,
              steps: live.steps,
              playStep: playStep,
              onMove: onMoveClip!,
              canConvert: onConvertClip != null,
              grid: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _convertTarget(Widget row) {
    return DragTarget<VocalClipDrag>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onConvertClip!(details.data, meta.id),
      builder:
          (_, candidates, _) => DecoratedBox(
            decoration: BoxDecoration(
              border:
                  candidates.isEmpty
                      ? null
                      : Border.all(color: meta.color, width: 2),
            ),
            child: row,
          ),
    );
  }
}

/// ui-008 F.4: a track's name edited in place. Enter keeps it, Esc drops it,
/// a click elsewhere keeps it. [onDone] gets the text, or null when dropped.
class _TrackRenameField extends StatefulWidget {
  const _TrackRenameField({required this.initial, required this.onDone});
  final String initial;
  final ValueChanged<String?> onDone;
  @override
  State<_TrackRenameField> createState() => _TrackRenameFieldState();
}

class _TrackRenameFieldState extends State<_TrackRenameField> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  final _focus = FocusNode(debugLabel: 'track name');
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _end(_text.text);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _end(String? name) {
    if (_done) return;
    _done = true;
    widget.onDone(name);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _end(null)},
    child: TextField(
      key: const ValueKey('track-rename-field'),
      controller: _text,
      focusNode: _focus,
      maxLines: 1,
      cursorColor: LT.lime,
      onSubmitted: _end,
      style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
      decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 2)),
    ),
  );
}

/// The row's click (select) and double-click (edit). Only clicks the row's
/// own tap recognizer wins count: a click on the Solo / mute buttons, a scrub
/// or reorder drag, or a cancelled press is never a click. Two counted clicks
/// in a row (no other press between them) within the double-tap time and
/// distance = [onDouble]. The first click selects at once (no double-tap
/// wait).
class _RowClicks extends StatefulWidget {
  const _RowClicks({
    super.key,
    required this.onClick,
    required this.onDouble,
    required this.child,
  });
  final VoidCallback onClick, onDouble;
  final Widget child;
  @override
  State<_RowClicks> createState() => _RowClicksState();
}

class _RowClicksState extends State<_RowClicks> {
  // the latest press, and the last press that ended as a row click
  Duration? _downAt, _clickAt;
  Offset? _downPos, _clickPos;
  bool _pressOpen = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) {
      // the previous press did not become a row click: no double-click
      // across it
      if (_pressOpen) _clickAt = _clickPos = null;
      _pressOpen = true;
      _downAt = e.timeStamp;
      _downPos = e.position;
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _pressOpen = false;
        final at = _downAt, pos = _downPos, last = _clickAt, lastPos = _clickPos;
        widget.onClick();
        if (at != null &&
            pos != null &&
            last != null &&
            lastPos != null &&
            at - last <= kDoubleTapTimeout &&
            (pos - lastPos).distance <= kDoubleTapSlop) {
          _clickAt = _clickPos = null;
          widget.onDouble();
          return;
        }
        _clickAt = at;
        _clickPos = pos;
      },
      child: widget.child,
    ),
  );
}

/// Footer "+ Track" row, aligned under the label-chip column. Opens the picker.
class _AddTrackRow extends StatelessWidget {
  const _AddTrackRow({required this.onTap, required this.labelWidth, this.height = _addTrackH});
  final double labelWidth, height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: _rowGap),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          key: const ValueKey('arrangement-add-track'),
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: labelWidth,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.chip),
                  border: Border.all(color: LT.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Ms(LtIcons.add, size: 13, color: LT.t2),
                    const SizedBox(width: 3),
                    Text(
                      L10n.of(context).ltArrangeAddTrack,
                      style: LTType.inter(
                        size: 10,
                        weight: FontWeight.w700,
                        color: LT.t2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: _gap),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vocal/Audio lane with hold-and-drag chunk retiming. Long-press a chunk to
/// grab it, then drag along the lane to move its startStep; it snaps to other
/// chunks' edges and the playhead. (Long-press, not plain drag, so it never
/// fights the playhead-scrub overlay above.)
class _VocalLane extends StatefulWidget {
  const _VocalLane({
    required this.meta,
    required this.view,
    required this.data,
    required this.steps,
    required this.playStep,
    required this.onMove,
    this.canConvert = false,
    this.grid = true,
  });

  final TrackMeta meta;
  final TimelineView view;
  final TrackData data;
  final int steps;
  final ValueListenable<double> playStep;
  final void Function(int clipIndex, int newStartStep) onMove;
  final bool canConvert;

  /// False when laid over a lane that already drew the beat lines.
  final bool grid;

  @override
  State<_VocalLane> createState() => _VocalLaneState();
}

class _VocalLaneState extends State<_VocalLane> {
  int? _grabIdx; // clip being dragged
  int _grabOffset = 0; // steps between the grab point and the chunk start
  double _laneW = 1;

  int _durOf(VocalClip c) =>
      c.durSteps > 0 ? c.durSteps : (widget.steps - c.startStep);

  void _onStart(LongPressStartDetails d) {
    final clips = widget.data.effectiveClips;
    final pressStep = widget.view.stepAt(d.localPosition.dx / _laneW);
    // topmost chunk under the finger (later clips draw on top)
    for (var i = clips.length - 1; i >= 0; i--) {
      final c = clips[i];
      if (pressStep >= c.startStep && pressStep < c.startStep + _durOf(c)) {
        setState(() {
          _grabIdx = i;
          _grabOffset = (pressStep - c.startStep).round();
        });
        return;
      }
    }
    _grabIdx = null;
  }

  void _onMoveUpdate(LongPressMoveUpdateDetails d) {
    final idx = _grabIdx;
    if (idx == null) return;
    final clips = widget.data.effectiveClips;
    if (idx >= clips.length) return;
    final dur = _durOf(clips[idx]);
    final stepF = widget.view.stepAt(d.localPosition.dx / _laneW);
    var raw = (stepF - _grabOffset).round();
    raw = _snap(raw, dur, clips, idx).clamp(0, widget.steps - 1);
    widget.onMove(idx, raw);
  }

  int _snap(int raw, int dur, List<VocalClip> clips, int self) {
    final thresh = (widget.steps * 0.03).ceil().clamp(1, 3);
    final targets = <int>[0, widget.steps, widget.playStep.value.round()];
    for (var i = 0; i < clips.length; i++) {
      if (i == self) continue;
      targets
        ..add(clips[i].startStep)
        ..add(clips[i].startStep + _durOf(clips[i]));
    }
    for (final t in targets) {
      if ((raw - t).abs() <= thresh) return t; // snap the start edge
    }
    for (final t in targets) {
      if ((raw + dur - t).abs() <= thresh) return t - dur; // snap the end edge
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        _laneW = c.maxWidth <= 0 ? 1 : c.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: _onStart,
          onLongPressMoveUpdate: _onMoveUpdate,
          onLongPressEnd: (_) => setState(() => _grabIdx = null),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _LanePainter(
                    meta: widget.meta,
                    view: widget.view,
                    data: widget.data,
                    steps: widget.steps,
                    range: null,
                    grabbedClip: _grabIdx,
                    grid: widget.grid,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              if (widget.canConvert)
                for (var i = 0; i < widget.data.effectiveClips.length; i++)
                  _dragHandle(i, c.maxWidth),
            ],
          ),
        );
      },
    );
  }

  Widget _dragHandle(int index, double width) {
    final clip = widget.data.effectiveClips[index];
    if (clip.startStep < 0 || clip.startStep >= widget.steps) {
      return const SizedBox.shrink();
    }
    final start = clip.startStep;
    final duration = _durOf(clip).clamp(1, widget.steps - start);
    return Positioned(
      left: widget.view.fraction(start) * width,
      width: duration / widget.view.length * width,
      top: 0,
      bottom: 0,
      child: Draggable<VocalClipDrag>(
        hitTestBehavior: HitTestBehavior.opaque,
        data: VocalClipDrag(widget.meta.id, index, clip.copy()),
        // Desktop pointer dragging can cross lanes. A cancelled drop retimes
        // the clip; mobile retains its existing hold-and-drag recognizer.
        onDraggableCanceled: (_, offset) {
          final box = context.findRenderObject() as RenderBox?;
          if (box == null) return;
          final local = box.globalToLocal(offset);
          final newStep = widget.view
              .stepAt(local.dx / _laneW)
              .round()
              .clamp(0, widget.steps - duration);
          widget.onMove(index, newStep);
        },
        feedback: Material(
          color: LT.pink,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              L10n.of(context).ltMidiTitle,
              style: const TextStyle(color: Colors.black),
            ),
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LanePainter extends CustomPainter {
  _LanePainter({
    required this.meta,
    required this.view,
    required this.data,
    required this.steps,
    required this.range,
    this.grabbedClip,
    this.spans,
    this.grid = true,
  }) : _sig = spans == null ? _sigOf(data) : _sigOfSpans(spans);
  final TrackMeta meta;
  final TimelineView view;
  final TrackData data;
  final int steps;
  final PitchRange? range;

  /// ui-008 A: non-null = the whole song, one span per section instance.
  final List<_LaneSpan>? spans;

  /// Draw the beat / bar lines.
  final bool grid;

  /// Index of the chunk currently being hold-dragged (highlighted), or null.
  final int? grabbedClip;

  // Content signature FROZEN at construction. The old and new painter share the
  // same TrackData object (notes mutate in place on record/clear/toggle), so a
  // live read in shouldRepaint always sees identical state — capturing the
  // signature when the painter is built lets us detect the change and redraw.
  final int _sig;

  /// A repeated (or linked) section's data is the same object in each of its
  /// spans: its signature is worked out once.
  static int _sigOfSpans(List<_LaneSpan> spans) {
    final seen = Map<TrackData, int>.identity();
    return Object.hashAll([
      for (final s in spans) ...[
        seen[s.data] ??= _sigOf(s.data),
        s.start,
        s.steps,
        s.dim,
        s.live,
      ],
    ]);
  }

  static int _sigOf(TrackData d) {
    var h = 17;
    h = h * 31 + d.drumNotes.length;
    h = h * 31 + d.pitchNotes.length;
    for (final n in d.drumNotes) {
      h = h * 31 + n.kind.hashCode;
      h = h * 31 + (n.step + n.offsetSteps).hashCode;
      h = h * 31 + (n.muted ? 1 : 0);
      h = h * 31 + n.chance.hashCode;
    }
    for (final n in d.pitchNotes) {
      h = h * 31 + n.midi;
      h = (h * 31 + n.startSteps.hashCode) * 31 + n.soundingSteps.hashCode;
      h = h * 31 + (n.muted ? 1 : 0);
      h = h * 31 + n.chance.hashCode;
    }
    h = h * 31 + (d.clip?.length ?? 0);
    // vocal chunks: position/size/identity so moving or editing a take redraws.
    final clips = d.clips;
    if (clips != null) {
      h = h * 31 + clips.length;
      for (final c in clips) {
        h = h * 31 + c.path.hashCode;
        h = (h * 31 + c.startStep) * 31 + c.durSteps;
        h = h * 31 + c.peaks.length;
      }
    }
    return h;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final beatWidth = size.width * 4 / view.length;
    for (var step = (view.start / 4).ceil() * 4; grid && step < view.end; step += 4) {
      final bar = step % 16 == 0;
      // a far zoomed-out song: bar lines only where they stay apart
      if (bar ? beatWidth * 4 < 6 : beatWidth < 16) continue;
      final x = view.fraction(step) * size.width;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = bar ? LT.borderStrong : LT.border.withValues(alpha: .4),
      );
    }
    final all = spans;
    if (all == null) {
      _paintData(canvas, size, data, 0, steps, 1);
      return;
    }
    for (final s in all) {
      // only what the viewport shows
      if (s.live || s.start >= view.end || s.start + s.steps <= view.start) continue;
      final left = view.fraction(s.start) * size.width;
      final right = view.fraction(s.start + s.steps) * size.width;
      canvas.save();
      // a note never draws past its own section instance
      canvas.clipRect(Rect.fromLTRB(left, 0, right, size.height));
      _paintData(canvas, size, s.data, s.start, s.steps, s.dim ? _dimAlpha : 1);
      canvas.restore();
    }
  }

  /// Notes and clips of sections other than the edited one.
  static const double _dimAlpha = .55;

  /// [data] drawn [offset] steps into the timeline ([steps] = its section's
  /// length), at [alpha].
  void _paintData(Canvas canvas, Size size, TrackData data, int offset, int steps, double alpha) {
    final color = alpha == 1 ? meta.color : meta.color.withValues(alpha: alpha);
    final p = Paint()..color = color;
    final w = size.width, h = size.height;

    if (meta.kind == TrackKind.drums) {
      // Lanes = the track's default kinds PLUS any kind actually present in the
      // notes. Beat-Fill pads are user-assignable (cowbell/maracas/…), so the
      // notes can carry kinds outside the const drumKinds — append them so every
      // recorded hit draws instead of vanishing.
      final base = meta.drumKinds ?? const ['hihat', 'snare', 'kick'];
      final present = data.drumNotes.map((n) => n.kind).toSet();
      final rows = <String>[
        ...base,
        for (final k in present)
          if (!base.contains(k)) k,
      ];
      for (var ri = 0; ri < rows.length; ri++) {
        final y = h * (ri + 0.5) / rows.length;
        for (final n in data.drumNotes.where((n) => n.kind == rows[ri])) {
          if (n.step < 0 || n.step >= steps) continue; // past the section's end
          final x = view.fraction(offset + n.step + n.offsetSteps) * w;
          canvas.drawCircle(
            Offset(x + 2, y),
            2,
            n.muted ? (Paint()..color = meta.color.withValues(alpha: .3 * alpha)) : p,
          );
        }
      }
      return;
    }
    if (meta.kind == TrackKind.vocal) {
      // One rounded "chunk" per placed take, positioned at its startStep and
      // sized by its measured durSteps (−1 → runs to the section end). The
      // take's waveform is drawn inside the chunk so the user sees WHERE each
      // recording sounds on the timeline.
      final clips = data.effectiveClips;
      if (clips.isEmpty) return;
      for (var ci = 0; ci < clips.length; ci++) {
        final c = clips[ci];
        final grabbed = ci == grabbedClip;
        final fill =
            Paint()
              ..color = meta.color.withValues(alpha: (grabbed ? 0.30 : 0.16) * alpha);
        final stroke =
            Paint()
              ..color = meta.color.withValues(alpha: (grabbed ? 0.95 : 0.55) * alpha)
              ..style = PaintingStyle.stroke
              ..strokeWidth = grabbed ? 2 : 1;
        final vp = Paint()..color = meta.color.withValues(alpha: 0.85 * alpha);
        final x0 = view.fraction(offset + c.startStep) * w;
        final wSteps = c.durSteps > 0 ? c.durSteps : (steps - c.startStep);
        final cw = ((wSteps / view.length) * w).clamp(4.0, double.infinity);
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x0 + 1, 3, (cw - 2).clamp(3.0, w), h - 6),
          const Radius.circular(3),
        );
        canvas.drawRRect(rect, fill);
        canvas.drawRRect(rect, stroke);
        final pk = c.peaks;
        if (pk.isNotEmpty && cw > 8) {
          final bw = (cw - 6) / pk.length;
          for (var i = 0; i < pk.length; i++) {
            final bh = (pk[i] * 22).clamp(2, h - 8);
            final bx = x0 + 3 + i * bw;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: Offset(bx, h / 2),
                  width: (bw * 0.7).clamp(0.6, 4),
                  height: bh.toDouble(),
                ),
                const Radius.circular(1),
              ),
              vp,
            );
          }
        }
      }
      return;
    }
    // pitched / bass
    final r = range ?? const PitchRange(48, 72);
    final span = (r.max - r.min).clamp(1, 127);
    final mutedPaint = Paint()..color = meta.color.withValues(alpha: .3 * alpha);
    for (final n in data.pitchNotes) {
      if (n.startSteps >= steps) continue; // past the section's end
      final yNorm = 1 - (n.midi - r.min) / span;
      final y = (yNorm.clamp(0, 1)) * h;
      final x = view.fraction(offset + n.startSteps) * w;
      final nw = ((n.soundingSteps / view.length) * w).clamp(
        2.5,
        double.infinity,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y - 2, nw.toDouble(), 4),
          const Radius.circular(2),
        ),
        n.muted ? mutedPaint : p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LanePainter old) =>
      old._sig != _sig ||
      old.data != data ||
      old.steps != steps ||
      old.view.start != view.start ||
      old.view.end != view.end ||
      old.range != range ||
      old.grid != grid ||
      old.grabbedClip != grabbedClip;
}

/// ui-008 A: over the lanes of the whole-song timeline: a faint lime tint and
/// edge lines on the edited section (all its repeats), and a line where each
/// section starts.
class _SongSpansPainter extends CustomPainter {
  _SongSpansPainter({required this.view, required this.spans});
  final TimelineView view;
  final List<SongSpan> spans;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    double x(num step) => view.fraction(step) * size.width;
    final line = Paint()..color = LT.borderStrong;
    double? from, to;
    for (final s in spans) {
      if (s.active) {
        from ??= s.start.toDouble();
        to = s.end.toDouble();
      }
      if (s.repeat == 0 && s.start > 0 && s.start > view.start && s.start < view.end) {
        canvas.drawLine(Offset(x(s.start), 0), Offset(x(s.start), size.height), line);
      }
    }
    if (from == null || to == null || to <= view.start || from >= view.end) return;
    final rect = Rect.fromLTRB(x(from), 0, x(to), size.height);
    canvas.drawRect(rect, Paint()..color = LT.lime.withValues(alpha: .06));
    final edge = Paint()..color = LT.lime.withValues(alpha: .5);
    canvas.drawLine(rect.topLeft, rect.bottomLeft, edge);
    canvas.drawLine(rect.topRight, rect.bottomRight, edge);
  }

  @override
  bool shouldRepaint(covariant _SongSpansPainter old) {
    if (old.view.start != view.start || old.view.end != view.end || old.spans.length != spans.length) return true;
    for (var i = 0; i < spans.length; i++) {
      final a = old.spans[i], b = spans[i];
      if (a.start != b.start || a.steps != b.steps || a.active != b.active || a.repeat != b.repeat) return true;
    }
    return false;
  }
}
