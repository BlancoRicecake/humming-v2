// Which of the two layouts is in use: the desktop one (Windows, macOS,
// Linux) or the phone one (phones, and tablets until PWO-09). The editor,
// the song list and the windows that have a phone layout of their own
// (ui-025: export, subscription, settings) ask here.
import 'dart:io' show Platform;

abstract final class LayoutMode {
  /// Tests: force the desktop (true) or the phone (false) layout.
  static bool? debugDesktopOverride;

  static bool get desktop =>
      debugDesktopOverride ?? (Platform.isWindows || Platform.isMacOS || Platform.isLinux);
}
