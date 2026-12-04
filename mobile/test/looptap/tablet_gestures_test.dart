// ui-029 C (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): what only
// a mouse could do in the desktop layout, on a tablet: the section's menu
// (a right click), opening the note editor (a double click), zooming and
// moving the timeline (the wheel), and the tooltips' words.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/input_kind.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';

import '../support/phone_editor.dart';

const _tablet = Size(1180, 820);

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDeviceShortSide = 820;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewArrange;
    LoopPrefs.instance.inspectorOpen.value = true;
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Song song() {
    final s = h.song(tracks: const ['melody', 'bass', 'drums']);
    s.sections.add(Section(id: 'sec-b', name: 'B', bars: 4));
    return s;
  }

  Future<void> open(WidgetTester tester, {String locale = 'ko'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, song(), size: _tablet, locale: locale);
    expect(find.byType(DesktopTopBar), findsOneWidget);
  }

  bool editView() => k('timeline-minimap').evaluate().isNotEmpty;

  testWidgets('9. a long press on a section chip opens the section menu; on a PC it does not', (tester) async {
    await open(tester);
    final chip = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('section-chip-')).first;
    await tester.longPress(chip);
    await tester.pumpAndSettle();
    expect(k('section-menu-rename'), findsOneWidget);
    Navigator.of(tester.element(k('section-menu-rename'))).pop();
    await tester.pumpAndSettle();

    // a PC: the same long press does nothing (its menu is the right click)
    LayoutMode.debugDesktopOverride = true;
    await h.open(tester, song(), size: _tablet);
    await tester.longPress(
      find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('section-chip-')).first,
    );
    await tester.pumpAndSettle();
    expect(k('section-menu-rename'), findsNothing);
  });

  testWidgets('10. a press on the selected track opens the edit view; the dots open the track menu', (tester) async {
    await open(tester);
    expect(editView(), isFalse);
    final rows = tester.widget<Arrangement>(find.byType(Arrangement));
    // another track: selected, still the arrange view
    rows.onSelect('bass');
    await tester.pumpAndSettle();
    expect(editView(), isFalse);
    // the same track again: its editor
    tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('bass');
    await tester.pumpAndSettle();
    expect(editView(), isTrue);

    await tester.tap(k('track-menu-bass'));
    await tester.pumpAndSettle();
    expect(k('track-menu-rename-bass'), findsOneWidget);
  });

  testWidgets('10. on a PC a second press on the selected track is only a press', (tester) async {
    LayoutMode.debugDesktopOverride = true;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, song(), size: _tablet);
    tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('bass');
    await tester.pumpAndSettle();
    tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('bass');
    await tester.pumpAndSettle();
    expect(editView(), isFalse);
  });

  testWidgets('11. two fingers on the timeline: spreading zooms, moving together moves it; nothing is scrubbed', (
    tester,
  ) async {
    await open(tester);
    String zoom() => tester.widget<Text>(find.descendant(of: k('timeline-zoom-label'), matching: find.byType(Text))).data!;
    expect(zoom(), '100%');
    final lanes = tester.getRect(find.byType(DesktopTimeline));
    final at = Offset(lanes.left + 500, lanes.top + 200);
    final a = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 11);
    final b = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 12);
    await a.down(at - const Offset(40, 0));
    await b.down(at + const Offset(40, 0));
    await tester.pump();
    expect(InputKind.instance.fingers, 2);
    for (var i = 1; i <= 6; i++) {
      await a.moveTo(at - Offset(40.0 + i * 20, 0));
      await b.moveTo(at + Offset(40.0 + i * 20, 0));
      await tester.pump();
    }
    expect(zoom(), isNot('100%'));
    final zoomed = zoom();
    // both fingers to the left: the timeline moves, the zoom stays
    final scroll = tester.widget<SingleChildScrollView>(k('timeline-scroll')).controller!;
    final before = scroll.offset;
    for (var i = 1; i <= 10; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(-10, 0));
      await tester.pump();
    }
    expect(scroll.offset, greaterThan(before));
    expect(zoom(), zoomed);
    await a.up();
    await b.up();
    await tester.pump();
    expect(InputKind.instance.fingers, 0);
    expect(h.overflows, isEmpty);
  });

  testWidgets('the tooltips say what a finger does (no "click", no "double-click")', (tester) async {
    await open(tester, locale: 'en');
    expect(find.byTooltip('Double-tap to fit the whole song'), findsOneWidget);
    expect(find.byTooltip('Double-click to fit the whole song'), findsNothing);
    expect(
      find.byTooltip('Drag to set the loop range · drag its ends to adjust · tap to move the playhead'),
      findsWidgets,
    );
    // the track's chip has no tooltip: its long press moves the row
    for (final tip in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
      expect(tip.message ?? '', isNot(contains('Double-click')), reason: tip.message);
      expect(tip.message ?? '', isNot(contains('note editor')), reason: tip.message);
    }
  });
}
