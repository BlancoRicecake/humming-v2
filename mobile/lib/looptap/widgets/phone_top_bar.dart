// ui-020 A (docs/specs/ui/ui-020-phone-editor-skeleton.md "A. 상단 바"): the
// phone editor's one-row top bar. It replaces the old phone top bar and the
// bottom TransportBar: back, title + save state, the view switch
// (편곡 | 편집), stop / play / record, the BPM and key chips, and at the right
// end undo, redo, mixer and export.
//
// A pure widget: it gets values and callbacks, the editor owns the state
// (as widgets/desktop_top_bar.dart does on the desktop).
//
// Width: every part is measured at the current text size. When the row does
// not fit, it gives way in this order: the title's width (never under 72),
// the key chip's scale name (root only), the BPM chip's "BPM", then the view
// switch shows icons, and as a last resort (narrower than the work order's
// smallest phone, or very large text) the four right-end buttons fold into
// one "more" button. Every hit area is 44 wide and as tall as the bar.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';

class PhoneTopBar extends StatelessWidget {
  const PhoneTopBar({
    super.key,
    required this.title,
    required this.onTitle,
    required this.dirty,
    required this.saveFailed,
    required this.onRetrySave,
    required this.onBack,
    this.view,
    this.onView,
    required this.playing,
    required this.recording,
    required this.canRecord,
    required this.playTip,
    required this.onPlay,
    required this.onStop,
    required this.onRec,
    required this.bpm,
    required this.onBpm,
    required this.keyRoot,
    required this.keyScale,
    required this.onKey,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.mixerOpen,
    required this.onMixer,
    required this.onExport,
  });

  final String title;

  /// A press on the title: rename the song.
  final VoidCallback onTitle;

  /// The save line under the title: grey "Not saved", lime "Saved", red
  /// "Could not save" (a press on it tries again).
  final bool dirty, saveFailed;
  final VoidCallback onRetrySave;
  final VoidCallback onBack;

  /// 'arrange' | 'edit'; null = no switch. [onView] null = locked (recording
  /// or counting in).
  final String? view;
  final ValueChanged<String>? onView;

  /// [playing] shows the pause icon. [canRecord] false = the record button is
  /// dimmed and takes no press (a vocal track records on its own screen).
  final bool playing, recording, canRecord;

  /// What play starts ("Play this section" / "Play song").
  final String playTip;
  final VoidCallback onPlay, onStop, onRec;
  final int bpm;
  /// A press on the BPM chip, with the chip's place on the screen (ui-025 E:
  /// the playback settings open right under it).
  final ValueChanged<Rect> onBpm;
  final String keyRoot, keyScale;
  final VoidCallback onKey;
  final bool canUndo, canRedo, mixerOpen;
  final VoidCallback onUndo, onRedo, onMixer, onExport;

  /// The bar's height at the normal text size.
  static const double height = 44;
  static const double _hit = 44;
  // (72: "Not saved" under the title still reads at the narrowest)
  static const double _minTitle = 72, _maxTitle = 220;

  /// [text]'s width as a Text draws it under [base] (the inherited default
  /// style: its letter spacing counts).
  static double _textWidth(String text, TextStyle style, TextScaler scaler, TextStyle base) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: base.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() + 2;
  }

  static TextStyle get _titleStyle =>
      LTType.inter(size: 14, weight: FontWeight.w700, height: 1.25);
  static TextStyle _saveStyle(Color ink) =>
      LTType.inter(size: 11, weight: FontWeight.w600, color: ink, height: 1.25);
  static TextStyle _viewStyle(Color ink) =>
      LTType.inter(size: 12, weight: FontWeight.w700, color: ink, height: 1.2);
  static TextStyle get _bpmStyle =>
      LTType.inter(size: 13, weight: FontWeight.w800, height: 1.2);
  static TextStyle get _bpmUnitStyle =>
      LTType.inter(size: 9, weight: FontWeight.w700, color: LT.t3, height: 1.2);
  static TextStyle get _keyStyle =>
      LTType.inter(size: 12, weight: FontWeight.w800, color: LT.lime, height: 1.2);

  /// The bar's height at this text size (44, or more when the text is larger).
  static double heightFor(TextScaler scaler) => math.max(
    height,
    (scaler.scale(14) + scaler.scale(11)) * 1.25 + 8,
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    double textWidth(String text, TextStyle style) => _textWidth(text, style, scaler, base);
    final barHeight = heightFor(scaler);
    final chipHeight = math.max(30.0, scaler.scale(13) * 1.2 + 12);

    final String saveText;
    final Color dot, ink;
    if (saveFailed) {
      saveText = l.saveStateFailed;
      dot = LT.danger;
      ink = LT.danger;
    } else if (dirty) {
      saveText = l.saveStateDirty;
      dot = LT.t2;
      ink = LT.t1.withValues(alpha: .82);
    } else {
      saveText = l.saveStateSavedPlain;
      dot = LT.lime;
      ink = Color.lerp(LT.lime, LT.t1, .5)!;
    }

    // ── widths ──
    // "could not save" is the one state that must not be cut to "…": the
    // title keeps room for its short words at least (large text: the rest
    // of the bar gives way a step earlier)
    final minTitle =
        saveFailed
            ? (textWidth(l.saveStateFailedShort, _saveStyle(ink)) + 13).clamp(_minTitle, _maxTitle)
            : _minTitle;
    final titleNatural = math.max(
      textWidth(title.isEmpty ? ' ' : title, _titleStyle),
      textWidth(saveText, _saveStyle(ink)) + 13,
    ).clamp(minTitle, _maxTitle);
    final viewLabels = [l.viewArrange, l.viewEdit];
    double viewWidth({required bool icons}) =>
        view == null
            ? 0
            : 6 +
                (icons
                    ? 2 * _hit
                    : viewLabels
                        .map((t) => math.max(_hit, textWidth(t, _viewStyle(LT.t2)) + 24))
                        .fold(0.0, (a, b) => a + b)) +
                6;
    final bpmNumber = textWidth('$bpm', _bpmStyle);
    final bpmUnit = textWidth(' BPM', _bpmUnitStyle);
    double bpmWidth({required bool unit}) =>
        math.max(_hit, bpmNumber + (unit ? bpmUnit : 0) + 24);
    final keyFull = keyScale.isEmpty ? keyRoot : '$keyRoot $keyScale';
    double keyWidth({required bool scale}) =>
        math.max(_hit, textWidth(scale ? keyFull : keyRoot, _keyStyle) + 24);
    // left pad + back + gap, the gap after the title, transport, the gaps
    // around the chips, the least room before the right end, right pad
    const fixed = 4.0 + _hit + 2 + 6 + 3 * _hit + 6 + 4 + 4 + 6;

    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxWidth;
        var keyScaleShown = true, bpmUnitShown = true, folded = false, viewIcons = false;
        double need() =>
            fixed +
            viewWidth(icons: viewIcons) +
            bpmWidth(unit: bpmUnitShown) +
            keyWidth(scale: keyScaleShown) +
            (folded ? _hit : 4 * _hit);
        if (need() + minTitle > room) keyScaleShown = false;
        if (need() + minTitle > room) bpmUnitShown = false;
        if (need() + minTitle > room) viewIcons = view != null;
        if (need() + minTitle > room) folded = true;
        final titleWidth = math.min(titleNatural, math.max(minTitle, room - need()));
        final total = need() + titleWidth;
        // where the whole sentence has no room, the short words say it
        final saveShown =
            saveFailed && textWidth(saveText, _saveStyle(ink)) + 13 > titleWidth ? l.saveStateFailedShort : saveText;

        final row = Row(
          children: [
            const SizedBox(width: 4),
            _IconTap(
              key: const ValueKey('phone-back'),
              icon: LtIcons.arrowBack,
              tooltip: l.ltEditorBack,
              onTap: onBack,
              height: barHeight,
            ),
            const SizedBox(width: 2),
            SizedBox(
              width: titleWidth,
              height: barHeight,
              child: _titleBlock(l, saveShown, saveText, dot, ink),
            ),
            const SizedBox(width: 6),
            if (view != null) ...[
              _viewSwitch(l, barHeight, chipHeight, icons: viewIcons),
              const SizedBox(width: 6),
            ],
            _transport(l, barHeight),
            const SizedBox(width: 6),
            Builder(
              builder:
                  (chip) => _chip(
                    key: const ValueKey('phone-bpm'),
                    tooltip: l.ltTransportSettings,
                    semantics: '$bpm BPM',
                    onTap: () {
                      final box = chip.findRenderObject();
                      if (box is RenderBox && box.hasSize) onBpm(box.localToGlobal(Offset.zero) & box.size);
                    },
                    barHeight: barHeight,
                    chipHeight: chipHeight,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$bpm', style: _bpmStyle),
                          if (bpmUnitShown) TextSpan(text: ' BPM', style: _bpmUnitStyle),
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
            ),
            const SizedBox(width: 4),
            _chip(
              key: const ValueKey('phone-key'),
              tooltip: l.topBarKeyTap,
              semantics: keyFull,
              onTap: onKey,
              barHeight: barHeight,
              chipHeight: chipHeight,
              child: Text(
                keyScaleShown ? keyFull : keyRoot,
                maxLines: 1,
                softWrap: false,
                style: _keyStyle,
              ),
            ),
            const Expanded(child: SizedBox(width: 4)),
            if (folded)
              _more(l, barHeight)
            else ...[
              _IconTap(
                key: const ValueKey('phone-undo'),
                icon: LtIcons.undo,
                tooltip: l.ltEditorUndo,
                onTap: canUndo ? onUndo : null,
                height: barHeight,
              ),
              _IconTap(
                key: const ValueKey('phone-redo'),
                icon: LtIcons.redo,
                tooltip: l.ltEditorRedo,
                onTap: canRedo ? onRedo : null,
                height: barHeight,
              ),
              _IconTap(
                key: const ValueKey('phone-mixer'),
                icon: LtIcons.tune,
                tooltip: l.ltMixerTitle,
                onTap: onMixer,
                height: barHeight,
                on: mixerOpen,
                toggled: mixerOpen,
              ),
              _IconTap(
                key: const ValueKey('phone-export'),
                icon: LtIcons.iosShare,
                tooltip: l.projectOptionExport,
                onTap: onExport,
                height: barHeight,
                ringed: true,
              ),
            ],
            const SizedBox(width: 6),
          ],
        );
        return Container(
          key: const ValueKey('phone-top-bar'),
          height: barHeight,
          decoration: const BoxDecoration(
            color: LT.bg,
            border: Border(bottom: BorderSide(color: LT.border)),
          ),
          // (wider than the screen only with very large text on a very
          // small phone: the row scrolls then, it never overflows)
          child:
              total <= room + .5
                  ? row
                  : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: total, child: row),
                  ),
        );
      },
    );
  }

  /// [saveText]: what the line shows; [saveSaid]: what a screen reader
  /// hears (the whole sentence, also where the short words are shown).
  Widget _titleBlock(L10n l, String saveText, String saveSaid, Color dot, Color ink) {
    final line = Row(
      key: const ValueKey('phone-save-state'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('phone-save-dot'),
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            saveText,
            semanticsLabel: saveSaid,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _saveStyle(ink),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Semantics(
            button: true,
            hint: l.rename,
            child: GestureDetector(
              key: const ValueKey('phone-title-tap'),
              behavior: HitTestBehavior.opaque,
              onTap: onTitle,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  title,
                  key: const ValueKey('phone-song-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _titleStyle,
                ),
              ),
            ),
          ),
        ),
        if (saveFailed)
          Tooltip(
            message: l.saveStateRetry,
            child: Semantics(
              button: true,
              liveRegion: true,
              hint: l.saveStateRetry,
              child: GestureDetector(
                key: const ValueKey('phone-save-retry'),
                behavior: HitTestBehavior.opaque,
                onTap: onRetrySave,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Align(alignment: Alignment.centerLeft, child: line),
                ),
              ),
            ),
          )
        else
          Semantics(
            liveRegion: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTitle,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Align(alignment: Alignment.centerLeft, child: line),
              ),
            ),
          ),
      ],
    );
  }

  Widget _viewSwitch(L10n l, double barHeight, double chipHeight, {required bool icons}) {
    final locked = onView == null;
    Widget item(String id, String label, IconData icon) {
      final on = view == id;
      final color = on ? LT.bg : (locked ? LT.t3 : LT.t2);
      final cell = Semantics(
        button: true,
        selected: on,
        enabled: !locked,
        label: icons ? label : null,
        child: GestureDetector(
          key: ValueKey('phone-view-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: locked || on ? null : () => onView!(id),
          child: SizedBox(
            height: barHeight,
            child: Center(
              child: Container(
                height: chipHeight - 6,
                constraints: const BoxConstraints(minWidth: _hit),
                padding: EdgeInsets.symmetric(horizontal: icons ? 0 : 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? LT.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                ),
                child:
                    icons
                        ? Ms(icon, size: 18, color: color)
                        : Text(label, maxLines: 1, softWrap: false, style: _viewStyle(color)),
              ),
            ),
          ),
        ),
      );
      return icons ? Tooltip(message: label, child: cell) : cell;
    }

    final cells = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 3),
        item('arrange', l.viewArrange, Symbols.view_timeline),
        item('edit', l.viewEdit, Symbols.edit_note),
        const SizedBox(width: 3),
      ],
    );
    return Tooltip(
      message: locked ? l.viewLocked : '',
      child: Stack(
        key: const ValueKey('phone-view-switch'),
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Center(
              child: Container(
                height: chipHeight,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                  border: Border.all(color: LT.border),
                ),
              ),
            ),
          ),
          cells,
        ],
      ),
    );
  }

  Widget _transport(L10n l, double barHeight) {
    final playLabel = playing ? l.ltTransportPause : playTip;
    final recLabel = recording ? l.ltTransportRecordStop : l.ltTransportRecordStart;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RoundTap(
          key: const ValueKey('phone-stop'),
          tooltip: l.pendingStop,
          onTap: onStop,
          height: barHeight,
          diameter: 34,
          fill: LT.surface2,
          border: const BorderSide(color: LT.border),
          child: const Ms(LtIcons.stop, size: 18, color: LT.t1),
        ),
        _RoundTap(
          key: const ValueKey('phone-play'),
          tooltip: playLabel,
          onTap: onPlay,
          height: barHeight,
          diameter: 38,
          fill: LT.lime,
          child: Ms(playing ? LtIcons.pause : LtIcons.playArrow, size: 24, color: LT.bg),
        ),
        Opacity(
          opacity: canRecord ? 1 : .35,
          child: _RoundTap(
            key: const ValueKey('phone-record'),
            tooltip: recLabel,
            onTap: canRecord ? onRec : null,
            height: barHeight,
            diameter: 38,
            fill: recording ? LT.danger : LT.surface2,
            border: const BorderSide(color: LT.danger, width: 2),
            toggled: recording,
            child:
                recording
                    ? const Icon(Icons.stop_rounded, size: 20, color: LT.t1)
                    : const Icon(Icons.fiber_manual_record, size: 20, color: LT.danger),
          ),
        ),
      ],
    );
  }

  Widget _chip({
    required Key key,
    required String tooltip,
    required String semantics,
    required VoidCallback onTap,
    required double barHeight,
    required double chipHeight,
    required Widget child,
  }) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: semantics,
      hint: tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: barHeight,
          child: Center(
            child: Container(
              height: chipHeight,
              constraints: const BoxConstraints(minWidth: _hit),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  /// The folded right end: undo, redo, mixer and export in one menu.
  Widget _more(L10n l, double barHeight) => SizedBox(
    width: _hit,
    height: barHeight,
    child: PopupMenuButton<String>(
      key: const ValueKey('phone-editor-more'),
      tooltip: l.topBarMore,
      padding: EdgeInsets.zero,
      color: LT.surface,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 320),
      icon: const Ms(LtIcons.moreHoriz, size: 22, color: LT.t1),
      onSelected:
          (value) => switch (value) {
            'undo' => onUndo(),
            'redo' => onRedo(),
            'mixer' => onMixer(),
            _ => onExport(),
          },
      itemBuilder:
          (_) => [
            PopupMenuItem(value: 'undo', enabled: canUndo, child: Text(l.ltEditorUndo)),
            PopupMenuItem(value: 'redo', enabled: canRedo, child: Text(l.ltEditorRedo)),
            PopupMenuItem(value: 'mixer', child: Text(l.ltMixerTitle)),
            PopupMenuItem(value: 'export', child: Text(l.projectOptionExport)),
          ],
    ),
  );
}

/// A 44 px wide, bar-high press area around a plain icon. [on] = a lime disc
/// under it (the open mixer), [ringed] = a bordered disc (export).
class _IconTap extends StatelessWidget {
  const _IconTap({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.height,
    this.on = false,
    this.ringed = false,
    this.toggled,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double height;
  final bool on, ringed;
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final disc = on || ringed;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: toggled,
        label: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: PhoneTopBar._hit,
            height: height,
            child: Center(
              child: Opacity(
                opacity: enabled ? 1 : .35,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration:
                      disc
                          ? BoxDecoration(
                            color: on ? LT.lime : LT.surface2,
                            shape: BoxShape.circle,
                            border: on ? null : Border.all(color: LT.border),
                          )
                          : null,
                  child: Center(child: Ms(icon, size: 20, color: on ? LT.bg : LT.t1)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 44 px wide, bar-high press area around a round button of [diameter].
class _RoundTap extends StatelessWidget {
  const _RoundTap({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.height,
    required this.diameter,
    required this.fill,
    required this.child,
    this.border,
    this.toggled,
  });

  final String tooltip;
  final VoidCallback? onTap;
  final double height, diameter;
  final Color fill;
  final BorderSide? border;
  final bool? toggled;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      toggled: toggled,
      label: tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: PhoneTopBar._hit,
          height: height,
          child: Center(
            child: AnimatedContainer(
              duration: LTMotion.state,
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: border == null ? null : Border.fromBorderSide(border!),
              ),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    ),
  );
}
