// ui-001 stage 3 (docs/specs/ui/ui-001-desktop-b2-layout.md "3단계 — 편곡 보기
// ↔ 편집 보기"): the desktop arrange / edit views.
//
// - LoopPrefs.desktopView: default, persistence across a restart, the one-time
//   migration (old timelineCollapsed users) and invalid-value recovery.
// - Switching: the top-bar segment, Tab, Enter and a real double-click in the
//   arrange view, the minimap's track button; all locked while recording.
// - Keyboard focus: Tab from a focused piano roll, never while typing or with
//   a dialog open; Enter only when nothing more specific holds the focus.
// - The arrange view (64 px rows, add track, 40 px hint, kept zoom / scroll)
//   and the edit view (44 px minimap and an optional resizable timeline).
// - The minimap: song (global) steps vs the active section's local roll view,
//   seek into other sections and repeats, rectangle drag = roll pan (clamped
//   to the section), thin rows for many tracks.
// - PitchGridViewLink: the StepGrid owns the view; track / section / view
//   switches never leave a stale (disposed) view behind.
// - Acceptance heights, measured like grid_usability_test (real window size,
//   pitch-grid-viewport, edit timeline at its 120 px smallest): 1280x720 >= 346,
//   960x600 >= 196, 1920x1080 >= 706, and the phone layout unchanged.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/looptap/widgets/timeline_minimap.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

PitchNote _n(int midi, int step, {int dur = 2}) =>
    PitchNote(midi: midi, freq: 440, step: step, dur: dur);

/// A (2 bars x2) = 64, B (4 bars) = 64, C (1 bar x3) = 48: 176 song steps.
List<Section> _abc() => [
  Section(id: 'A', name: 'Verse', bars: 2, repeats: 2)
    ..tracks['melody'] = TrackData(notes: [_n(60, 0), _n(62, 16)]),
  Section(id: 'B', name: 'Chorus', bars: 4)
    ..tracks['melody'] = TrackData(notes: [_n(64, 0), _n(65, 32, dur: 8)]),
  Section(id: 'C', name: 'Bridge', bars: 1, repeats: 3)
    ..tracks['melody'] = TrackData(notes: [_n(67, 4)]),
];

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_view_modes_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(1280, 720),
    String locale = 'en',
    List<Section>? sections,
    bool desktop = true,
  }) async {
    useOfflineTestFonts();
    EditScreen.debugDesktopOverride = desktop;
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      // Ahem glyphs overflow unrelated fixed-width labels
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final secs = sections ?? [Section(id: 'A', name: 'A', bars: 2)..tracks['melody'] = TrackData(notes: [_n(60, 0)])];
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'views', title: 'Views', bpm: 120, bars: secs.first.bars, sections: secs)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> toGrid(WidgetTester tester) async {
    if (find.byType(StepGrid).evaluate().isNotEmpty) return;
    final label = find.text('Grid').evaluate().isNotEmpty ? 'Grid' : '그리드';
    tester.widget<GestureDetector>(find.ancestor(of: find.text(label), matching: find.byType(GestureDetector)).first).onTap!();
    await tester.pumpAndSettle();
  }

  /// A mouse click with real event times (tester.tap sends time 0, which
  /// every double-click check would see as instant).
  var pointerId = 100;
  Future<void> click(WidgetTester tester, Offset at, int ms) async {
    final p = TestPointer(pointerId++, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(p.down(at, timeStamp: Duration(milliseconds: ms)));
    await tester.sendEventToBinding(p.up(timeStamp: Duration(milliseconds: ms + 40)));
  }

  // the arrange view: the timeline without the edit view's minimap (the edit
  // view shows the timeline above the grid again, 2026-11-10)
  bool arrangeShown() =>
      find.byType(Arrangement).evaluate().isNotEmpty &&
      find.byKey(const ValueKey('timeline-minimap')).evaluate().isEmpty;
  String view() => LoopPrefs.instance.desktopView.value;
  TimelineMinimap minimap(WidgetTester tester) => tester.widget<TimelineMinimap>(find.byType(TimelineMinimap));
  PitchGridViewLink link(WidgetTester tester) => tester.widget<StepGrid>(find.byType(StepGrid)).viewLink!;
  String? focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

  group('desktopView preference', () {
    late Directory prefsRoot;
    setUp(() async {
      prefsRoot = await Directory.systemTemp.createTemp('humtrack_view_prefs_');
      LoopPrefs.rootOverride = prefsRoot;
    });
    tearDown(() async {
      LoopPrefs.rootOverride = null;
      LoopPrefs.instance.debugAllowReload();
      LoopPrefs.instance.resetGridLayout();
      await prefsRoot.delete(recursive: true);
    });

    File file() => File('${prefsRoot.path}/looptap/prefs.json');
    Future<Map> saved() async => jsonDecode(await file().readAsString()) as Map;
    Future<void> restart(Map<String, Object?>? json) async {
      if (json != null) {
        await file().parent.create(recursive: true);
        await file().writeAsString(jsonEncode(json));
      }
      LoopPrefs.instance.resetGridLayout();
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
    }

    test('default edit; a switch is saved and comes back after a restart', () async {
      expect(view(), LoopPrefs.kDesktopViewEdit);
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      expect((await saved())['desktopView'], 'arrange');
      await restart(null);
      expect(view(), 'arrange');
      await LoopPrefs.instance.setDesktopView('bogus'); // ignored
      expect(view(), 'arrange');
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
      await restart(null);
      expect(view(), 'edit');
    });

    test('older prefs without desktopView: once to edit (also a collapsed timeline), saved', () async {
      await restart({'timelineCollapsed': true, 'haptics': false});
      expect(view(), 'edit');
      final m = await saved();
      expect(m['desktopView'], 'edit', reason: 'migration written once');
      expect(m['timelineCollapsed'], isTrue, reason: 'the old value is left alone');
      expect(m['haptics'], isFalse, reason: 'other settings kept');
      // the user's next choice wins over the old collapsed flag afterwards
      await LoopPrefs.instance.setDesktopView('arrange');
      await restart(null);
      expect(view(), 'arrange');
    });

    test('a saved desktopView wins over timelineCollapsed; an invalid one is repaired', () async {
      await restart({'timelineCollapsed': true, 'desktopView': 'arrange'});
      expect(view(), 'arrange');
      await restart({'desktopView': 'sideways'});
      expect(view(), 'edit');
      expect((await saved())['desktopView'], 'edit');
      await restart({'desktopView': 7});
      expect(view(), 'edit');
      expect((await saved())['desktopView'], 'edit');
    });
  });

  group('switching views', () {
    testWidgets('segment, Tab, minimap button, Enter and a real double-click', (tester) async {
      await open(tester);
      expect(arrangeShown(), isFalse);
      expect(find.byKey(const ValueKey('timeline-minimap')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('view-arrange')));
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue);
      expect(view(), 'arrange');
      await tester.tap(find.byKey(const ValueKey('view-edit')));
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      // Tab and Shift+Tab traverse controls without changing views.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      // the minimap's track button opens the arrange view
      await tester.tap(find.byKey(const ValueKey('minimap-arrange')));
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue);
      // a click selects a row (still arrange); Enter edits it
      await tester.tap(find.byKey(const ValueKey('track-row-bass')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(arrangeShown(), isTrue);
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).activeId, 'bass');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      expect(tester.widget<Text>(find.byKey(const ValueKey('minimap-label'))).data, contains('Bass'));
      // a real double-click on another row = that track in the edit view
      await showArrange(tester);
      await tester.pumpAndSettle();
      final row = tester.getRect(find.byKey(const ValueKey('track-row-melody')));
      final spot = Offset(row.right - 40, row.center.dy);
      await click(tester, spot, 1000);
      await tester.pump(const Duration(milliseconds: 80));
      await click(tester, spot, 1080);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      expect(tester.widget<Text>(find.byKey(const ValueKey('minimap-label'))).data, contains('Melody'));
      // slow clicks are two selections, not a double-click
      await showArrange(tester);
      await tester.pumpAndSettle();
      await click(tester, spot, 5000);
      await tester.pump(const Duration(milliseconds: 600));
      await click(tester, spot, 5600);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue);
    });

    testWidgets('recording / count-in lock every switch (segment, Tab, Enter, double-click, minimap)', (tester) async {
      await open(tester);
      if (tester.widget<DesktopTopBar>(find.byType(DesktopTopBar)).countIn) {
        await tester.tap(find.byKey(const ValueKey('top-count-in')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('top-record')));
      await tester.pump();
      expect(tester.widget<DesktopTopBar>(find.byType(DesktopTopBar)).onView, isNull);
      expect(minimap(tester).onArrange, isNull);
      await tester.tap(find.byKey(const ValueKey('view-arrange')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('minimap-arrange')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(arrangeShown(), isFalse);
      expect(view(), 'edit');
      await tester.tap(find.byKey(const ValueKey('top-stop')));
      await tester.pump(const Duration(milliseconds: 300));
      // arrange view: Enter / double-click while recording stay put
      await showArrange(tester);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('top-record')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!('melody');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(arrangeShown(), isTrue);
      expect(view(), 'arrange');
      await tester.tap(find.byKey(const ValueKey('top-stop')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('view-edit')));
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse, reason: 'unlocked after stop');
    });
  });

  group('keyboard focus', () {
    testWidgets('Tab from a focused piano roll moves focus and Shift+Tab returns without switching views', (tester) async {
      await open(tester);
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      await toGrid(tester);
      tester
          .widget<Focus>(find.byWidgetPredicate((w) => w is Focus && w.focusNode?.debugLabel == 'MIDI note editor'))
          .focusNode!
          .requestFocus();
      await tester.pump();
      expect(focusLabel(), 'MIDI note editor');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      expect(focusLabel(), isNot('MIDI note editor'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      expect(focusLabel(), 'MIDI note editor');
    });

    testWidgets('typing in the title or a dialog: Tab / Enter do not switch', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('top-title')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
      FocusManager.instance.primaryFocus?.unfocus();
      await showArrange(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('top-title')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue, reason: 'Enter in the title field');
      // the shortcut help dialog over the editor
      tester.widget<DesktopCommands>(find.byType(DesktopCommands)).help!();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(const ValueKey('shortcut-help-help')))).pop();
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue, reason: 'Tab with a dialog open');
    });

    testWidgets('Enter on a focused button activates the button, not the editor', (tester) async {
      await open(tester);
      await showArrange(tester);
      await tester.pumpAndSettle();
      final zoomIn = find.byKey(const ValueKey('timeline-zoom-in'));
      Focus.of(tester.element(find.descendant(of: zoomIn, matching: find.byType(Icon)))).requestFocus();
      await tester.pump();
      expect(focusLabel(), isNot('editor commands'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue);
      expect(find.text('150%'), findsOneWidget, reason: 'the button ran');
      // a track click hands the keyboard back: Enter edits it
      await tester.tap(find.byKey(const ValueKey('track-row-melody')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(focusLabel(), 'editor commands');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(arrangeShown(), isFalse);
    });
  });

  group('layouts', () {
    // Windows edit restore (2026-11-10): the edit view shows the timeline
    // above the grid like the 10/23 Windows build (0.4 of the room below the
    // minimap by default, double-click = 0.4, kept while the editor is open).
    // 2026-11-12 QA: the timeline and the grid share one boundary that moves
    // 1:1 with the pointer, in px, between the window's limits (timeline
    // >= one 28 px track row = 131 px, tools + grid >= 200 px and, since
    // 2026-11-13, >= a quarter of the window's height); at a limit the first
    // move the other way moves it again; no fold and no jump.
    // one mouse stroke of exactly [dy] (tester.drag spends its first 20 px
    // on the touch slop)
    Future<void> dragHandle(WidgetTester tester, double dy) async {
      final g = await tester.startGesture(tester.getCenter(find.byType(DesktopSplitHandle)), kind: PointerDeviceKind.mouse);
      await g.moveBy(Offset(0, dy));
      await g.up();
      await tester.pumpAndSettle();
    }

    // the real panels on both sides of the boundary
    ({double timeline, double arrangement, double grid, double gridTop, double topBar}) panes(WidgetTester tester) => (
      timeline: tester.getSize(find.byKey(const ValueKey('edit-timeline'))).height,
      arrangement: tester.getSize(find.byType(Arrangement)).height,
      grid: tester.getSize(find.byKey(const ValueKey('pitch-grid-viewport'))).height,
      gridTop: tester.getTopLeft(find.byKey(const ValueKey('pitch-grid-viewport'))).dy,
      topBar: tester.getTopLeft(find.byType(DesktopTopBar)).dy,
    );

    testWidgets('edit view split: timeline and grid move 1:1 and opposite, limits, double-click', (tester) async {
      await open(tester, size: const Size(960, 600));
      await editTrack(tester, 'melody');
      await toGrid(tester);
      final handle = find.byType(DesktopSplitHandle);
      // shown together by default
      expect(find.byType(Arrangement), findsOneWidget);
      expect(find.byType(StepGrid), findsOneWidget);
      expect(find.byKey(const ValueKey('timeline-minimap')), findsOneWidget);
      final p0 = panes(tester);
      final base = p0.timeline / .4;
      final hi = base - 200;
      debugPrint('[split-1to1] 960x600 base=${base.toStringAsFixed(1)} timeline=${p0.timeline.toStringAsFixed(1)} '
          'arrangement=${p0.arrangement.toStringAsFixed(1)} grid=${p0.grid.toStringAsFixed(1)} hi=${hi.toStringAsFixed(1)}');
      final originalGrid = tester.state(find.byType(StepGrid));
      void expectAt(double dTimeline, String why) {
        final p = panes(tester);
        expect(p.timeline - p0.timeline, closeTo(dTimeline, .01), reason: '$why: timeline');
        expect(p.arrangement - p0.arrangement, closeTo(dTimeline, .01), reason: '$why: the track timeline itself');
        expect(p.grid - p0.grid, closeTo(-dTimeline, .01), reason: '$why: the grid viewport, opposite');
        expect(p.gridTop - p0.gridTop, closeTo(dTimeline, .01), reason: '$why: the boundary moves, not the tools');
        expect(p.topBar, p0.topBar, reason: '$why: the top bar stays');
      }

      // small steps, one stroke, both directions: every move shows at once
      final g = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
      for (var i = 1; i <= 10; i++) {
        await g.moveBy(const Offset(0, 3));
        await tester.pump();
        expectAt(3.0 * i, 'down step $i');
      }
      for (var i = 1; i <= 20; i++) {
        await g.moveBy(const Offset(0, -3));
        await tester.pump();
        expectAt(30 - 3.0 * i, 'up step $i');
      }
      await g.up();
      await tester.pumpAndSettle();
      expectAt(-30, 'released');
      expect(tester.state(find.byType(StepGrid)), same(originalGrid));

      // the top limit (timeline 120 px), then straight back in the same stroke
      final up = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
      await up.moveBy(const Offset(0, -2000));
      await tester.pump();
      expect(panes(tester).timeline, closeTo(131, .01), reason: 'one short track row');
      expect(find.byType(Arrangement), findsOneWidget, reason: 'never folds');
      await up.moveBy(const Offset(0, 4));
      await tester.pump();
      expect(panes(tester).timeline, closeTo(135, .01), reason: 'turns back with the first move');
      expect(panes(tester).grid, closeTo(p0.grid + p0.timeline - 135, .01));
      await up.up();
      await tester.pumpAndSettle();

      // the bottom limit (tools + grid 200 px), then straight back
      final down = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
      await down.moveBy(const Offset(0, 2000));
      await tester.pump();
      expect(panes(tester).timeline, closeTo(hi, .01));
      expectAt(hi - p0.timeline, 'bottom limit');
      await down.moveBy(const Offset(0, -4));
      await tester.pump();
      expectAt(hi - 4 - p0.timeline, 'back from the bottom limit');
      await down.up();
      await tester.pumpAndSettle();

      // double-click: back to 0.4
      await tester.tap(handle, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(handle, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expectAt(0, 'double-click');

      // keyboard: arrows move it 24 px, Home resets
      Focus.of(tester.element(find.descendant(of: handle, matching: find.byType(Divider)))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expectAt(24, 'arrow down');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expectAt(-24, 'arrow up twice');
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expectAt(0, 'Home');
    });

    // several pointer moves inside one frame still all count; on a short
    // window the two panes still trade exactly what the boundary moves
    testWidgets('edit view split: moves within one frame all count; short window limits', (tester) async {
      await open(tester, size: const Size(960, 480));
      await editTrack(tester, 'melody');
      await toGrid(tester);
      final handle = find.byType(DesktopSplitHandle);
      final p0 = panes(tester);
      final sum = p0.timeline + p0.grid;
      void shared(String why) =>
          expect(panes(tester).timeline + panes(tester).grid, closeTo(sum, .01), reason: '$why: one shared boundary');
      final g = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 5; i++) {
        await g.moveBy(const Offset(0, -2)); // no frame between them
      }
      await tester.pump();
      expect(panes(tester).timeline, closeTo(p0.timeline - 10, .01));
      shared('five moves, one frame');
      // up past the limit and back by 1 px
      await g.moveBy(const Offset(0, -1000));
      await tester.pump();
      final lo = panes(tester).timeline;
      shared('top limit');
      await g.moveBy(const Offset(0, 1));
      await tester.pump();
      expect(panes(tester).timeline, closeTo(lo + 1, .01), reason: 'back from the top at once');
      shared('back from the top');
      // down past the limit and back by 1 px
      await g.moveBy(const Offset(0, 1000));
      await tester.pump();
      final hi = panes(tester).timeline;
      shared('bottom limit');
      await g.moveBy(const Offset(0, -1));
      await tester.pump();
      expect(panes(tester).timeline, closeTo(hi - 1, .01), reason: 'back from the bottom at once');
      shared('back from the bottom');
      await g.up();
      await tester.pumpAndSettle();
      debugPrint('[split-1to1] 960x480 timeline=${p0.timeline.toStringAsFixed(1)} grid=${p0.grid.toStringAsFixed(1)} '
          'range=${lo.toStringAsFixed(1)}..${hi.toStringAsFixed(1)}');
      expect(lo, closeTo(131, .01));
      expect(tester.takeException(), isNull);
    });

    // 2026-11-12: the track rows share the timeline's height, so the split
    // trades row height against the editor: 64 px rows at most, short
    // name-only rows at least.
    // 2026-11-13: the boundary goes down until the editor keeps a quarter of
    // the window's height (room for many tracks), wherever the tracks end.
    testWidgets('edit view timeline: track rows share its height (28..64); down to 1/4 of the window', (tester) async {
      await open(tester, size: const Size(1280, 1400));
      await editTrack(tester, 'melody');
      final timeline = find.byKey(const ValueKey('edit-timeline'));
      final label = find.byKey(const ValueKey('track-label-melody'));
      final n = tester.widget<Arrangement>(find.byType(Arrangement)).tracks.length;
      double row() => tester.getSize(label).height;
      int texts() => find.descendant(of: label, matching: find.byType(Text)).evaluate().length;
      final all = 100.0 + n * 67 + 33; // every track at 64 px and the add-track row
      // far down: the editor keeps the bottom quarter of the window
      await dragHandle(tester, 3000);
      expect(row(), 64);
      expect(tester.getRect(find.byType(DesktopSplitHandle)).bottom, closeTo(1400 * .75, .01));
      expect(tester.getSize(timeline).height, greaterThan(all), reason: 'past the last track');
      // back up to where the tracks end
      await dragHandle(tester, all - tester.getSize(timeline).height);
      expect(tester.getSize(timeline).height, closeTo(all, .01));
      expect(row(), 64);
      final panel = tester.getRect(timeline);
      for (final t in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) {
        final r = tester.getRect(find.byKey(ValueKey('track-label-${t.id}')));
        expect(r.top >= panel.top && r.bottom <= panel.bottom, isTrue, reason: '${t.id} in view');
      }
      final twoLines = texts();
      // up by 10 px per track: each row 10 px shorter, all still in view
      await dragHandle(tester, -n * 10.0);
      expect(tester.getSize(timeline).height, closeTo(all - n * 10, .01));
      expect(row(), 54);
      // 1 px steps never move a row by more than 1 px
      final g = await tester.startGesture(tester.getCenter(find.byType(DesktopSplitHandle)), kind: PointerDeviceKind.mouse);
      var last = row();
      for (var i = 0; i < 2 * n; i++) {
        await g.moveBy(const Offset(0, -1));
        await tester.pump();
        expect(last - row(), inInclusiveRange(0, 1));
        last = row();
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(row(), 52);
      // far up: one short row's worth of timeline, name-only rows
      await dragHandle(tester, -3000);
      expect(row(), 28);
      expect(tester.getSize(timeline).height, closeTo(131, .01));
      expect(texts(), twoLines - 1, reason: 'the short row drops its second line');
      expect(tester.takeException(), isNull);
    });

    // before the first drag (and after a double-click): 0.4 of the room, but
    // no empty space under the last track
    testWidgets('edit view timeline: opens no taller than every track; a drag can still pass it', (tester) async {
      await open(tester, size: const Size(1280, 2400));
      await editTrack(tester, 'melody');
      final timeline = find.byKey(const ValueKey('edit-timeline'));
      final n = tester.widget<Arrangement>(find.byType(Arrangement)).tracks.length;
      final all = 100.0 + n * 67 + 33;
      expect(tester.getSize(timeline).height, closeTo(all, .01));
      await dragHandle(tester, 50);
      expect(tester.getSize(timeline).height, closeTo(all + 50, .01));
      await tester.tap(find.byType(DesktopSplitHandle), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byType(DesktopSplitHandle), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(tester.getSize(timeline).height, closeTo(all, .01));
      expect(tester.takeException(), isNull);
    });

    // Windows edit restore (2026-11-10): the phone's 14 px scroll rail column
    // narrowed the desktop roll; the desktop keeps the 11/01 overlay
    // scrollbar and the full lane width (velocity bars on the same x axis).
    testWidgets('desktop roll: overlay scrollbar, no rail column', (tester) async {
      await open(tester);
      await editTrack(tester, 'melody');
      await toGrid(tester);
      expect(find.byKey(const ValueKey('pitch-grid-scroll-rail')), findsNothing);
      final viewport = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
      expect(find.ancestor(of: find.byKey(const ValueKey('pitch-grid-viewport')), matching: find.byType(Scrollbar)), findsOneWidget);
      final ruler = tester.getRect(find.byKey(const ValueKey('pitch-grid-ruler')));
      expect(ruler.right, closeTo(viewport.right, .01));
      await tester.tap(find.byKey(const ValueKey('velocity-lane-fold')));
      await tester.pumpAndSettle();
      final lane = tester.getRect(find.byKey(const ValueKey('velocity-lane')));
      expect(lane.right, closeTo(viewport.right, .01));
    });


    testWidgets('edit view timeline height: kept across sections and views, reset on reopen', (tester) async {
      await open(tester, sections: _abc());
      await editTrack(tester, 'melody');
      final timeline = find.byKey(const ValueKey('edit-timeline'));
      final h0 = tester.getSize(timeline).height;
      await dragHandle(tester, 80);
      final grown = tester.getSize(timeline).height;
      expect(grown, closeTo(h0 + 80, 1));
      // another section: its block in the timeline's section band
      await tester.tap(find.byKey(const ValueKey('B')));
      await tester.pump(const Duration(milliseconds: 400)); // past the double-tap window
      await tester.pumpAndSettle();
      expect(minimap(tester).activeIdx, 1);
      expect(tester.getSize(timeline).height, closeTo(grown, .5));
      // the arrange view and back
      await showArrange(tester);
      await tester.pumpAndSettle();
      expect(timeline, findsNothing);
      await showEdit(tester);
      await tester.pumpAndSettle();
      expect(tester.getSize(timeline).height, closeTo(grown, .5));
      // a reopened editor starts at 0.4 again (the 10/23 build did the same)
      await tester.pumpWidget(const SizedBox());
      await open(tester, sections: _abc());
      await tester.pumpAndSettle();
      expect(tester.getSize(timeline).height, closeTo(h0, .5));
    });

    testWidgets('arrange view: 64 px rows, add track, 40 px hint, no surface; edit view: 44 px minimap', (tester) async {
      await open(tester);
      expect(tester.getSize(find.byKey(const ValueKey('timeline-minimap'))).height, 44);
      for (final key in const ['grid-focus', 'timeline-expand', 'timeline-collapse']) {
        expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
      }
      expect(find.byType(DesktopSplitHandle), findsOneWidget);
      await showArrange(tester);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('track-label-melody'))).height, 64);
      final hint = tester.getRect(find.byKey(const ValueKey('arrange-hint')));
      expect(hint.height, 40);
      expect(hint.bottom, closeTo(720, .01));
      expect(find.text('Double-click a track or press Enter to edit it'), findsOneWidget);
      final arr = tester.widget<Arrangement>(find.byType(Arrangement));
      expect(arr.onAddTrack, isNotNull);
      // kept: reorder, Solo / mute, vocal clip moves, MIDI drop, seek
      expect(arr.onReorder, isNotNull);
      expect(arr.onToggleSolo, isNotNull);
      expect(arr.onMoveClip, isNotNull);
      expect(arr.onConvertClip, isNotNull);
      expect(arr.onSeek, isNotNull);
      expect(find.byType(StepGrid), findsNothing);
      expect(find.byKey(const ValueKey('timeline-minimap')), findsNothing);
      // Solo / mute buttons in a row work and never open the editor
      await tester.tap(find.byKey(const ValueKey('solo-melody')));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byKey(const ValueKey('solo-melody')));
      await tester.pumpAndSettle();
      expect(arrangeShown(), isTrue);
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).solos, isEmpty);
    });

    testWidgets('timeline zoom / scroll come back after the edit view', (tester) async {
      await open(tester, sections: [Section(id: 'A', name: 'A', bars: 8)]);
      await showArrange(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('timeline-zoom-in')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('timeline-zoom-in')));
      await tester.pumpAndSettle();
      final scroll = tester.widget<SingleChildScrollView>(find.byKey(const ValueKey('timeline-scroll'))).controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent / 2);
      await tester.pumpAndSettle();
      final before = tester.widget<Arrangement>(find.byType(Arrangement)).visible;
      expect(find.text('200%'), findsOneWidget);
      await showEdit(tester);
      await tester.pumpAndSettle();
      await showArrange(tester);
      await tester.pumpAndSettle();
      expect(find.text('200%'), findsOneWidget);
      final after = tester.widget<Arrangement>(find.byType(Arrangement)).visible;
      expect(after.start, closeTo(before.start, .01));
      expect(after.end, closeTo(before.end, .01));
    });
  });

  group('minimap', () {
    test('song steps of every section instance (A 2x2, B 4, C 1x3 = 176)', () {
      final map = SongMap([(steps: 32, repeats: 2), (steps: 64, repeats: 1), (steps: 16, repeats: 3)]);
      expect(map.total, 176);
      expect([map.instanceStart(0, 1), map.instanceStart(1, 0), map.instanceStart(2, 2)], [32, 64, 160]);
      // B's local 16..48 is song 80..112
      expect(map.instanceStart(1, 0) + 16, 80);
      expect(map.instanceStart(1, 0) + 48, 112);
      final hit = map.locate(150);
      expect((hit.section, hit.repeat, hit.local), (2, 1, 6.0));
      expect(map.locate(-5).section, 0);
      expect(map.locate(999).section, 2);
      expect(map.locate(999).repeat, 2);
    });

    test('rows: every track gets a row inside the overview, 3 px when there is room', () {
      expect(TimelineMinimap.rowLayout(4, 20), (pitch: 4.0, rowH: 3.0));
      for (var n = 1; n <= 24; n++) {
        final g = TimelineMinimap.rowLayout(n, 20);
        expect(n * g.pitch, lessThanOrEqualTo(20 + 1e-9), reason: '$n rows');
        expect(g.rowH, greaterThan(0));
        expect(g.rowH, lessThanOrEqualTo(g.pitch));
      }
    });

    testWidgets('clicks seek into other sections and repeats; the roll rect drags the roll, clamped to the section', (tester) async {
      await open(tester, sections: _abc());
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      await toGrid(tester);
      final overview = tester.getRect(find.byKey(const ValueKey('minimap-overview')));
      double x(double global) => overview.left + overview.width * global / 176;
      // B, step 16 inside it
      await tester.tapAt(Offset(x(80) + .5, overview.center.dy));
      await tester.pumpAndSettle();
      expect(minimap(tester).activeIdx, 1);
      expect(minimap(tester).offset, 64);
      expect(minimap(tester).playStep.value, closeTo(16, .3));
      // the roll at 2x zoom showing B's local 16..48 = song 80..112
      final v = link(tester).view!;
      expect(v.steps, 64);
      v.setZoom(2);
      v.panTo(16);
      await tester.pump();
      expect(minimap(tester).offset + v.view.start, 80);
      expect(minimap(tester).offset + v.view.end, 112);
      // drag the rectangle 8 song steps right = the roll pans 8 steps
      final g = await tester.startGesture(Offset(x(96), overview.center.dy));
      await g.moveBy(Offset(x(100) - x(96), 0));
      await tester.pump();
      await g.moveBy(Offset(x(104) - x(100), 0));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(link(tester).view!.view.start, closeTo(24, .3));
      expect(tester.widget<StepGrid>(find.byType(StepGrid)).viewLink!.view, same(v), reason: 'the roll moved, same view');
      // far right: stops at B's end (never spills into C)
      final g2 = await tester.startGesture(Offset(x(104), overview.center.dy));
      await g2.moveBy(Offset(x(170) - x(104), 0));
      await tester.pump();
      await g2.up();
      await tester.pumpAndSettle();
      expect(v.view.start, closeTo(32, .01));
      expect(minimap(tester).offset + v.view.end, closeTo(128, .01));
      // C's second instance, step 6: section switch + that repeat; a new roll
      await tester.tapAt(Offset(x(150) + .5, overview.center.dy));
      await tester.pumpAndSettle();
      expect(minimap(tester).activeIdx, 2);
      expect(minimap(tester).activeRepeat, 1);
      expect(minimap(tester).offset, 144);
      expect(minimap(tester).playStep.value, closeTo(6, .3));
      final c = link(tester).view!;
      expect(c, isNot(same(v)));
      expect(c.steps, 16);
      expect(c.view.start, 0, reason: 'a new section starts from its whole length');
      // A's second instance via a click, back to the active A section
      await tester.tapAt(Offset(x(40) + .5, overview.center.dy));
      await tester.pumpAndSettle();
      expect((minimap(tester).activeIdx, minimap(tester).activeRepeat), (0, 1));
      expect(minimap(tester).offset, 32);
      // the band switch starts at the first instance
      await showArrange(tester);
      await tester.pumpAndSettle();
      tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('melody');
      await showEdit(tester);
      await tester.pumpAndSettle();
      expect(minimap(tester).activeRepeat, 1, reason: 'same section kept its instance');
    });

    testWidgets('notes of every track and section reach the overview with their real timing', (tester) async {
      await open(tester, sections: [
        Section(id: 'A', name: 'A', bars: 1)
          ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 2, dur: 1, offsetSteps: .25)])
          ..tracks['drums'] = TrackData(drums: [DrumNote(step: 4, kind: 'kick', offsetSteps: .5)]),
      ]);
      final m = minimap(tester);
      final rows = {for (var i = 0; i < m.rowColors.length; i++) i: m.sections.single.rows[i]};
      expect(rows.values.where((r) => r.isNotEmpty), hasLength(2));
      final spans = rows.values.expand((r) => r).toList();
      expect(spans.first.$1 == 2.25 || spans.last.$1 == 2.25, isTrue, reason: 'pitch offset');
      expect(spans.any((s) => s.$1 == 4.5), isTrue, reason: 'drum offset');
    });
  });

  group('PitchGridViewLink', () {
    test('only the attached view detaches; notifications outside frames are immediate', () {
      final link = PitchGridViewLink();
      final a = PitchGridView(64), b = PitchGridView(64);
      var calls = 0;
      link.addListener(() => calls++);
      link.attach(a);
      link.attach(b);
      link.detach(a);
      expect(link.view, same(b));
      b.setZoom(2);
      expect(calls, 3, reason: 'attach a, attach b, b zoomed');
      a.setZoom(2);
      expect(calls, 3, reason: 'a is no longer followed');
      link.detach(b);
      expect(link.view, isNull);
      link.dispose();
      a.dispose();
      b.dispose();
    });

    testWidgets('track / section / view switches and a length change never leave a stale view', (tester) async {
      await open(tester, sections: _abc());
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      await toGrid(tester);
      final l = link(tester);
      final melody = l.view!;
      // another track's roll replaces it
      await editTrack(tester, 'bass');
      await tester.pumpAndSettle();
      await toGrid(tester);
      expect(link(tester), same(l));
      final bass = l.view!;
      expect(bass, isNot(same(melody)));
      // the arrange view has no roll
      await showArrange(tester);
      await tester.pumpAndSettle();
      expect(l.view, isNull);
      await showEdit(tester);
      await tester.pumpAndSettle();
      final again = l.view!;
      expect(again, isNot(same(bass)));
      again.setZoom(4);
      // a section-length change: same view, whole new length, zoom reset
      tester.widget<DesktopTopBar>(find.byType(DesktopTopBar)).onBars(4);
      await tester.pumpAndSettle();
      expect(l.view, same(again));
      expect(again.steps, 64);
      expect(again.zoom, 1);
      // closing the editor: nothing left attached, no error
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(l.view, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('acceptance heights (pitch-grid-viewport, grid_usability_test method)', () {
    Future<Rect> measure(WidgetTester tester, Size size, {required bool desktop}) async {
      // the same editor and track as the pre-stage-3 probe (ko, 2 bars, melody)
      await open(tester, size: size, locale: 'ko', desktop: desktop);
      if (desktop) {
        await editTrack(tester, 'melody');
      } else {
        tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('melody');
      }
      await tester.pumpAndSettle();
      await toGrid(tester);
      return tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
    }

    // stage 3: 480 / 330 / 840, less the smallest timeline + handle (measured 349 / 229 / 709)
    for (final (size, min) in const [(Size(1280, 720), 346.0), (Size(960, 600), 196.0), (Size(1920, 1080), 706.0)]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} edit view >= $min', (tester) async {
        await measure(tester, size, desktop: true);
        // 2026-11-10: the edit view opens with the timeline above the grid
        // (10/23 Windows). Stage 3's numbers were with no timeline; since
        // 2026-11-12 it stays (no fold), so they are less its smallest
        // height (131 px: one 28 px track row) and the 14 px split handle.
        await minimizeEditTimeline(tester);
        expect(tester.getSize(find.byKey(const ValueKey('edit-timeline'))).height, closeTo(131, .01));
        // ui-001 stage 5: the desktop lane starts folded; stage 3's numbers
        // are with the lane open (its 24 px row unfolds it)
        await tester.tap(find.byKey(const ValueKey('velocity-lane-fold')));
        await tester.pumpAndSettle();
        final vp = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
        debugPrint('[stage3-measure] ${size.width.toInt()}x${size.height.toInt()} pitch-grid-viewport '
            'height=${vp.height.toStringAsFixed(1)} top=${vp.top.toStringAsFixed(1)}');
        expect(vp.height, greaterThanOrEqualTo(min));
        expect(LoopPrefs.instance.gridVelocityLane.value, isTrue, reason: 'the velocity lane is still on');
        expect(find.byKey(const ValueKey('velocity-lane')), findsOneWidget);
      });
    }

    // measured before stage 3 at the same setup (artifacts/ui-003-view-modes/probe-baseline.log):
    // 844x390 top 287.4 / height 0.0, 390x844 top 469.0 / height 246.0.
    // 2026-11-02: the phone's track list / pad split handle (28 px) sits
    // between them now (default split unchanged); the user drags it to give
    // the pad more room — see phone_split_handle_test.dart. The phone roll
    // also lost its tool row and its always-on velocity lane (simple roll,
    // phone_grid_simple_test.dart): 844x390 0.0 -> 60.8, 390x844 246 -> 333.2.
    // Later that day the audition row (loop · bars · Solo) moved into the
    // transport's loop button sheet: the roll starts 22.8 px higher and
    // is 22.8 px taller (844x390 60.8 -> 83.6, 390x844 333.2 -> 356.0).
    // UI/UX recovery: 48px touch targets replace the previous shrunken bars.
    // Check usable roll space rather than freezing the old toolbar coordinates.
    for (final (size, minimumHeight) in const [(Size(844, 390), 60.0), (Size(390, 844), 330.0)]) {
      testWidgets('phone ${size.width.toInt()}x${size.height.toInt()} keeps usable roll space with touch targets', (tester) async {
        final vp = await measure(tester, size, desktop: false);
        expect(vp.height, greaterThanOrEqualTo(minimumHeight));
        expect(find.byType(TimelineMinimap), findsNothing);
        expect(find.byKey(const ValueKey('top-view-switch')), findsNothing);
      });
    }
  });
}
