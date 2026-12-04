// ui-007 G (docs/specs/ui/ui-007-top-bar-mixer.md "G. 믹서 패널"): the desktop
// mixer. Not a modal: a 172 px panel docked under the work area (left of the
// inspector), so the top bar, the track list and the grid stay usable and the
// volumes can be set while the song plays.
//
// One strip per track of the track list, in its order: colour dot + name,
// volume 0–100, Solo, Mute. Pan and groove live in the inspector's Track tab.
// The panel only shows; the editor owns the values and the handlers (the same
// ones the inspector and the phone mixer panel call).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../l10n/generated/app_localizations.dart';
import '../music/theory.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'touch_target.dart';

class DesktopMixerPanel extends StatefulWidget {
  const DesktopMixerPanel({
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

  /// Track id -> the name the track list / inspector shows (missing = the
  /// track's own label).
  final Map<String, String> names;
  final Map<String, double> vol;
  final Map<String, bool> mutes;
  final Set<String> solos;
  final void Function(String id, double v) onVol;
  final void Function(String id) onToggleSolo, onToggleMute;

  /// The close button and Esc (while the focus is inside the panel).
  final VoidCallback onClose;

  /// (ui-029 B: on a tablet the close button and the Solo / mute buttons
  /// take 44.)
  static double get headerHeight => touchSize(36, 45); // (44 and the line under it)
  static double get bodyHeight => touchSize(136, 150);
  static double get height => headerHeight + bodyHeight;

  /// A strip is never narrower than this: 960 x 600 still shows four.
  static const double minStripWidth = 150;

  @override
  State<DesktopMixerPanel> createState() => _DesktopMixerPanelState();
}

class _DesktopMixerPanelState extends State<DesktopMixerPanel> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: FocusTraversalGroup(
        child: Container(
          key: const ValueKey('mixer-panel'),
          height: DesktopMixerPanel.height,
          decoration: const BoxDecoration(
            color: LT.surface,
            border: Border(top: BorderSide(color: LT.border)),
          ),
          child: Column(
            children: [
              _header(l),
              Expanded(child: _strips(l)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(L10n l) => Container(
    height: DesktopMixerPanel.headerHeight,
    padding: const EdgeInsets.only(left: 16, right: 4),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: LT.border)),
    ),
    child: Row(
      children: [
        const Ms(LtIcons.tune, size: 16, color: LT.lime),
        const SizedBox(width: 8),
        Text(
          l.ltMixerTitle,
          style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            l.mixerPanelHint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 12, color: LT.t2),
          ),
        ),
        Tooltip(
          message: l.close,
          child: InkResponse(
            key: const ValueKey('mixer-panel-close'),
            radius: 18,
            onTap: widget.onClose,
            child: SizedBox(
              width: touchSize(36),
              height: touchSize(36),
              child: const Center(child: Ms(LtIcons.close, size: 18, color: LT.t2)),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _strips(L10n l) => LayoutBuilder(
    builder: (context, constraints) {
      final n = math.max(1, widget.tracks.length);
      final width = math.max(
        DesktopMixerPanel.minStripWidth,
        constraints.maxWidth / n,
      );
      final overflow = width * n > constraints.maxWidth + .5;
      return Scrollbar(
        controller: _scroll,
        thumbVisibility: overflow,
        child: SingleChildScrollView(
          key: const ValueKey('mixer-strips'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, meta) in widget.tracks.indexed)
                SizedBox(
                  width: width,
                  child: _strip(l, meta, last: i == widget.tracks.length - 1),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _strip(L10n l, TrackMeta meta, {required bool last}) {
    final id = meta.id;
    final name = widget.names[id] ?? meta.label;
    final volume = (widget.vol[id] ?? 0.85).clamp(0.0, 1.0).toDouble();
    final muted = widget.mutes[id] ?? false;
    final solo = widget.solos.contains(id);
    return Container(
      key: ValueKey('mixer-strip-$id'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      decoration: BoxDecoration(
        border: last ? null : const Border(right: BorderSide(color: LT.border)),
      ),
      child: Column(
        children: [
          Tooltip(
            message: name,
            waitDuration: const Duration(milliseconds: 600),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: meta.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(
                      size: 12,
                      weight: FontWeight.w700,
                      color: LT.t1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
                  child: Slider(
                    key: ValueKey('mixer-vol-$id'),
                    min: 0,
                    max: 100,
                    value: volume * 100,
                    activeColor: meta.color,
                    semanticFormatterCallback:
                        (v) => '$name ${l.inspectorVolume} ${v.round()}',
                    // the mixer's rule (sheet, inspector): no volume drag
                    // while muted
                    onChanged: muted ? null : (v) => widget.onVol(id, v / 100),
                  ),
                ),
              ),
              SizedBox(
                width: 34,
                child: Text(
                  '${(volume * 100).round()}',
                  key: ValueKey('mixer-vol-label-$id'),
                  textAlign: TextAlign.right,
                  style: LTType.mono(
                    size: 12,
                    weight: FontWeight.w700,
                    color: muted ? LT.t3 : LT.t1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // the two toggles share the strip (never wider than 150 px in all)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Row(
              children: [
                Expanded(
                  child: _toggle(
                    'mixer-solo-$id',
                    l.mixerSolo,
                    solo,
                    LT.lime,
                    LT.bg,
                    () => widget.onToggleSolo(id),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _toggle(
                    'mixer-mute-$id',
                    l.mixerMute,
                    muted,
                    LT.danger,
                    LT.t1,
                    () => widget.onToggleMute(id),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A 30 px text toggle: [fill] / [onFill] while on.
  Widget _toggle(
    String key,
    String label,
    bool on,
    Color fill,
    Color onFill,
    VoidCallback onTap,
  ) => TouchTarget(child: Semantics(
    toggled: on,
    child: TextButton(
      key: ValueKey(key),
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        backgroundColor: on ? fill : LT.surface2,
        foregroundColor: on ? onFill : LT.t2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.chip),
          side: BorderSide(color: on ? fill : LT.border),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: LTType.inter(
          size: 11,
          weight: FontWeight.w800,
          color: on ? onFill : LT.t2,
        ),
      ),
    ),
  ));
}
