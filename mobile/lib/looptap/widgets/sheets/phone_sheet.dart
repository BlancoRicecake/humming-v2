// ui-025 A (PWO-06, docs/specs/ui/ui-025-phone-sheets.md): the phone's
// window frame for a landscape screen. Almost the whole screen (8 px in from
// the safe area's sides), a 44 px top row (title, close) and the body in two
// columns that scroll on their own. A column may keep something always in
// view under its scroll (the export button, the subscribe button). Export,
// subscription and settings use it; the account window joins in PWO-07.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';

/// Open a window drawn with [PhoneSheet]. A press outside or "back" closes
/// it; a window that must stay (a file being made) wraps itself in a
/// `PopScope(canPop: false)`.
///
/// [dim] false (ui-030, the small windows over the grid): the screen behind
/// stays readable, so what was applied shows at once.
Future<T?> showPhoneSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String label = 'sheet',
  bool dim = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: Colors.black.withValues(alpha: dim ? .65 : .3),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (context, _, _) => builder(context),
    transitionBuilder:
        (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween(begin: .98, end: 1.0).animate(anim), child: child),
        ),
  );
}

/// The frame. [left] and [right] are the two columns' scrolling contents;
/// [leftFooter] / [rightFooter] stay in view under them.
class PhoneSheet extends StatelessWidget {
  const PhoneSheet({
    super.key,
    required this.title,
    this.leading,
    this.sub,
    this.under,
    this.actions = const [],
    this.onBack,
    this.canClose = true,
    required Widget this.left,
    required Widget this.right,
    this.leftFooter,
    this.rightFooter,
    this.bottom,
    this.leftFlex = 1,
    this.rightFlex = 1,
  }) : body = null,
       small = false,
       top = null,
       maxWidth = null,
       wrap = null;

  /// ui-030: the small window. The same top row and columns, as high as
  /// what is in it (it stops at the screen and its columns scroll then), at
  /// most [maxWidth] wide, in the middle of the screen or [top] px from its
  /// top (under the editor's two rows, so the grid shows). Either two
  /// columns ([left], [right]) or one [body].
  const PhoneSheet.small({
    super.key,
    required this.title,
    this.leading,
    this.sub,
    this.under,
    this.actions = const [],
    this.onBack,
    this.canClose = true,
    this.left,
    this.right,
    this.leftFooter,
    this.rightFooter,
    this.body,
    this.bottom,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.top,
    double this.maxWidth = 720,
    this.wrap,
  }) : small = true,
       assert((body == null) != (left == null), 'two columns or one body'),
       assert((left == null) == (right == null));

  /// ui-026 C: one scrolling [body] across the window (a list in a grid of
  /// its own) instead of the two columns.
  const PhoneSheet.single({
    super.key,
    required this.title,
    this.leading,
    this.sub,
    this.under,
    this.actions = const [],
    this.onBack,
    this.canClose = true,
    required Widget this.body,
    this.bottom,
  }) : left = null,
       right = null,
       leftFooter = null,
       rightFooter = null,
       leftFlex = 1,
       rightFlex = 1,
       small = false,
       top = null,
       maxWidth = null,
       wrap = null;

  final String title;

  /// Before the title (the subscription window's mark).
  final Widget? leading;

  /// Small words beside the title.
  final String? sub;

  /// One line under the top row, across both columns.
  final Widget? under;

  /// Buttons before "close" (use [PhoneSheetIcon]).
  final List<Widget> actions;

  /// A "back" arrow before the title (an inner page of the same window).
  final VoidCallback? onBack;

  /// false: "close" is dim and takes no press.
  final bool canClose;

  /// The two columns ([PhoneSheet.single] has [body] instead).
  final Widget? left, right;
  final Widget? leftFooter, rightFooter;

  /// The one scrolling area of [PhoneSheet.single] (key `phone-sheet-body`).
  final Widget? body;

  /// One line under both columns (the settings window's version).
  final Widget? bottom;
  final int leftFlex, rightFlex;

  /// ui-030: [PhoneSheet.small].
  final bool small;

  /// The small window's place from the top of the screen (null: the middle).
  final double? top;
  final double? maxWidth;

  /// Something drawn around the small window's card (the hum window's
  /// border that shows the beat).
  final Widget Function(Widget card)? wrap;

  /// The widest and tallest the frame gets (a tablet: the phone layout until
  /// PWO-09).
  static const maxSize = Size(860, 420);

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final safe = MediaQuery.paddingOf(context);
    // (a keyboard: the window ends above it, and its columns scroll)
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    Widget column(String side, Widget child, Widget? footer) {
      final scroll = SingleChildScrollView(key: ValueKey('phone-sheet-$side'), child: child);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // (the small window: as high as what is in it)
        mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
        children: [
          small ? Flexible(child: scroll) : Expanded(child: scroll),
          if (footer != null) ...[const SizedBox(height: 8), footer],
        ],
      );
    }

    final columns = Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottom == null ? 12 : 4),
      child:
          body != null
              ? column('body', body!, null)
              : Row(
                crossAxisAlignment: small ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: leftFlex, child: column('left', left!, leftFooter)),
                  const SizedBox(width: 16),
                  Expanded(flex: rightFlex, child: column('right', right!, rightFooter)),
                ],
              ),
    );
    final Widget frame = Material(
      key: const ValueKey('phone-sheet'),
      color: LT.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.card),
        side: const BorderSide(color: LT.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
        children: [
          SizedBox(
            key: const ValueKey('phone-sheet-top'),
            height: 44,
            child: Row(
              children: [
                if (onBack != null)
                  PhoneSheetIcon(
                    key: const ValueKey('phone-sheet-back'),
                    icon: LtIcons.arrowBack,
                    tooltip: l.ltEditorBack,
                    onTap: onBack,
                  )
                else
                  const SizedBox(width: 16),
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        flex: 3,
                        child: Text(
                          title,
                          key: const ValueKey('phone-sheet-title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1),
                        ),
                      ),
                      if (sub != null) ...[
                        const SizedBox(width: 10),
                        Flexible(
                          flex: 2,
                          child: Text(
                            sub!,
                            key: const ValueKey('phone-sheet-sub'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.mono(size: 11, color: LT.t3),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ...actions,
                PhoneSheetIcon(
                  key: const ValueKey('phone-sheet-close'),
                  icon: LtIcons.close,
                  tooltip: l.close,
                  onTap: canClose ? () => Navigator.of(context).maybePop() : null,
                ),
              ],
            ),
          ),
          if (under != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: under),
          small ? Flexible(child: columns) : Expanded(child: columns),
          if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 6, 4), child: bottom),
        ],
      ),
    );
    return Padding(
      // 8 in from the notch and the screen's sides; the home indicator's
      // strip at the bottom is all the room the window leaves there
      padding: EdgeInsets.fromLTRB(
        safe.left + 8,
        math.max(safe.top, 8),
        safe.right + 8,
        math.max(safe.bottom, 8) + keyboard,
      ),
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        child: LayoutBuilder(
          builder: (context, box) {
            if (small) {
              // (the outer padding already keeps clear of the screen's top)
              final down = top == null ? 0.0 : math.max(0.0, top! - math.max(safe.top, 8));
              final card = wrap == null ? frame : wrap!(frame);
              return Align(
                alignment: top == null ? Alignment.center : Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: down),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth ?? 720),
                    child: card,
                  ),
                ),
              );
            }
            // a tablet: not the whole screen
            final big = box.maxHeight > maxSize.height + 60;
            return Center(
              child: ConstrainedBox(
                constraints:
                    big
                        ? BoxConstraints(maxWidth: maxSize.width, maxHeight: maxSize.height)
                        : const BoxConstraints(),
                child: frame,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A 44 x 44 icon button of the frame's top row (a long press says its
/// name).
class PhoneSheetIcon extends StatelessWidget {
  const PhoneSheetIcon({super.key, required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        maximumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Ms(icon, size: 20, color: onTap == null ? LT.t3 : LT.t2),
    );
  }
}
