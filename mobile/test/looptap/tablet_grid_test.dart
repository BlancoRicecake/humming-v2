// ui-029 D (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): the note
// grid in the desktop look, on a tablet. A finger works it by the phone's
// rules with the desktop's tools; a mouse keeps the desktop's rules. What
// is shown stays the desktop's.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';

import '../support/phone_editor.dart';

const _tablet = Size(1180, 820);

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDeviceShortSide = 820;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.inspectorOpen.value = true;
    LoopPrefs.instance.editSurface.value = 'grid';
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.editSurface.value = 'pads';
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, {bool pc = false}) async {
    if (pc) LayoutMode.debugDesktopOverride = true;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(tracks: const ['melody']), size: _tablet);
    expect(find.byType(DesktopTopBar), findsOneWidget);
    expect(k('pitch-grid-lane'), findsOneWidget, reason: 'the grid side');
    expect(k('note-draw'), findsOneWidget, reason: 'the desktop tool row');
  }

  List<PitchNote> notes(WidgetTester tester) => h.editor(tester).debugSections.first.tracks['melody']!.pitchNotes;

  /// A place on the lane: a little in from its left, in its middle row.
  Offset place(WidgetTester tester, [double dx = 120]) {
    final lane = tester.getRect(k('pitch-grid-lane'));
    return Offset(lane.left + dx, lane.top + lane.height / 2);
  }

  Future<void> tap(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset by, {PointerDeviceKind kind = PointerDeviceKind.touch}) async {
    final g = await tester.startGesture(from, kind: kind);
    for (var i = 1; i <= 6; i++) {
      await g.moveTo(from + by * (i / 6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('12. the add tool: a tap on empty space adds a note; a drag there moves the roll and adds nothing', (
    tester,
  ) async {
    await open(tester);
    expect(notes(tester), isEmpty);
    await tap(tester, place(tester));
    expect(notes(tester), hasLength(1));
    // a drag on empty space, well away from the note
    await drag(tester, place(tester, 420), const Offset(-120, 0));
    expect(notes(tester), hasLength(1), reason: 'a finger\'s drag moves the roll (a mouse\'s draws)');
    // 15. nothing of the phone's is shown
    expect(k('phone-selection-row'), findsNothing);
    expect(h.overflows, isEmpty);
  });

  testWidgets('12. a tap on a note picks it; a drag moves it; its right end changes the length', (tester) async {
    await open(tester);
    await tap(tester, place(tester));
    final note = notes(tester).single;
    final step = note.step, midi = note.midi;
    // a tap on it: still one note (nothing is added on top)
    await tap(tester, place(tester));
    expect(notes(tester), hasLength(1));
    // a wider note first: its right end, dragged, is its length
    final lane = tester.getRect(k('pitch-grid-lane'));
    final unit = lane.width / 32, y = lane.top + lane.height / 2;
    await drag(tester, Offset(lane.left + (step + 1) * unit - 3, y), Offset(unit * 3, 0));
    expect(notes(tester).single.step, step);
    expect(notes(tester).single.dur, greaterThan(1));
    // a drag from its left part: it moves, the length and the pitch stay
    final dur = notes(tester).single.dur;
    await drag(tester, Offset(lane.left + (step + .3) * unit, y), Offset(unit * 4, 0));
    expect(notes(tester), hasLength(1));
    expect(notes(tester).single.step, greaterThan(step));
    expect(notes(tester).single.dur, dur);
    expect(notes(tester).single.midi, midi);
  });

  testWidgets('12. the erase tool: a tap on a note takes it away; the select tool: a drag on empty space picks', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, place(tester));
    await tap(tester, place(tester, 300));
    expect(notes(tester), hasLength(2));
    // the select tool: an area over both
    await tester.tap(k('note-select'));
    await tester.pump();
    final lane = tester.getRect(k('pitch-grid-lane'));
    await drag(tester, Offset(lane.left + 60, lane.top + lane.height / 2 - 40), const Offset(320, 80));
    expect(notes(tester), hasLength(2), reason: 'an area, nothing added or moved');
    expect(tester.widget<Text>(k('grid-picked-count')).data, contains('2'));
    // the erase tool
    await tester.tap(k('note-erase'));
    await tester.pump();
    await tap(tester, place(tester));
    expect(notes(tester), hasLength(1));
    // a tap on empty space with the eraser: nothing
    await tap(tester, place(tester, 500));
    expect(notes(tester), hasLength(1));
  });

  testWidgets('12. two fingers zoom; nothing is added or moved under them', (tester) async {
    await open(tester);
    await tap(tester, place(tester));
    final before = notes(tester).single.step;
    final at = place(tester, 400);
    final a = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 21);
    final b = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 22);
    await a.down(at - const Offset(40, 0));
    await b.down(at + const Offset(40, 0));
    await tester.pump();
    for (var i = 1; i <= 5; i++) {
      await a.moveTo(at - Offset(40.0 + i * 16, 0));
      await b.moveTo(at + Offset(40.0 + i * 16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(notes(tester), hasLength(1));
    expect(notes(tester).single.step, before);
    // zoomed in: the "fit" side of the zoom is there to go back
    expect(k('grid-zoom-out'), findsOneWidget);
    expect(h.overflows, isEmpty);
  });

  testWidgets('13. a mouse on the tablet keeps the desktop rules: a drag on empty space draws, a right click erases', (
    tester,
  ) async {
    await open(tester);
    final from = place(tester, 200);
    // the mouse moves over the roll, then presses and drags
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: from - const Offset(30, 0));
    await mouse.moveTo(from);
    await tester.pump();
    await mouse.down(from);
    for (var i = 1; i <= 5; i++) {
      await mouse.moveTo(from + Offset(i * 16.0, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await mouse.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(notes(tester), hasLength(1), reason: 'drawn by the drag');
    expect(notes(tester).single.dur, greaterThan(1));
    // a right click on it
    await mouse.removePointer();
    final right = await tester.createGesture(kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    await right.addPointer(location: from + const Offset(8, 0));
    await right.down(from + const Offset(8, 0));
    await right.up();
    await tester.pump();
    expect(notes(tester), isEmpty);
    await right.removePointer();
    // a finger again: the first press only changes the rules; the next adds
    await tap(tester, from);
    await tap(tester, from);
    expect(notes(tester), hasLength(1));
    expect(notes(tester).single.dur, 1);
  });

  testWidgets('14. the drum grid takes a finger as it is: a press lights a cell, a drag paints, a press on a lit cell puts it out', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(tracks: const ['drums']), size: _tablet);
    expect(find.byType(DesktopTopBar), findsOneWidget);
    List<DrumNote> hits() => h.editor(tester).debugSections.first.tracks['drums']!.drumNotes;
    final lanes = tester.getRect(k('drum-grid-lanes'));
    final at = Offset(lanes.left + lanes.width * .1, lanes.top + lanes.height * .2);
    expect(hits(), isEmpty);
    await tap(tester, at);
    expect(hits(), hasLength(1));
    await tap(tester, at);
    expect(hits(), isEmpty, reason: 'a press on a lit cell');
    // a drag along a row lights the cells it passes
    await drag(tester, at, Offset(lanes.width * .2, 0));
    expect(hits().length, greaterThan(1));
    expect(h.overflows, isEmpty);
  });

  testWidgets('a PC is as it was: a mouse drag on empty space draws', (tester) async {
    await open(tester, pc: true);
    await drag(tester, place(tester, 200), const Offset(80, 0), kind: PointerDeviceKind.mouse);
    expect(notes(tester), hasLength(1));
    expect(notes(tester).single.dur, greaterThan(1));
    // and a touch on a PC's screen is what it was too: the same drag draws
    await drag(tester, place(tester, 500), const Offset(80, 0));
    expect(notes(tester), hasLength(2));
  });
}
