// ui-021 D (PWO-02): the row that comes up from the bottom of the phone's
// piano roll while notes are picked. From the left: how many, quantize, add
// a chord, arpeggio, the velocity (a slider and its number), copy, delete,
// and "more" (the rest of what the phone could do with picked notes).
//
// The row floats over the roll's last 52 px: the roll is never resized, so
// no note moves when the row comes or goes.
//
// When the screen is narrow the three named buttons drop their words (a
// long press says the name); narrower still, the row scrolls sideways. The
// slider is never narrower than [minSliderWidth].
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/atoms.dart';
import '../theme/tokens.dart';

/// One of the three named buttons: a tap does it, a long press opens its
/// settings.
class PhoneSelectionAction {
  const PhoneSelectionAction({
    required this.id,
    required this.icon,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  /// The button's key is `phone-sel-<id>`.
  final String id;
  final IconData icon;
  final String label;

  /// null: drawn dim (nothing that can be changed is picked).
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
}

class PhoneSelectionRow extends StatelessWidget {
  const PhoneSelectionRow({
    super.key,
    required this.countLabel,
    required this.actions,
    required this.velocityLabel,
    required this.velocity,
    required this.onVelocityStart,
    required this.onVelocityChanged,
    required this.onVelocityEnd,
    required this.copyTooltip,
    required this.onCopy,
    required this.deleteTooltip,
    required this.onDelete,
    required this.moreTooltip,
    required this.onMore,
    this.accent = LT.lime,
  });

  static const height = 52.0, minSliderWidth = 96.0;

  /// "2 notes".
  final String countLabel;
  final List<PhoneSelectionAction> actions;

  /// "Velocity", and what the slider shows (1..127: the one value, or the
  /// average of several).
  final String velocityLabel;
  final int velocity;

  /// null (all three): nothing that can be changed is picked.
  final VoidCallback? onVelocityStart;
  final ValueChanged<int>? onVelocityChanged;
  final VoidCallback? onVelocityEnd;

  final String copyTooltip, deleteTooltip, moreTooltip;
  final VoidCallback? onCopy, onDelete, onMore;
  final Color accent;

  static const _labelSize = 12.0, _iconSize = 17.0;
  TextStyle _text(Color color, {FontWeight weight = FontWeight.w700}) =>
      LTType.inter(size: _labelSize, weight: weight, color: color);

  double _width(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      // (what a Text would draw: the inherited style's spacing too)
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.width + 1;
  }

  Widget _action(PhoneSelectionAction a, {required bool words}) {
    final on = a.onTap != null;
    final fg = on ? LT.t1 : LT.t3;
    final button = Semantics(
      button: true,
      enabled: on,
      label: words ? null : a.label,
      child: GestureDetector(
        key: ValueKey('phone-sel-${a.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: a.onTap,
        onLongPress: on ? a.onLongPress : null,
        child: SizedBox(
          height: height,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 36,
              constraints: const BoxConstraints(minWidth: 44),
              padding: EdgeInsets.symmetric(horizontal: words ? 12 : 0),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.control),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Ms(a.icon, size: _iconSize, color: on ? LT.t2 : LT.t3),
                  if (words) ...[
                    const SizedBox(width: 6),
                    Text(a.label, maxLines: 1, style: _text(fg)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // (with words a long press is the settings; without, the settings still,
    // and the name is read out)
    return button;
  }

  Widget _iconButton(String id, IconData icon, String tooltip, VoidCallback? onTap, {Color? color}) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: GestureDetector(
        key: ValueKey('phone-sel-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: height,
          child: Center(child: Ms(icon, size: 19, color: onTap == null ? LT.t3 : (color ?? LT.t2))),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final can = onVelocityChanged != null;
    return LayoutBuilder(
      builder: (context, box) {
        final countW = _width(context, countLabel, _text(LT.t1, weight: FontWeight.w800));
        final velW = _width(context, velocityLabel, _text(LT.t2));
        final valueW = _width(context, '127', LTType.mono(size: 12, weight: FontWeight.w700));
        double actionsW({required bool words}) => [
          for (final a in actions)
            (words ? math.max(44.0, 24 + _iconSize + 6 + _width(context, a.label, _text(LT.t1))) : 44.0) + 6,
        ].fold(0.0, (a, b) => a + b);
        double total({required bool words}) =>
            12 + countW + 8 + actionsW(words: words) + 6 + velW + 4 + minSliderWidth + 4 + valueW + 4 + 44 * 3 + 4;
        final words = total(words: true) <= box.maxWidth;
        final fits = words || total(words: false) <= box.maxWidth;

        final slider = SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            activeTrackColor: accent,
            inactiveTrackColor: LT.surface3,
            thumbColor: accent,
            overlayColor: accent.withValues(alpha: .12),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          ),
          child: Slider(
            key: const ValueKey('phone-sel-velocity'),
            min: 1,
            max: 127,
            value: velocity.clamp(1, 127).toDouble(),
            semanticFormatterCallback: (v) => '${v.round()}',
            onChangeStart: can ? (_) => onVelocityStart?.call() : null,
            onChanged: can ? (v) => onVelocityChanged!(v.round()) : null,
            onChangeEnd: can ? (_) => onVelocityEnd?.call() : null,
          ),
        );
        final children = <Widget>[
          const SizedBox(width: 12),
          Text(
            countLabel,
            key: const ValueKey('phone-sel-count'),
            maxLines: 1,
            style: _text(LT.t1, weight: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          for (final a in actions) ...[_action(a, words: words), const SizedBox(width: 6)],
          const SizedBox(width: 6),
          Text(velocityLabel, maxLines: 1, style: _text(LT.t2)),
          const SizedBox(width: 4),
          if (fits) Expanded(child: slider) else SizedBox(width: minSliderWidth, child: slider),
          const SizedBox(width: 4),
          SizedBox(
            width: valueW,
            child: Text(
              '$velocity',
              key: const ValueKey('phone-sel-velocity-value'),
              textAlign: TextAlign.right,
              maxLines: 1,
              style: LTType.mono(size: 12, weight: FontWeight.w700, color: can ? LT.t1 : LT.t3),
            ),
          ),
          const SizedBox(width: 4),
          _iconButton('copy', LtIcons.copy, copyTooltip, onCopy),
          _iconButton('delete', LtIcons.delete, deleteTooltip, onDelete, color: LT.danger),
          _iconButton('more', LtIcons.moreHoriz, moreTooltip, onMore),
          const SizedBox(width: 4),
        ];
        return Material(
          key: const ValueKey('phone-selection-row'),
          color: LT.surface,
          shape: const Border(top: BorderSide(color: LT.border)),
          child: SizedBox(
            height: height,
            child:
                fits
                    ? Row(children: children)
                    : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(mainAxisSize: MainAxisSize.min, children: children),
                    ),
          ),
        );
      },
    );
  }
}
