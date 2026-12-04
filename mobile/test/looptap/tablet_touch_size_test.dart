// ui-029 B (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): the desktop
// layout on a tablet takes a finger: what is pressed is 44 or more, the
// track rows are 36, the handles 28. On a PC every size is as it was.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/touch_target.dart';

import '../support/phone_editor.dart';

const _tablet = Size(1180, 820);

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDeviceShortSide = 820;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.inspectorOpen.value = true;
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// The box a press on [key] is taken in: the nearest [TouchTarget] around
  /// it (or holding it), else its own.
  Size pressBox(WidgetTester tester, String key) {
    final around = find.ancestor(of: k(key), matching: find.byType(TouchTarget));
    final own = tester.getSize(k(key).first);
    if (around.evaluate().isEmpty) return own;
    final box = tester.getSize(around.first);
    return Size(box.width > own.width ? box.width : own.width, box.height > own.height ? box.height : own.height);
  }

  Future<void> open(WidgetTester tester, {Size size = _tablet}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(tracks: const ['melody', 'bass', 'drums']), size: size);
    expect(find.byType(DesktopTopBar), findsOneWidget);
  }

  group('the parts', () {
    Widget app(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

    testWidgets('TouchTarget: a small button is pressed anywhere in a box of 44; what is drawn keeps its size', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(
        app(
          TouchTarget(
            key: const ValueKey('target'),
            child: GestureDetector(
              key: const ValueKey('button'),
              onTap: () => presses++,
              child: const SizedBox(width: 20, height: 20, child: ColoredBox(color: Colors.white)),
            ),
          ),
        ),
      );
      expect(tester.getSize(k('target')), const Size(44, 44));
      expect(tester.getSize(k('button')), const Size(20, 20));
      final box = tester.getRect(k('target'));
      await tester.tapAt(box.topLeft + const Offset(2, 2));
      await tester.tapAt(box.bottomRight - const Offset(2, 2));
      await tester.tapAt(box.center);
      expect(presses, 3);
      // outside the box: nothing
      await tester.tapAt(box.topLeft - const Offset(4, 4));
      expect(presses, 3);
    });

    testWidgets('TouchTarget on a PC is the child alone', (tester) async {
      LayoutMode.debugDesktopOverride = true;
      await tester.pumpWidget(
        app(const TouchTarget(key: ValueKey('target'), child: SizedBox(width: 20, height: 20))),
      );
      expect(tester.getSize(k('target')), const Size(20, 20));
      expect(touchSize(36), 36);
      LayoutMode.debugDesktopOverride = false;
      expect(touchSize(36), 44);
      expect(touchSize(16, 28), 28);
    });

    testWidgets('TouchBand: a press above or below a control, inside the row, reaches it', (tester) async {
      final presses = <String>[];
      Widget button(String id, double width) => GestureDetector(
        key: ValueKey(id),
        onTap: () => presses.add(id),
        child: SizedBox(width: width, height: 24, child: const ColoredBox(color: Colors.white)),
      );
      await tester.pumpWidget(
        app(
          SizedBox(
            key: const ValueKey('row'),
            width: 300,
            height: 44,
            child: TouchBand(child: Row(children: [button('a', 60), const SizedBox(width: 20), button('b', 60)])),
          ),
        ),
      );
      final row = tester.getRect(k('row'));
      await tester.tapAt(row.topLeft + const Offset(30, 2));
      await tester.tapAt(row.bottomLeft + const Offset(110, -2));
      expect(presses, ['a', 'b']);
      // between the two: nothing
      await tester.tapAt(row.topLeft + const Offset(70, 2));
      expect(presses, ['a', 'b']);
    });
  });

  group('the editor on a tablet', () {
    testWidgets('7. the top bar: every button is pressed in 44 or more; the bar is one row at 1180 and at 1024', (
      tester,
    ) async {
      for (final size in const [_tablet, Size(1024, 768), Size(1007, 601)]) {
        LayoutMode.debugDeviceShortSide = size.shortestSide;
        await open(tester, size: size);
        for (final key in [
          'top-back',
          'top-metro',
          'top-count-in',
          'top-loop',
          'top-stop',
          'top-play',
          'top-record',
          'top-undo',
          'top-redo',
          'top-mixer',
        ]) {
          if (k(key).evaluate().isEmpty) continue; // (folded away in a narrow bar)
          final box = pressBox(tester, key);
          expect(box.width, greaterThanOrEqualTo(44), reason: '$key at $size');
          expect(box.height, greaterThanOrEqualTo(44), reason: '$key at $size');
        }
        for (final key in ['top-view-switch', 'top-song-info', 'top-export']) {
          expect(pressBox(tester, key).height, greaterThanOrEqualTo(44), reason: '$key at $size');
        }
        // what is drawn keeps the PC's size
        expect(tester.getSize(k('top-view-switch')).height, 36);
        expect(tester.getSize(k('top-record')).height, 36);
        expect(tester.getSize(k('desktop-top-bar')).height, DesktopTopBar.height);
        expect(h.overflows, isEmpty, reason: '$size');
      }
    });

    testWidgets('7, 8. the edit view: track rows of 36, S / mute / menu 44 wide, the handle 28, the tool row 44', (
      tester,
    ) async {
      await open(tester);
      expect(Arrangement.thinRowHeightFor(TextScaler.noScaling), 33, reason: '36 with the gap');
      for (final key in ['solo-melody', 'mute-melody', 'track-menu-melody']) {
        final size = tester.getSize(k(key));
        expect(size.width, 44, reason: key);
        expect(size.height, greaterThanOrEqualTo(30), reason: key);
      }
      expect(DesktopSplitHandle.height, 28);
      expect(tester.getSize(find.byType(DesktopSplitHandle)).height, 28);
      expect(tester.getSize(k('desktop-tool-row')).height, 44);
      expect(pressBox(tester, 'edit-tracks-fold').width, greaterThanOrEqualTo(44));
      expect(h.overflows, isEmpty);
    });

    testWidgets('7. the arrange view: the section band is 40, its tools and the zoom buttons 44', (tester) async {
      await open(tester);
      await tester.tap(k('view-arrange'));
      await tester.pumpAndSettle();
      expect(SongSectionBand.height, 40);
      expect(tester.getSize(find.byType(SongSectionBand)).height, 40);
      expect(Arrangement.bandHeaderHeight, 60);
      for (final key in ['timeline-zoom-out', 'timeline-zoom-in']) {
        expect(tester.getSize(k(key)).width, greaterThanOrEqualTo(44), reason: key);
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
      }
      expect(tester.getSize(k('timeline-zoom-label')).height, 44);
      expect(h.overflows, isEmpty);
    });

    testWidgets('7. the mixer: Solo, mute and close are pressed in 44', (tester) async {
      await open(tester);
      await tester.tap(k('top-mixer'));
      await tester.pumpAndSettle();
      expect(tester.getSize(k('mixer-panel-close')).height, greaterThanOrEqualTo(44));
      for (final key in ['mixer-solo-melody', 'mixer-mute-melody', 'mixer-solo-drums', 'mixer-mute-drums']) {
        final box = pressBox(tester, key);
        expect(box.height, greaterThanOrEqualTo(44), reason: key);
        expect(box.width, greaterThanOrEqualTo(44), reason: key);
        // what is drawn keeps the PC's height
        expect(tester.getSize(k(key)).height, 30, reason: key);
      }
      expect(h.overflows, isEmpty);
    });
  });

  group('a PC is as it was', () {
    test('7, 8. the sizes', () {
      LayoutMode.debugDesktopOverride = true;
      expect(Arrangement.thinRowHeightFor(TextScaler.noScaling), 23);
      expect(DesktopSplitHandle.height, 16);
      expect(SongSectionBand.height, 28);
      expect(Arrangement.bandHeaderHeight, 48);
      expect(DesktopTimeline.scrollBarHeight, 14);
    });
  });
}
