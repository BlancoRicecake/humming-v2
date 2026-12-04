// ui-001 stage 1 (docs/specs/ui/ui-001-desktop-b2-layout.md "공통: 상단 바"):
// the desktop editor's single 52 px top bar. It replaces the phone top bar
// and the bottom TransportBar on desktop only; every control calls the
// editor's existing handler (play/stop/record, metronome, count-in, range
// loop, BPM popover, key sheet, undo/redo,
// mixer, export). Stage 3 adds the view switch
// (편곡 | 편집) after the title.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import '../input_kind.dart';
import '../layout_mode.dart';
import 'shortcut_help.dart';
import 'touch_target.dart';
import 'transport_bar.dart' show BpmPopover;

class DesktopTopBar extends StatefulWidget {
  const DesktopTopBar({
    super.key,
    required this.titleController,
    required this.onTitleChanged,
    required this.dirty,
    required this.savedAt,
    this.savedByHand = false,
    this.saveFailed = false,
    this.onRetrySave,
    required this.onBack,
    required this.metro,
    required this.onMetro,
    required this.countIn,
    required this.onCountIn,
    required this.rangeLoop,
    required this.onLoop,
    required this.playing,
    required this.songPlaying,
    required this.recording,
    required this.showRecord,
    required this.onPlay,
    required this.onPlayAll,
    required this.onStop,
    required this.onRec,
    required this.bpm,
    required this.onBpm,
    required this.keyLabel,
    required this.onKey,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.mixerOpen,
    required this.onMixer,
    required this.onShortcuts,
    required this.onExport,
    required this.pro,
    this.view,
    this.onView,
    this.noTracks = false,
  });

  /// ui-006 D: the song has no tracks. Nothing to play, record or edit: the
  /// play, whole-song and record buttons and the "Edit" view are off (the
  /// "Edit" button says why).
  final bool noTracks;

  /// ui-001 stage 3: the current desktop view ('arrange' / 'edit'; null = no
  /// switch) and the switch (null = locked while recording / counting in).
  final String? view;
  final ValueChanged<String>? onView;

  final TextEditingController titleController;
  final ValueChanged<String> onTitleChanged;
  final bool dirty;
  final DateTime? savedAt;

  /// ui-013 A: the last save was Ctrl+S ("Saved"), not the 12 s / on-leave
  /// one ("Auto-saved").
  final bool savedByHand;

  /// ui-013 A: the last save attempt failed. The line turns red and a press
  /// on it tries again ([onRetrySave]).
  final bool saveFailed;
  final VoidCallback? onRetrySave;
  final VoidCallback onBack;
  final bool metro;
  final ValueChanged<bool> onMetro;
  final bool countIn;
  final ValueChanged<bool> onCountIn;
  final bool rangeLoop;
  final VoidCallback? onLoop;

  /// ui-007 B: [playing] = this section is playing (▶ shows pause);
  /// [songPlaying] = the whole-song preview is on (A shows pause). Never both.
  final bool playing, songPlaying, recording, showRecord;
  final VoidCallback onPlay, onPlayAll, onStop, onRec;
  final int bpm;
  final ValueChanged<int> onBpm;
  final String keyLabel;
  final VoidCallback onKey;
  final bool canUndo, canRedo;
  final VoidCallback onUndo, onRedo, onMixer, onShortcuts, onExport;

  /// ui-007 F: the docked mixer panel is open ([onMixer] opens / closes it).
  final bool mixerOpen;
  final bool pro;

  static const double height = 52;

  @override
  State<DesktopTopBar> createState() => _DesktopTopBarState();
}

class _DesktopTopBarState extends State<DesktopTopBar> {

  // ui-007 D: the BPM popover under top-bpm. − / + apply at once; the typed
  // number is applied on Enter or by a click outside (both close it), and
  // dropped by Esc.
  final _bpmMenu = MenuController();
  final _bpmField = TextEditingController();
  String? _bpmError;
  bool _bpmDiscard = false;

  @override
  void dispose() {
    _bpmField.dispose();
    super.dispose();
  }

  void _toggleBpm() {
    if (_bpmMenu.isOpen) {
      _bpmMenu.close();
      return;
    }
    final text = '${widget.bpm}';
    _bpmField.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    _bpmDiscard = false;
    setState(() => _bpmError = null);
    _bpmMenu.open();
  }

  void _submitBpm() {
    if (BpmPopover.parse(_bpmField.text) == null) {
      // out of range: stay open and say the range
      setState(() => _bpmError = BpmPopover.range);
      return;
    }
    _bpmMenu.close(); // _bpmClosed applies it
  }

  void _bpmClosed() {
    // the editor may be going away under the popover
    if (!mounted) return;
    final v = _bpmDiscard ? null : BpmPopover.parse(_bpmField.text);
    if (v != null && v != widget.bpm) widget.onBpm(v);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final largeText = scaler.scale(14) > 19;
    final titleHeight =
        DesktopTopBar.height + (largeText ? scaler.scale(32) - 32 : 0);
    return Container(
      key: const ValueKey('desktop-top-bar'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: LT.bg,
        border: Border(bottom: BorderSide(color: LT.border)),
      ),
      // [1fr] [auto] [1fr]: the transport is centred on the window while the
      // right group fits beside it; on a narrow window (960 minimum) the
      // centre slides left and the title takes what remains (ellipsis).
      child: LayoutBuilder(builder: (context, constraints) {
        // (ui-029 B: a tablet's buttons take 44 each: the narrow-window
        // rules start that much earlier)
        final width = constraints.maxWidth - (LayoutMode.touch ? 96 : 0);
        // Give the editable title and save status a full row when enlarged
        // labels would otherwise consume the available space.
        final stacked = largeText && width < 1280;
        final transport = SizedBox(
          // The container's bottom border takes the remaining pixel.
          height: (stacked ? DesktopTopBar.height : titleHeight) - 1,
          child: CustomMultiChildLayout(
            delegate: _TopBarLayout(),
            children: [
              if (!stacked) LayoutId(id: _Slot.left, child: _left(l)),
              LayoutId(
                id: _Slot.center,
                child: _center(l, compact: largeText || width < 1200),
              ),
              LayoutId(
                id: _Slot.right,
                child: _right(l, compact: largeText || width < 1068),
              ),
            ],
          ),
        );
        if (!stacked) return transport;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: titleHeight,
              child: Align(alignment: Alignment.centerLeft, child: _left(l)),
            ),
            transport,
          ],
        );
      }),
    );
  }

  // ── left: back · title / save state ──
  // ui-001 stage 3: the view switch is always there; a narrow left slot
  // shows it as two icons (names in the tooltips) and the title shrinks.
  Widget _left(L10n l) => LayoutBuilder(
    builder:
        (context, c) => _leftRow(
          l,
          viewStyle: c.maxWidth >= 280 && MediaQuery.textScalerOf(context).scale(12) <= 24
              ? _ViewStyle.labels
              : _ViewStyle.icons,
        ),
  );

  /// ui-013 A: the save line under the title — a dot and a few words.
  /// Grey "Not saved", lime "Saved · 14:02" (Ctrl+S) / "Auto-saved · 14:02" /
  /// "Saved" (opened, nothing changed), red "Could not save" (press = again).
  Widget _saveState(L10n l) {
    final t = widget.savedAt;
    final time = t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final String text;
    final Color dot, ink;
    if (widget.saveFailed) {
      text = l.saveStateFailed;
      dot = LT.danger;
      ink = LT.danger;
    } else if (widget.dirty) {
      text = l.saveStateDirty;
      dot = LT.t2;
      ink = LT.t1.withValues(alpha: .82);
    } else {
      text =
          time == null
              ? l.saveStateSavedPlain
              : (widget.savedByHand ? l.saveStateSaved(time) : l.saveStateAuto(time));
      dot = LT.lime;
      ink = Color.lerp(LT.lime, LT.t1, .5)!; // the design's pale lime
    }
    final line = Row(
      key: const ValueKey('top-save-state'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('top-save-dot'),
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 11, weight: FontWeight.w600, color: ink),
          ),
        ),
      ],
    );
    final retry = widget.onRetrySave;
    if (!widget.saveFailed || retry == null) {
      // (a slot too narrow for the dot: nothing, rather than an overflow)
      return LayoutBuilder(
        builder:
            (context, box) =>
                box.maxWidth < 14 ? const SizedBox.shrink() : Semantics(liveRegion: true, child: line),
      );
    }
    return Tooltip(
      message: l.saveStateRetry,
      child: Semantics(
        button: true,
        liveRegion: true,
        hint: l.saveStateRetry,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('top-save-retry'),
            behavior: HitTestBehavior.opaque,
            onTap: retry,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: line),
          ),
        ),
      ),
    );
  }

  Widget _leftRow(L10n l, {required _ViewStyle viewStyle}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ToolButton(
          key: const ValueKey('top-back'),
          icon: Symbols.arrow_back,
          tooltip: l.topBarBackToSongs,
          onTap: widget.onBack,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: TextField(
                  key: const ValueKey('top-title'),
                  controller: widget.titleController,
                  onChanged: widget.onTitleChanged,
                  cursorColor: LT.lime,
                  maxLines: 1,
                  style: LTType.inter(size: 14, weight: FontWeight.w700),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 2),
                    border: InputBorder.none,
                  ),
                ),
              ),
              _saveState(l),
            ],
          ),
        ),
        if (widget.view != null) ...[
          const SizedBox(width: 10),
          _viewSwitch(l, compact: viewStyle == _ViewStyle.icons),
        ],
      ],
    );
  }

  Widget _viewSwitch(L10n l, {bool compact = false}) {
    final locked = widget.onView == null;
    Widget item(String id, String label, IconData icon) {
      final on = widget.view == id;
      // no tracks: there is nothing to edit yet
      final off = widget.noTracks && id == 'edit';
      final color = on ? LT.bg : (locked || off ? LT.t3 : LT.t2);
      Widget cell = Semantics(
        selected: on,
        child: TextButton(
          key: ValueKey('view-$id'),
          onPressed: locked || on || off ? null : () => widget.onView!(id),
          style: TextButton.styleFrom(
            minimumSize: Size(compact ? 36 : 0, 30),
            padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
            backgroundColor: on ? LT.lime : Colors.transparent,
            disabledBackgroundColor: on ? LT.lime : Colors.transparent,
            foregroundColor: color,
            overlayColor: LT.lime,
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: const StadiumBorder(),
          ).copyWith(
            side: WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.focused)
                    ? const BorderSide(color: LT.lime)
                    : null),
          ),
          child: compact
              ? Ms(icon, size: 16, color: color)
              : Text(
                label,
                maxLines: 1,
                style: LTType.inter(size: 12, weight: FontWeight.w700, color: color),
              ),
        ),
      );
      if (off) {
        cell = Tooltip(message: l.noTracksEditDisabled, child: cell);
      } else if (compact) {
        cell = Tooltip(message: label, child: cell);
      }
      return cell;
    }

    return TouchTarget(width: 0, child: Tooltip(
      message:
          widget.noTracks
              ? ''
              : locked
              ? l.viewLocked
              : withShortcut(context, l.shortcutViewToggle, DesktopShortcutId.viewToggle),
      excludeFromSemantics: !locked,
      child: Container(
        key: const ValueKey('top-view-switch'),
        height: 36,
        // 36 - 2 x (2 padding + 1 border) = 30 px buttons
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.pill),
          border: Border.all(color: LT.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            item('arrange', l.viewArrange, Symbols.view_timeline),
            item('edit', l.viewEdit, Symbols.edit_note),
          ],
        ),
      ),
    ));
  }

  // ── centre: metronome · count-in · loop · stop · play · play all · record · song info ──
  /// [compact] (narrow window): the song info's texts get shorter so the
  /// left slot keeps room for the view switch; every control stays.
  Widget _center(L10n l, {bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ToolButton(
          key: const ValueKey('top-metro'),
          icon: Symbols.straighten,
          tooltip: widget.metro ? l.topMetroOn : l.topMetroOff,
          active: widget.metro,
          onTap: () => widget.onMetro(!widget.metro),
        ),
        const SizedBox(width: 6),
        _ToolButton(
          key: const ValueKey('top-count-in'),
          icon: Symbols.timer,
          tooltip: widget.countIn ? l.topCountInOn : l.topCountInOff,
          active: widget.countIn,
          onTap: () => widget.onCountIn(!widget.countIn),
        ),
        const SizedBox(width: 6),
        _ToolButton(
          key: const ValueKey('top-loop'),
          icon: Symbols.repeat,
          tooltip: withShortcut(
            context,
            widget.rangeLoop ? l.topLoopOn : l.topLoopOff,
            DesktopShortcutId.rangeLoop,
          ),
          active: widget.rangeLoop,
          onTap: widget.onLoop,
        ),
        const SizedBox(width: 12),
        _ToolButton(
          key: const ValueKey('top-stop'),
          icon: Symbols.stop,
          tooltip: l.pendingStop,
          onTap: widget.onStop,
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: withShortcut(context, l.topPlaySection, DesktopShortcutId.play),
          child: GestureDetector(
            key: const ValueKey('top-play'),
            onTap: widget.noTracks ? null : widget.onPlay,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: widget.noTracks ? LT.surface3 : LT.lime,
                shape: BoxShape.circle,
                boxShadow: widget.noTracks ? null : [BoxShadow(color: LT.lime.withValues(alpha: 0.4), blurRadius: 18)],
              ),
              child: Center(
                child: Ms(
                  widget.playing ? Symbols.pause : Symbols.play_arrow,
                  size: 22,
                  color: LT.bg,
                  fill: 1,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        // ui-007 B: the whole song. A lime ring with the letter A; lime fill
        // and a pause icon while the song preview plays.
        Tooltip(
          message: withShortcut(context, l.topPlayAll, DesktopShortcutId.playAll),
          child: GestureDetector(
            key: const ValueKey('top-play-all'),
            onTap: widget.noTracks ? null : widget.onPlayAll,
            child: AnimatedContainer(
              foregroundDecoration:
                  widget.noTracks
                      ? BoxDecoration(color: LT.bg.withValues(alpha: .6), shape: BoxShape.circle)
                      : null,
              duration: LTMotion.state,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: widget.songPlaying ? LT.lime : LT.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: LT.lime, width: 1.5),
              ),
              child: Center(
                child: widget.songPlaying
                    ? const Ms(Symbols.pause, size: 22, color: LT.bg, fill: 1)
                    : Text(
                      'A',
                      textScaler: TextScaler.noScaling,
                      style: LTType.inter(size: 18, weight: FontWeight.w900, color: LT.lime, height: 1),
                    ),
              ),
            ),
          ),
        ),
        if (widget.showRecord) ...[
          const SizedBox(width: 6),
          TouchTarget(child: Tooltip(
            message: withShortcut(context, l.shortcutRecord, DesktopShortcutId.record),
            child: GestureDetector(
              key: const ValueKey('top-record'),
              onTap: widget.noTracks ? null : widget.onRec,
              child: Container(
                foregroundDecoration:
                    widget.noTracks
                        ? BoxDecoration(color: LT.bg.withValues(alpha: .6), shape: BoxShape.circle)
                        : null,
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.recording ? LT.danger : LT.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: LT.danger, width: 2),
                ),
                child: Center(
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: widget.recording ? LT.t1 : LT.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          )),
        ],
        const SizedBox(width: 12),
        _songInfo(l, compact: compact),
      ],
    );
  }

  Widget _divider({bool compact = false}) => Container(
    width: 1,
    height: 18,
    margin: EdgeInsets.symmetric(horizontal: compact ? 6 : 10),
    color: LT.borderStrong,
  );

  static const _popoverStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(LT.surface),
    side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
    padding: WidgetStatePropertyAll(EdgeInsets.all(14)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(LTRadius.card)),
      ),
    ),
  );

  // ui-008 C: BPM | key only. The section length is the arrange view's
  // section tools row now.
  Widget _songInfo(L10n l, {bool compact = false}) {
    return TouchTarget(width: 0, child: KeyedSubtree(
      key: const ValueKey('top-song-info'),
      child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.pill),
            border: Border.all(color: LT.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MenuAnchor(
                controller: _bpmMenu,
                alignmentOffset: const Offset(-110, 14),
                style: _popoverStyle,
                onClose: _bpmClosed,
                menuChildren: [
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): () {
                        _bpmDiscard = true;
                        _bpmMenu.close();
                      },
                    },
                    child: BpmPopover(
                      bpm: widget.bpm,
                      onBpm: widget.onBpm,
                      field: _bpmField,
                      onSubmit: _submitBpm,
                      error: _bpmError,
                    ),
                  ),
                ],
                child: Tooltip(
                  // compact: the "BPM" suffix moves into the tooltip
                  message: compact ? '${widget.bpm} BPM · ${l.topBarBpmTap}' : l.topBarBpmTap,
                  child: GestureDetector(
                    key: const ValueKey('top-bpm'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleBpm,
                    child: TouchTarget(width: 36, height: 34, child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('${widget.bpm}', style: LTType.mono(size: 13, weight: FontWeight.w700, color: LT.t1)),
                        if (!compact) ...[
                          const SizedBox(width: 3),
                          Text('BPM', style: LTType.inter(size: 9, color: LT.t3)),
                        ],
                      ],
                    )),
                  ),
                ),
              ),
              _divider(compact: compact),
              Tooltip(
                // compact: a long key name is cut (full name in the tooltip)
                message: compact ? '${widget.keyLabel} · ${l.topBarKeyTap}' : l.topBarKeyTap,
                child: GestureDetector(
                  key: const ValueKey('top-key'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onKey,
                  child: TouchTarget(width: 36, height: 34, child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 44 : double.infinity),
                    child: Text(
                      widget.keyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.lime),
                    ),
                  )),
                ),
              ),
            ],
          ),
      ),
    ));
  }

  // ── right: undo · redo · mixer · shortcuts · export ──
  Widget _right(L10n l, {required bool compact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: widget.canUndo ? 1 : 0.35,
          child: _ToolButton(
            key: const ValueKey('top-undo'),
            icon: Symbols.undo,
            tooltip: withShortcut(context, l.ltEditorUndo, DesktopShortcutId.undo),
            onTap: widget.canUndo ? widget.onUndo : null,
          ),
        ),
        const SizedBox(width: 6),
        Opacity(
          opacity: widget.canRedo ? 1 : 0.35,
          child: _ToolButton(
            key: const ValueKey('top-redo'),
            icon: Symbols.redo,
            tooltip: withShortcut(context, l.ltEditorRedo, DesktopShortcutId.redo),
            onTap: widget.canRedo ? widget.onRedo : null,
          ),
        ),
        const SizedBox(width: 6),
        // ui-007 F: the mixer panel's own button (lit while the panel is
        // open). The more menu is gone: Clear track lives in the inspector's
        // Track tab, and the editor no longer opens the guided start.
        _ToolButton(
          key: const ValueKey('top-mixer'),
          icon: Symbols.tune,
          tooltip: withShortcut(context, l.topMixer, DesktopShortcutId.mixer),
          active: widget.mixerOpen,
          onTap: widget.onMixer,
        ),
        // (ui-029 E: the shortcut window's button goes with a keyboard)
        if (InputKind.instance.keys) const SizedBox(width: 6),
        if (InputKind.instance.keys)
        _ToolButton(
          key: const ValueKey('top-shortcuts'),
          icon: Symbols.help,
          tooltip: withShortcut(context, l.topBarShortcuts, DesktopShortcutId.help),
          onTap: widget.onShortcuts,
        ),
        const SizedBox(width: 10),
        TouchTarget(width: 0, child: Tooltip(
          message: l.projectOptionExport,
          child: GestureDetector(
            key: const ValueKey('top-export'),
            onTap: widget.onExport,
            child: Container(
              height: 36,
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Ms(Symbols.ios_share, size: 16, color: LT.t1),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(
                      l.projectOptionExport,
                      style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                    ),
                  ],
                  if (!widget.pro) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: const ValueKey('top-export-pro'),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: LT.lime.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(LTRadius.chip),
                      ),
                      child: Text(
                        l.topBarProBadge,
                        style: LTType.inter(size: 10, weight: FontWeight.w900, color: LT.lime),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        )),
      ],
    );
  }
}

enum _Slot { left, center, right }

enum _ViewStyle { labels, icons }

/// Right group at its natural width; centre group centred unless that would
/// hit the right group (then it sits just left of it); left group gets the
/// rest. Gaps 12 px.
class _TopBarLayout extends MultiChildLayoutDelegate {
  static const _gap = 12.0;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints.loose(size);
    final r = layoutChild(_Slot.right, loose);
    final c = layoutChild(_Slot.center, loose);
    final cx = math.max(0.0, math.min((size.width - c.width) / 2, size.width - r.width - _gap - c.width));
    double y(Size s) => (size.height - s.height) / 2;
    if (hasChild(_Slot.left)) {
      final l = layoutChild(_Slot.left, BoxConstraints(maxWidth: math.max(0.0, cx - _gap), maxHeight: size.height));
      positionChild(_Slot.left, Offset(0, y(l)));
    }
    positionChild(_Slot.center, Offset(cx, y(c)));
    positionChild(_Slot.right, Offset(size.width - r.width, y(r)));
  }

  @override
  bool shouldRelayout(_TopBarLayout oldDelegate) => false;
}

/// A 36 px desktop icon button: on = lime 14 % + lime border + lime icon,
/// off = surface2 + border + t2. Always has a tooltip.
class _ToolButton extends StatelessWidget {
  const _ToolButton({super.key, required this.icon, required this.tooltip, this.onTap, this.active = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => TouchTarget(child: Tooltip(
    message: tooltip,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: LTMotion.state,
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: active ? LT.lime.withValues(alpha: 0.14) : LT.surface2,
          shape: BoxShape.circle,
          border: Border.all(color: active ? LT.lime : LT.border),
        ),
        child: Center(child: Ms(icon, size: 18, color: active ? LT.lime : LT.t2)),
      ),
    ),
  ));
}
