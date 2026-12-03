// ui-021 (PWO-02, docs/specs/ui/ui-021-phone-note-entry.md): the parts of
// the phone's tool row on a melody / bass track: a row of options with one
// chosen (pads | grid, single | chord | power, the three grid tools), the
// octave stepper, the hum button, and the "more" button with its menu.
//
// Every part is as tall as the row (40, or 48 with large text), so the whole
// height takes the press; what is drawn inside is smaller.
import 'package:flutter/material.dart';

import '../theme/atoms.dart';
import '../theme/tokens.dart';

/// One option of [PhoneSegments]: words or an icon (an icon needs [tooltip]:
/// a long press says its name).
class PhoneSegment<T> {
  const PhoneSegment(this.value, this.id, {this.label, this.icon, this.tooltip, this.onLongPress, this.enabled = true})
    : assert(label != null || icon != null);
  final T value;

  /// false: this option alone is dim and takes no press.
  final bool enabled;

  /// The option's key is `<segments id>-<id>`.
  final String id;
  final String? label;
  final IconData? icon;
  final String? tooltip;

  /// A long press on words (an icon's long press is its tooltip).
  final VoidCallback? onLongPress;
}

/// Options side by side in one pill, one of them chosen (lime).
class PhoneSegments<T> extends StatelessWidget {
  const PhoneSegments({
    super.key,
    required this.id,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 40,
    this.enabled = true,
    this.color = LT.lime,
  });

  /// The chosen option's colour (the tool row's is lime; a track's own
  /// screen may use the track's colour).
  final Color color;

  final String id;
  final List<PhoneSegment<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;

  /// false: drawn dim, takes no press.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget option(PhoneSegment<T> o) {
      final on = o.value == value;
      final fg = on ? LT.bg : LT.t2;
      final can = enabled && o.enabled;
      Widget child = Container(
        height: 28,
        constraints: const BoxConstraints(minWidth: 38),
        padding: EdgeInsets.symmetric(horizontal: o.label != null ? 12 : 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(LTRadius.pill),
        ),
        child:
            o.label != null
                ? Text(
                  o.label!,
                  maxLines: 1,
                  style: LTType.inter(size: 12, weight: FontWeight.w700, color: fg),
                )
                : Ms(o.icon!, size: 17, color: fg),
      );
      if (!o.enabled) child = Opacity(opacity: .4, child: child);
      child = Semantics(
        button: true,
        selected: on,
        enabled: can,
        label: o.label == null ? o.tooltip : null,
        child: GestureDetector(
          key: ValueKey('$id-${o.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: can ? () => onChanged(o.value) : null,
          onLongPress: can ? o.onLongPress : null,
          // the whole height of the row takes the press
          child: SizedBox(height: height, child: Center(widthFactor: 1, child: child)),
        ),
      );
      // (words with a tooltip: why the option is off)
      return o.tooltip != null && (o.label == null || !o.enabled) ? Tooltip(message: o.tooltip!, child: child) : child;
    }

    return Opacity(
      opacity: enabled ? 1 : .4,
      child: SizedBox(
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Center(
                child: Container(
                  height: 34,
                  decoration: BoxDecoration(
                    color: LT.surface2,
                    borderRadius: BorderRadius.circular(LTRadius.pill),
                    border: Border.all(color: LT.border),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [for (final o in options) option(o)]),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Octave − 0 +": the pads' octave shift.
class PhoneOctave extends StatelessWidget {
  const PhoneOctave({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.downTooltip,
    required this.upTooltip,
    this.min = -2,
    this.max = 2,
    this.height = 40,
  });

  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;
  final String downTooltip, upTooltip;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget step(String key, IconData icon, String tooltip, int to) {
      final can = to >= min && to <= max;
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          enabled: can,
          label: tooltip,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: can ? () => onChanged(to) : null,
            child: SizedBox(
              width: 34,
              height: height,
              child: Center(child: Ms(icon, size: 15, color: can ? LT.t1 : LT.t3)),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Center(
              child: Container(
                height: 34,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                  border: Border.all(color: LT.border),
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 12),
              Text(label, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2)),
              step('phone-pad-octave-down', LtIcons.remove, downTooltip, value - 1),
              SizedBox(
                width: 20,
                child: Text(
                  value > 0 ? '+$value' : '$value',
                  key: const ValueKey('phone-pad-octave-value'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: LTType.mono(size: 12, weight: FontWeight.w700, color: LT.t1),
                ),
              ),
              step('phone-pad-octave-up', LtIcons.add, upTooltip, value + 1),
              const SizedBox(width: 2),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Hum": the lime button at the right end of the row. [compact]: the icon
/// alone (a long press says its name).
class PhoneHumButton extends StatelessWidget {
  const PhoneHumButton({super.key, required this.label, required this.onTap, this.compact = false, this.height = 40});

  final String label;
  final VoidCallback? onTap;
  final bool compact;
  final double height;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      enabled: onTap != null,
      label: compact ? label : null,
      child: GestureDetector(
        key: const ValueKey('phone-hum'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 32,
              constraints: const BoxConstraints(minWidth: 44),
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 14),
              decoration: BoxDecoration(color: LT.lime, borderRadius: BorderRadius.circular(LTRadius.pill)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Ms(LtIcons.mic, size: 16, color: LT.bg),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(label, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.bg)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return compact ? Tooltip(message: label, child: button) : button;
  }
}

/// "⋯" at the right end of the row. [onTap] gets where the button is, for
/// the menu to open under it.
class PhoneMoreButton extends StatelessWidget {
  const PhoneMoreButton({super.key, required this.tooltip, required this.onTap, this.height = 40});

  final String tooltip;
  final ValueChanged<Rect> onTap;
  final double height;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: Builder(
        builder:
            (context) => GestureDetector(
              key: const ValueKey('phone-tool-more'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final box = context.findRenderObject() as RenderBox;
                onTap(box.localToGlobal(Offset.zero) & box.size);
              },
              child: SizedBox(
                width: 44,
                height: height,
                child: const Center(child: Ms(LtIcons.moreHoriz, size: 20, color: LT.t2)),
              ),
            ),
      ),
    ),
  );
}

// ── the "more" menu ─────────────────────────────────────────────────
/// A row of the menu.
sealed class PhoneMoreItem {
  const PhoneMoreItem(this.id, this.icon, this.label);

  /// The row's key is `phone-more-<id>`.
  final String id;
  final IconData icon;
  final String label;
}

/// A press does it and closes the menu.
class PhoneMoreAction extends PhoneMoreItem {
  const PhoneMoreAction(super.id, super.icon, super.label, {required this.onTap});

  /// null: drawn dim.
  final VoidCallback? onTap;
}

/// A switch; the menu stays open.
class PhoneMoreSwitch extends PhoneMoreItem {
  const PhoneMoreSwitch(
    super.id,
    super.icon,
    super.label, {
    required this.value,
    required this.onChanged,
    this.enabled,
  });
  final bool Function() value;
  final ValueChanged<bool> onChanged;

  /// false: drawn dim, takes no press.
  final bool Function()? enabled;
}

/// "− +" (and a value between them, if any); the menu stays open. The
/// buttons' keys are `phone-more-<id>-minus` / `-plus`, the value's
/// `phone-more-<id>-value`.
class PhoneMoreStepper extends PhoneMoreItem {
  const PhoneMoreStepper(
    super.id,
    super.icon,
    super.label, {
    required this.onMinus,
    required this.onPlus,
    required this.canMinus,
    required this.canPlus,
    this.value,
    this.minusTooltip,
    this.plusTooltip,
  });
  final VoidCallback onMinus, onPlus;
  final bool Function() canMinus, canPlus;
  final String Function()? value;
  final String? minusTooltip, plusTooltip;
}

/// The menu of the "⋯" button: a card under [anchor] (moved up when the
/// screen is too short; it scrolls when it still does not fit).
Future<void> showPhoneMoreMenu(BuildContext context, {required Rect anchor, required List<PhoneMoreItem> items}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: .35),
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (context, __, ___) => _PhoneMoreMenu(anchor: anchor, items: items),
    transitionBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
  );
}

class _PhoneMoreMenu extends StatefulWidget {
  const _PhoneMoreMenu({required this.anchor, required this.items});
  final Rect anchor;
  final List<PhoneMoreItem> items;

  @override
  State<_PhoneMoreMenu> createState() => _PhoneMoreMenuState();
}

class _PhoneMoreMenuState extends State<_PhoneMoreMenu> {
  static const _rowHeight = 44.0, _width = 292.0;

  Widget _row(PhoneMoreItem item) {
    Widget label(bool on) => Expanded(
      child: Text(
        item.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: LTType.inter(size: 13, weight: FontWeight.w700, color: on ? LT.t1 : LT.t3),
      ),
    );
    Widget frame(List<Widget> trailing, {required bool on}) => SizedBox(
      height: _rowHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 8),
        child: Row(
          children: [
            Ms(item.icon, size: 18, color: on ? LT.t2 : LT.t3),
            const SizedBox(width: 12),
            label(on),
            ...trailing,
          ],
        ),
      ),
    );
    switch (item) {
      case PhoneMoreAction():
        final onTap = item.onTap;
        return Semantics(
          button: true,
          enabled: onTap != null,
          child: InkWell(
            key: ValueKey('phone-more-${item.id}'),
            onTap:
                onTap == null
                    ? null
                    : () {
                      Navigator.of(context).pop();
                      onTap();
                    },
            child: frame(const [SizedBox(width: 8)], on: onTap != null),
          ),
        );
      case PhoneMoreSwitch():
        final on = item.value();
        final can = item.enabled?.call() ?? true;
        return MergeSemantics(
          child: InkWell(
            key: ValueKey('phone-more-${item.id}'),
            onTap: can ? () => setState(() => item.onChanged(!on)) : null,
            child: frame([
              // (the row takes the press; the switch only shows the value)
              IgnorePointer(
                child: Switch(
                  key: ValueKey('phone-more-${item.id}-switch'),
                  value: on,
                  activeThumbColor: LT.bg,
                  activeTrackColor: LT.lime,
                  onChanged: can ? (_) {} : null,
                ),
              ),
            ], on: can),
          ),
        );
      case PhoneMoreStepper():
        Widget step(String suffix, IconData icon, bool can, VoidCallback act, String? tooltip) {
          final button = Semantics(
            button: true,
            enabled: can,
            label: tooltip,
            child: InkResponse(
              key: ValueKey('phone-more-${item.id}-$suffix'),
              radius: 22,
              onTap: can ? () => setState(act) : null,
              child: SizedBox(
                width: 44,
                height: _rowHeight,
                child: Center(child: Ms(icon, size: 17, color: can ? LT.t1 : LT.t3)),
              ),
            ),
          );
          return tooltip == null ? button : Tooltip(message: tooltip, child: button);
        }

        final value = item.value?.call();
        return KeyedSubtree(
          key: ValueKey('phone-more-${item.id}'),
          child: frame([
            step('minus', LtIcons.remove, item.canMinus(), item.onMinus, item.minusTooltip),
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Text(
                  value,
                  key: ValueKey('phone-more-${item.id}-value'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: LTType.mono(size: 12, weight: FontWeight.w700, color: LT.t1),
                ),
              ),
            step('plus', LtIcons.add, item.canPlus(), item.onPlus, item.plusTooltip),
          ], on: true),
        );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _layout);

  Widget _layout(BuildContext context, BoxConstraints screen) {
    // (the room there really is: the route fills the screen)
    final size = Size(screen.maxWidth, screen.maxHeight);
    final safe = MediaQuery.paddingOf(context);
    const gap = 8.0;
    final maxHeight = size.height - safe.top - safe.bottom - gap * 2;
    final height = (widget.items.length * _rowHeight + 12).clamp(0.0, maxHeight);
    // under the button; up when it would leave the screen
    final top = (widget.anchor.bottom + 4).clamp(safe.top + gap, size.height - safe.bottom - gap - height);
    final right = (size.width - widget.anchor.right).clamp(safe.right + gap, double.infinity);
    return Stack(
      children: [
        Positioned(
          top: top.toDouble(),
          right: right.toDouble(),
          width: _width.clamp(0.0, size.width - safe.left - safe.right - gap * 2),
          height: height.toDouble(),
          child: Material(
            key: const ValueKey('phone-more-menu'),
            color: LT.surface,
            elevation: 6,
            shadowColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LTRadius.card),
              side: const BorderSide(color: LT.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [for (final item in widget.items) _row(item)]),
            ),
          ),
        ),
      ],
    );
  }
}
