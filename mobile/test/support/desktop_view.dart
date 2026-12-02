// ui-001 stage 3: the desktop editor opens in the edit view (minimap + the
// editing surface). Tests that work on the timeline (Arrangement, section
// band, ruler) switch views the way a user does: the top bar's view switch,
// and a track row's double-click callback to edit that track.
// 2026-11-10 (Windows edit restore): the edit view shows the timeline above
// the grid again, so the views are told apart by the edit view's minimap.
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';

bool _editViewShown() =>
    find.byKey(const ValueKey('timeline-minimap')).evaluate().isNotEmpty;

/// The arrange view (no-op when it is already shown).
Future<void> showArrange(WidgetTester tester) async {
  if (!_editViewShown() && find.byType(Arrangement).evaluate().isNotEmpty) {
    return;
  }
  await tester.tap(find.byKey(const ValueKey('view-arrange')));
  await tester.pump();
  await tester.pump();
}

/// The edit view (no-op when it is already shown).
Future<void> showEdit(WidgetTester tester) async {
  if (_editViewShown() || find.byType(Arrangement).evaluate().isEmpty) return;
  await tester.tap(find.byKey(const ValueKey('view-edit')));
  await tester.pump();
  await tester.pump();
}

/// ui-008 C: the section length is set on the arrange view's section tools
/// (the top bar's popover is gone). Sets the selected section to [bars] and
/// comes back to the view the test was in. Does nothing while the view is
/// locked (recording / counting in) and the tools are not on screen.
Future<void> setSectionBars(WidgetTester tester, int bars) async {
  final wasEdit = _editViewShown();
  await showArrange(tester);
  final tools = find.byType(DesktopSectionTools);
  if (tools.evaluate().isNotEmpty) {
    tester.widget<DesktopSectionTools>(tools).onBars(bars);
    await tester.pump();
  }
  if (wasEdit) await showEdit(tester);
}

/// The timeline, switching to the arrange view first.
Future<Arrangement> arrangeTimeline(WidgetTester tester) async {
  await showArrange(tester);
  return tester.widget<Arrangement>(find.byType(Arrangement));
}

/// Edit track [id]: arrange view, then the row's double-click path.
Future<void> editTrack(WidgetTester tester, String id) async {
  await showArrange(tester);
  tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!(id);
  await tester.pump();
  await tester.pump();
}

/// Edit view: the timeline at its smallest (one mouse stroke up to the
/// split's limit), the largest grid the edit view gives (2026-11-12: the
/// timeline no longer folds into the minimap).
Future<void> minimizeEditTimeline(WidgetTester tester) async {
  final g = await tester.startGesture(
    tester.getCenter(find.byType(DesktopSplitHandle)),
    kind: PointerDeviceKind.mouse,
  );
  await g.moveBy(const Offset(0, -2000));
  await g.up();
  await tester.pumpAndSettle();
}

// ── ui-020: the phone editor's two views ──

/// The phone's arrange view (no-op when it is shown).
Future<void> showPhoneArrange(WidgetTester tester) async {
  if (find.byType(Arrangement).evaluate().isNotEmpty) return;
  await tester.tap(find.byKey(const ValueKey('phone-view-arrange')));
  await tester.pump();
  await tester.pump();
}

/// The phone's edit view (no-op when it is shown).
Future<void> showPhoneEdit(WidgetTester tester) async {
  if (find.byKey(const ValueKey('phone-tool-row')).evaluate().isNotEmpty) return;
  await tester.tap(find.byKey(const ValueKey('phone-view-edit')));
  await tester.pump();
  await tester.pump();
}

/// Phone: select track [id] in the arrange view, then show its editing
/// surface.
Future<void> phoneEditTrack(WidgetTester tester, String id) async {
  await showPhoneArrange(tester);
  tester.widget<Arrangement>(find.byType(Arrangement)).onSelect(id);
  await tester.pump();
  await showPhoneEdit(tester);
  await tester.pumpAndSettle();
}
