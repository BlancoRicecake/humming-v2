// ui-029 E (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): a tablet
// shows the desktop layout without what belongs to a keyboard, until a
// hardware key is pressed: the shortcut window's button, the key names in
// the tooltips, the drum pads' keys and the "play keys" button.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/input_kind.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';

import '../support/phone_editor.dart';

const _tablet = Size(1180, 820);

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDeviceShortSide = 820;
    InputKind.instance.keysSeen.value = false;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.inspectorOpen.value = true;
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    InputKind.instance.keysSeen.value = false;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, {bool pc = false}) async {
    if (pc) LayoutMode.debugDesktopOverride = true;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(tracks: const ['melody', 'drums']), size: _tablet, locale: 'en');
    expect(find.byType(DesktopTopBar), findsOneWidget);
  }

  Future<void> drums(WidgetTester tester) async {
    tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('drums');
    await tester.pumpAndSettle();
  }

  bool keyNamesInTooltips(WidgetTester tester) => tester
      .widgetList<Tooltip>(find.byType(Tooltip))
      .any((t) => (t.message ?? '').contains('Ctrl') || (t.message ?? '').contains('· Space'));

  testWidgets('16. no keyboard seen: no shortcut button, no key names in the tooltips, no pad keys, no "play keys"', (
    tester,
  ) async {
    await open(tester);
    expect(InputKind.instance.keys, isFalse);
    expect(k('top-shortcuts'), findsNothing);
    expect(keyNamesInTooltips(tester), isFalse);
    expect(find.byTooltip('Undo'), findsOneWidget, reason: 'the name alone');
    await drums(tester);
    expect(k('drum-keys'), findsNothing);
    for (final letter in ['D', 'J', 'K', 'L']) {
      expect(find.text(letter), findsNothing, reason: 'the key of a pad: $letter');
    }
    expect(h.overflows, isEmpty);
  });

  testWidgets('17. a hardware key, once: everything of the keyboard appears, and the shortcut works', (tester) async {
    await open(tester);
    await drums(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pumpAndSettle();
    expect(InputKind.instance.keys, isTrue);
    // (F1 opened the shortcut window: the keys were heard all along)
    if (find.byType(Dialog).evaluate().isNotEmpty || Navigator.of(tester.element(find.byType(DesktopTopBar))).canPop()) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(k('top-shortcuts'), findsOneWidget);
    expect(keyNamesInTooltips(tester), isTrue);
    expect(k('drum-keys'), findsOneWidget);
    expect(find.text('D'), findsWidgets);
    expect(h.overflows, isEmpty);
  });

  testWidgets('17. typing into a text field does not count as a keyboard', (tester) async {
    await open(tester);
    await tester.tap(k('top-title'));
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(InputKind.instance.keys, isFalse);
  });

  testWidgets('18. a PC always shows them', (tester) async {
    await open(tester, pc: true);
    expect(InputKind.instance.keys, isTrue);
    expect(k('top-shortcuts'), findsOneWidget);
    expect(keyNamesInTooltips(tester), isTrue);
    await drums(tester);
    expect(k('drum-keys'), findsOneWidget);
    expect(find.text('D'), findsWidgets);
  });
}
