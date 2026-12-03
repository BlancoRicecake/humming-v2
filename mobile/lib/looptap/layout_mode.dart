// Four questions that used to be one ("desktop?"), ui-029 (PWO-09):
//
//   wide       how the screens are laid out: the desktop layout (a PC, and a
//              tablet whose window is large enough) or the phone layout
//   desktopOs  the device is a PC (Windows, macOS, Linux): file windows, the
//              web checkout, a headset that cannot be asked about
//   touch      the device is used with fingers (Android, iOS): 44 px
//              targets, long presses, finger gestures
//   keys       a hardware keyboard has been seen (input_kind.dart)
//
// The editor, the song list and the windows that have a phone layout of
// their own ask here.
import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';

abstract final class LayoutMode {
  /// Tests: a PC (true) or a phone (false); null = the platform.
  static bool? debugDesktopOverride;

  /// The device is a PC.
  static bool get desktopOs =>
      debugDesktopOverride ?? (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  /// The device is used with fingers (a phone, a tablet).
  static bool get touch => !desktopOs;

  /// The least the desktop layout needs (the PC's own smallest window), and
  /// the least a device's screen is, on its shorter side, to count as a
  /// tablet.
  static const double minWideWidth = 960, minWideHeight = 600, minTabletShortSide = 600;

  /// Tests: the shorter side of the device's screen; null = the real one.
  static double? debugDeviceShortSide;

  /// The desktop layout is in use: a PC, or a tablet whose window is large
  /// enough now (split view, a resized window and a turn to portrait make it
  /// the phone layout). The caller is rebuilt when the window changes.
  static bool wide(BuildContext context) => wideFor(MediaQuery.sizeOf(context));

  /// [wide] without listening to the window (for initState).
  static bool wideNow(BuildContext context) {
    final window = context.getInheritedWidgetOfExactType<MediaQuery>()?.data.size;
    return window == null ? desktopOs : wideFor(window);
  }

  static bool wideFor(Size window) {
    if (desktopOs) return true;
    return window.width >= minWideWidth &&
        window.height >= minWideHeight &&
        _deviceShortSide(window) >= minTabletShortSide;
  }

  /// The shorter side of the device's screen in logical pixels (the window's
  /// own where the display is not known).
  static double _deviceShortSide(Size window) {
    final forced = debugDeviceShortSide;
    if (forced != null) return forced;
    final display = WidgetsBinding.instance.platformDispatcher.implicitView?.display;
    final ratio = display?.devicePixelRatio ?? 0;
    final side = display == null || ratio <= 0 ? 0.0 : display.size.shortestSide / ratio;
    return side > 0 ? side : window.shortestSide;
  }
}
