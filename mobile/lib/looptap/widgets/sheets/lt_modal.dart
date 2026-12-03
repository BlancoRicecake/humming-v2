// LoopTap — centered modal card (prototype's Sheet/overlay). Dark scrim + a
// rounded surface card, dismissible by tapping the scrim.
import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

Future<T?> showLtModal<T>(
  BuildContext context, {
  required Widget child,
  double width = 420,
  bool dismissible = true,
  Widget Function(Widget card)? frame,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'modal',
    barrierColor: Colors.black.withValues(alpha: 0.65),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (dialogContext, __, ___) {
      final Widget card = Material(
        color: LT.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.sheet),
          side: const BorderSide(color: LT.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: child,
        ),
      );
      // A phone's notch and home indicator: the window stays clear of them,
      // 8 in from a notch (as the phone's own windows are). Where the screen
      // has neither (the PC) nothing changes.
      final safe = MediaQuery.paddingOf(dialogContext);
      return Padding(
        padding: EdgeInsets.fromLTRB(
          safe.left > 0 ? safe.left + 8 : 0,
          safe.top,
          safe.right > 0 ? safe.right + 8 : 0,
          safe.bottom,
        ),
        child: MediaQuery.removePadding(
          context: dialogContext,
          removeLeft: true,
          removeTop: true,
          removeRight: true,
          removeBottom: true,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: width,
                maxHeight: MediaQuery.of(dialogContext).size.height * 0.88,
              ),
              // (ui-028: the hum window's border shows the beat)
              child: frame == null ? card : frame(card),
            ),
          ),
        ),
      );
    },
    transitionBuilder:
        (_, anim, __, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween(begin: 0.97, end: 1.0).animate(anim),
            child: child,
          ),
        ),
  );
}
