// ui-020 E (docs/specs/ui/ui-020-phone-editor-skeleton.md "E. 믹서"): the
// phone mixer. A panel over everything under the top bar (the top bar stays,
// so play and stop work while it is open). One column per track: name, a
// vertical volume fader, the number, Solo and mute. Six tracks show without
// scrolling; from the seventh the columns scroll sideways.
//
// No groove button and no Pan here: Pan lives in the track window
// (phone_track_sheet.dart), and its value is saved and played as before.
// The panel only shows; the editor owns the values and the handlers.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/theory.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';

class PhoneMixerPanel extends StatefulWidget {
  const PhoneMixerPanel({
    super.key,
    required this.tracks,
    required this.names,
    required this.vol,
    required this.mutes,
    required this.solos,
    required this.onVol,
    required this.onToggleSolo,
    required this.onToggleMute,
    required this.onClose,
  });

  /// The track list's tracks, in its order.
  final List<TrackMeta> tracks;

  /// Track id -> the name shown everywhere else.
  final Map<String, String> names;
  final Map<String, double> vol;
  final Map<String, bool> mutes;
  final Set<String> solos;
  final void Function(String id, double v) onVol;
  final void Function(String id) onToggleSolo, onToggleMute;
  final VoidCallback onClose;

  /// A column is never narrower than this (six fit on a 667 px phone).
  static const double minStripWidth = 100;

  /// This many columns show without scrolling.
  static const int columnsInView = 6;

  /// The fader's height when the screen has the room.
  static const double faderHeight = 150;

  @override
  State<PhoneMixerPanel> createState() => _PhoneMixerPanelState();
}

class _PhoneMixerPanelState extends State<PhoneMixerPanel> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return GestureDetector(
      // a press beside the panel puts it away
      behavior: HitTestBehavior.opaque,
      onTap: widget.onClose,
      child: ColoredBox(
        color: LT.bg.withValues(alpha: .9),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Container(
              key: const ValueKey('phone-mixer-panel'),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: LT.surface,
                borderRadius: BorderRadius.circular(LTRadius.card),
                border: Border.all(color: LT.border),
              ),
              child: Column(
                children: [
                  _header(l),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => _strips(l, scaler, box),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(L10n l) => SizedBox(
    height: 40,
    child: Row(
      children: [
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            l.ltMixerTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 14, weight: FontWeight.w800),
          ),
        ),
        Tooltip(
          message: l.close,
          child: Semantics(
            button: true,
            label: l.close,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('phone-mixer-close'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onClose,
              child: const SizedBox(
                width: 48,
                height: 40,
                child: Center(child: Ms(LtIcons.close, size: 20, color: LT.t2)),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _strips(L10n l, TextScaler scaler, BoxConstraints box) {
    final n = math.max(1, widget.tracks.length);
    // up to six columns share the width; from the seventh they keep the
    // six-column width and the row scrolls sideways
    final width = math.max(
      PhoneMixerPanel.minStripWidth,
      box.maxWidth / math.min(n, PhoneMixerPanel.columnsInView),
    );
    final nameHeight = scaler.scale(12) * 1.3 + 8;
    final valueHeight = scaler.scale(12) * 1.3 + 4;
    const buttons = 44.0, pad = 10.0;
    // the fader takes what the screen leaves, 150 at most
    final fader = (box.maxHeight - nameHeight - valueHeight - buttons - pad)
        .clamp(72.0, PhoneMixerPanel.faderHeight);
    final column = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, meta) in widget.tracks.indexed)
          SizedBox(
            width: width,
            child: _strip(
              l,
              meta,
              fader: fader,
              nameHeight: nameHeight,
              valueHeight: valueHeight,
              last: i == widget.tracks.length - 1,
            ),
          ),
      ],
    );
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: width * n > box.maxWidth + .5,
      child: SingleChildScrollView(
        key: const ValueKey('mixer-strips'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        // (very large text on a low screen: the columns scroll down)
        child: SizedBox(
          height: box.maxHeight,
          child: SingleChildScrollView(child: column),
        ),
      ),
    );
  }

  Widget _strip(
    L10n l,
    TrackMeta meta, {
    required double fader,
    required double nameHeight,
    required double valueHeight,
    required bool last,
  }) {
    final id = meta.id;
    final name = widget.names[id] ?? meta.label;
    final volume = (widget.vol[id] ?? 0.85).clamp(0.0, 1.0).toDouble();
    final muted = widget.mutes[id] ?? false;
    final solo = widget.solos.contains(id);
    return Container(
      key: ValueKey('mixer-strip-$id'),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        border: last ? null : const Border(right: BorderSide(color: LT.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: nameHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Ms(meta.icon, size: 14, color: meta.color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    name,
                    key: ValueKey('mixer-name-$id'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 12, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: fader,
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 6,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                  inactiveTrackColor: LT.surface3,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Slider(
                  key: ValueKey('mixer-vol-$id'),
                  min: 0,
                  max: 100,
                  value: volume * 100,
                  activeColor: meta.color,
                  semanticFormatterCallback:
                      (v) => '$name ${l.inspectorVolume} ${v.round()}',
                  // the mixer's rule: no volume drag while muted
                  onChanged: muted ? null : (v) => widget.onVol(id, v / 100),
                ),
              ),
            ),
          ),
          SizedBox(
            height: valueHeight,
            child: Center(
              child: Text(
                '${(volume * 100).round()}',
                key: ValueKey('mixer-vol-label-$id'),
                maxLines: 1,
                style: LTType.mono(
                  size: 12,
                  weight: FontWeight.w700,
                  color: muted ? LT.t3 : LT.t1,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: _toggle(
                    key: 'mixer-solo-$id',
                    tip: l.mixerSolo,
                    on: solo,
                    fill: LT.lime,
                    onTap: () => widget.onToggleSolo(id),
                    // (a narrow strip with large text: the word gets
                    // smaller, it is never cut to "S…")
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l.mixerSolo,
                        maxLines: 1,
                        softWrap: false,
                        style: LTType.inter(
                          size: 11,
                          weight: FontWeight.w800,
                          color: solo ? LT.bg : LT.t2,
                        ),
                      ),
                    ),
                  ),
                ),
                _toggle(
                  key: 'mixer-mute-$id',
                  tip: l.mixerMute,
                  on: muted,
                  fill: LT.danger,
                  onTap: () => widget.onToggleMute(id),
                  child: Ms(
                    muted ? LtIcons.volumeOff : LtIcons.volumeUp,
                    size: 16,
                    color: muted ? LT.t1 : LT.t2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A 44 px press area around a 30 px pill; [fill] while on.
  Widget _toggle({
    required String key,
    required String tip,
    required bool on,
    required Color fill,
    required VoidCallback onTap,
    required Widget child,
  }) => Tooltip(
    message: tip,
    child: Semantics(
      button: true,
      toggled: on,
      label: tip,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 30,
              constraints: const BoxConstraints(minWidth: 38),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? fill : LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: on ? fill : LT.border),
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}
