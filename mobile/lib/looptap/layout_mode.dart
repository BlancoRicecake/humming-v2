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

  /// The desktop layout is in use.
  static bool wide(BuildContext context) => desktopOs;
}
