// ui-011 B, C (docs/specs/ui/ui-011-inspector.md): the pieces the desktop
// Notes tab is made of, shared by the piano roll (StepGrid) and the drum
// grid (DrumGrid). They only draw: every action is the grid's own callback
// and every ValueKey is the one the grid's phone rows use.
import 'package:flutter/material.dart';

import '../../theme/atoms.dart';
import '../../theme/tokens.dart';

/// One 34 px line: the item's name in the left 52 px, its controls after.
/// (40 px until 2026-12-01: with four lines of 40 the third action row was
/// cut by 23 px in the window as it first opens, 1264×681.)
class NotesLine extends StatelessWidget {
  const NotesLine({super.key, required this.name, required this.children});
  final String name;
  final List<Widget> children;
  static const double height = 34, nameWidth = 52;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: LT.border)),
    ),
    child: Row(
      children: [
        SizedBox(
          width: nameWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              name,
              maxLines: 1,
              style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1),
            ),
          ),
        ),
        const SizedBox(width: 6),
        ...children,
      ],
    ),
  );
}

/// A 34 px action row in two parts: the left (icon and name) does the action
/// at once, the right (the value now and a chevron) opens its settings.
class NotesActionRow extends StatelessWidget {
  const NotesActionRow({
    super.key,
    required this.actionKey,
    required this.settingsKey,
    required this.icon,
    required this.name,
    required this.value,
    required this.onAction,
    required this.onSettings,
    required this.settingsTip,
    this.onLongPress,
  });
  final String actionKey, settingsKey, name, value, settingsTip;
  final IconData icon;

  /// Null: nothing to act on (the row is dimmed; settings still open).
  final VoidCallback? onAction;
  final VoidCallback? onLongPress, onSettings;
  static const double height = 34;

  @override
  Widget build(BuildContext context) {
    final on = onAction != null;
    return Padding(
      // (4 px apart: with six tracks above, the three rows have to fit under
      // the four lines without scrolling)
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.chip),
          border: Border.all(color: LT.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextButton(
                key: ValueKey(actionKey),
                onPressed: onAction,
                onLongPress: onLongPress,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, height),
                  maximumSize: const Size(double.infinity, height),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.standard,
                  padding: const EdgeInsets.only(left: 10, right: 4),
                  alignment: Alignment.centerLeft,
                  shape: const RoundedRectangleBorder(),
                  foregroundColor: LT.t1,
                  disabledForegroundColor: LT.t3,
                ),
                child: Row(
                  children: [
                    Ms(icon, size: 16, color: on ? LT.t2 : LT.t3),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LTType.inter(
                          size: 12,
                          weight: FontWeight.w700,
                          color: on ? LT.t1 : LT.t3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Tooltip(
              message: settingsTip,
              child: InkResponse(
                key: ValueKey(settingsKey),
                onTap: onSettings,
                highlightShape: BoxShape.rectangle,
                child: SizedBox(
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, right: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 11, color: LT.t3),
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 16, color: LT.t3),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The folded "Advanced" box: a 34 px header that opens it, [children] under.
class NotesAdvancedBox extends StatelessWidget {
  const NotesAdvancedBox({
    super.key,
    required this.foldKey,
    required this.title,
    required this.open,
    required this.onToggle,
    required this.children,
  });
  final String foldKey, title;
  final bool open;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LTRadius.chip),
        border: Border.all(color: LT.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: GestureDetector(
              key: ValueKey(foldKey),
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: SizedBox(
                height: 34,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Icon(
                        open ? Icons.expand_more : Icons.chevron_right,
                        size: 16,
                        color: LT.t2,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
        ],
      ),
    ),
  );
}

/// A slider inside the Advanced box: its name, the slider, the value.
class NotesAdvancedSlider extends StatelessWidget {
  const NotesAdvancedSlider({
    super.key,
    required this.name,
    required this.slider,
    required this.value,
    required this.valueKey,
  });
  final String name, value, valueKey;
  final Widget slider;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 36,
    child: Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 64),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              name,
              maxLines: 1,
              style: LTType.inter(size: 11, weight: FontWeight.w700, color: LT.t2),
            ),
          ),
        ),
        Expanded(child: slider),
        SizedBox(
          width: 28,
          child: Text(
            value,
            key: ValueKey(valueKey),
            maxLines: 1,
            textAlign: TextAlign.right,
            style: LTType.mono(size: 11, color: LT.t2),
          ),
        ),
      ],
    ),
  );
}

/// The fixed footer under the Notes tab: icon buttons, each named by its
/// tooltip (48 px tall, every button at least 36 px).
class NotesFooter extends StatelessWidget {
  const NotesFooter({super.key, required this.children});
  final List<Widget> children;
  static const double height = 48;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: LT.border)),
    ),
    child: Row(
      children: [
        for (final child in children) Expanded(child: Center(child: child)),
      ],
    ),
  );
}

class NotesFooterIcon extends StatelessWidget {
  const NotesFooterIcon({
    super.key,
    required this.buttonKey,
    required this.icon,
    required this.name,
    required this.onPressed,
    this.color,
  });
  final String buttonKey, name;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Delete: the danger colour.
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: name,
    child: TextButton(
      key: ValueKey(buttonKey),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        fixedSize: const Size(44, 36),
        minimumSize: const Size(44, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.chip),
        ),
      ),
      child: Semantics(
        label: name,
        child: Ms(
          icon,
          size: 18,
          color: (color ?? LT.t2).withValues(alpha: onPressed == null ? .35 : 1),
        ),
      ),
    ),
  );
}
