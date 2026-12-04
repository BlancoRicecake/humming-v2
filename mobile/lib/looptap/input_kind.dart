// ui-029 (PWO-09): what is known about the input while the app runs, for a
// tablet that shows the desktop layout.
//
//   fingers  how many fingers are on the screen now (two: the timeline is
//            moved and zoomed, and nothing is scrubbed under them)
//   keys     a hardware keyboard has been seen. A PC always has one. A
//            touch device has none until a key is pressed outside a text
//            field (a key of the on-screen keyboard goes to a text field);
//            from then on, until the app is closed. Nothing says when a
//            keyboard is taken away.
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'layout_mode.dart';

class InputKind {
  InputKind._();
  static final InputKind instance = InputKind._();

  bool _started = false;
  final Set<int> _touches = {};

  /// Fingers on the screen now.
  int get fingers => _touches.length;

  /// A hardware key was pressed (a touch device).
  final ValueNotifier<bool> keysSeen = ValueNotifier<bool>(false);

  /// Tests: there is a keyboard (true) or none (false); null = as seen.
  @visibleForTesting
  static bool? debugKeys;

  /// The key names, the shortcut window's button and the key badges are
  /// shown.
  bool get keys => debugKeys ?? (LayoutMode.desktopOs || keysSeen.value);

  /// Listen (once; the editor and the song list call it).
  void start() {
    // (the keyboard's handlers can be cleared under us, as the test binding
    // does between tests: put ours back every time)
    HardwareKeyboard.instance.removeHandler(_key);
    HardwareKeyboard.instance.addHandler(_key);
    if (_started) return;
    _started = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  void _pointer(PointerEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    if (event is PointerDownEvent) {
      _touches.add(event.pointer);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _touches.remove(event.pointer);
    }
  }

  bool _key(KeyEvent event) {
    if (event is KeyDownEvent && !keysSeen.value && !_typing) keysSeen.value = true;
    return false; // (seen only: the key goes on to whoever handles it)
  }

  /// A text field has the focus (its keys may come from the screen's own
  /// keyboard).
  bool get _typing =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
}
