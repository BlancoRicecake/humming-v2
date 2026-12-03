// ui-030 C (docs/specs/ui/ui-030-phone-small-sheets.md, PWO-10): the range
// loop is a page of the phone's playback settings (no sheet from the
// bottom): the whole section or a range, the range's first and last bar
// (− / +), "from the start", and the solo comparison when a track is
// soloed.
//
// The real editor on a landscape phone screen. The numbers in the test
// names are the spec's acceptance tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/widgets/arrangement.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';

void main() {
  final h = PhoneEditorHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  Finder k(String key) => find.byKey(ValueKey(key));

  /// One section of four bars: melody, bass and drums.
  Song song() => h.song(
    sections: [
      Section(
        id: 'sec-A',
        name: 'A',
        bars: 4,
        removedBaseTracks: {
          for (final t in Section(id: 'x', name: 'x').trackMetas)
            if (!const ['melody', 'bass', 'drums'].contains(t.id)) t.id,
        },
      ),
    ],
  );

  /// The arrange view (its lanes show the looped range), then the playback
  /// settings on their range page.
  Future<void> openLoop(WidgetTester tester) async {
    await tester.tap(k('phone-bpm'));
    await tester.pumpAndSettle();
    expect(k('playback-settings'), findsOneWidget);
    await tester.ensureVisible(k('play-loop'));
    await tester.pumpAndSettle();
    await tester.tap(k('play-loop'));
    await tester.pumpAndSettle();
    expect(k('play-loop-page'), findsOneWidget);
  }

  Future<void> closePanel(WidgetTester tester) async {
    Navigator.of(tester.element(k('playback-settings'))).pop();
    await tester.pumpAndSettle();
    expect(k('playback-settings'), findsNothing);
  }

  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));

  /// The looped range the editor shows (null = the whole section).
  (int, int)? looped(WidgetTester tester) {
    final r = lanes(tester).loopRange;
    return r == null ? null : (r.start, r.end);
  }

  String bar(WidgetTester tester, String id) => tester.widget<Text>(k('$id-value')).data!;

  bool chosen(WidgetTester tester, String key) =>
      tester.widget<Semantics>(find.ancestor(of: k(key), matching: find.byType(Semantics)).first).properties.selected ==
      true;

  testWidgets('11. "loop a range" turns the same window to the range page; "<" and "back" go to the settings', (tester) async {
    await h.open(tester, song());
    await tester.tap(k('phone-bpm'));
    await tester.pumpAndSettle();
    final window = tester.getRect(k('playback-settings'));
    await tester.tap(k('play-loop'));
    await tester.pumpAndSettle();
    expect(k('play-loop-page'), findsOneWidget);
    expect(k('play-metronome'), findsNothing);
    expect(k('audition-sheet'), findsNothing, reason: 'no sheet from the bottom');
    expect(find.byType(BottomSheet), findsNothing);
    // the same window: the same place and width
    final page = tester.getRect(k('playback-settings'));
    expect(page.left, window.left);
    expect(page.top, window.top);
    expect(page.width, window.width);
    expect(find.text('구간 반복'), findsOneWidget);
    expect(find.text('전체 반복'), findsOneWidget);
    expect(find.text('구간만'), findsOneWidget);
    expect(find.text('처음부터'), findsOneWidget);
    expect(find.descendant(of: k('playback-settings'), matching: find.textContaining('끔')), findsNothing);
    expect(tester.getSize(k('play-loop-back')), const Size(44, 44));

    await tester.tap(k('play-loop-back'));
    await tester.pumpAndSettle();
    expect(k('play-loop-page'), findsNothing);
    expect(k('play-metronome'), findsOneWidget);

    // "back": first to the settings, then the window closes
    await tester.tap(k('play-loop'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('play-loop-page'), findsNothing);
    expect(k('playback-settings'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('playback-settings'), findsNothing);

    // a press outside closes the window from the range page too
    await tester.tap(k('phone-bpm'));
    await tester.pumpAndSettle();
    await tester.tap(k('play-loop'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(60, 330));
    await tester.pumpAndSettle();
    expect(k('playback-settings'), findsNothing);
    expect(h.overflows, isEmpty);
  });

  testWidgets('12. "range only" with bars 1 to 1 loops that bar; "whole section" loops the section', (tester) async {
    await h.open(tester, song());
    await showPhoneArrange(tester);
    expect(looped(tester), isNull);
    await openLoop(tester);
    expect(chosen(tester, 'loop-whole'), isTrue);
    expect(chosen(tester, 'loop-range'), isFalse);
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '4'));

    await press(tester, 'loop-range');
    expect(chosen(tester, 'loop-range'), isTrue);
    expect(looped(tester), (0, 64));
    for (var i = 0; i < 3; i++) {
      await press(tester, 'loop-end-less');
    }
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '1'));
    expect(looped(tester), (0, 16));

    await press(tester, 'loop-whole');
    expect(chosen(tester, 'loop-whole'), isTrue);
    expect(looped(tester), isNull);
    // the bars are kept for the next time
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '1'));
    // changing a bar turns the range on
    await press(tester, 'loop-end-more');
    expect(chosen(tester, 'loop-range'), isTrue);
    expect(looped(tester), (0, 32));

    // the settings' row shows that a range is looped; the window opened
    // again shows the editor's values
    await closePanel(tester);
    await openLoop(tester);
    expect(chosen(tester, 'loop-range'), isTrue);
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '2'));
    await closePanel(tester);
    expect(h.overflows, isEmpty);
  });

  testWidgets('13. the bars: − / + of 44, never outside the section, and the first bar never passes the last', (tester) async {
    await h.open(tester, song());
    await showPhoneArrange(tester);
    await openLoop(tester);
    for (final key in ['loop-start-less', 'loop-start-more', 'loop-end-less', 'loop-end-more']) {
      expect(tester.getSize(k(key)), const Size(44, 44), reason: key);
    }
    for (final key in ['loop-whole', 'loop-range', 'loop-restart']) {
      expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
    }
    // at the ends: nothing happens
    await press(tester, 'loop-start-less');
    await press(tester, 'loop-end-more');
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '4'));
    expect(looped(tester), isNull, reason: 'a press that changes nothing does not turn the range on');

    await press(tester, 'loop-end-less');
    await press(tester, 'loop-end-less');
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('1', '2'));
    // the first bar pushes the last one along
    await press(tester, 'loop-start-more');
    await press(tester, 'loop-start-more');
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('3', '3'));
    expect(looped(tester), (32, 48));
    // the last bar pulls the first one
    await press(tester, 'loop-end-less');
    expect((bar(tester, 'loop-start'), bar(tester, 'loop-end')), ('2', '2'));
    expect(looped(tester), (16, 32));
    await closePanel(tester);
    expect(h.overflows, isEmpty);
  });

  testWidgets('14. "from the start" goes to the range’s first step; the solo buttons only while a track is soloed', (tester) async {
    await h.open(tester, song());
    await showPhoneArrange(tester);
    await openLoop(tester);
    expect(k('loop-compare'), findsNothing);
    expect(k('loop-clear-solo'), findsNothing);
    // bars 2 to 4: the playhead waits at bar 2
    await press(tester, 'loop-start-more');
    expect(looped(tester), (16, 64));
    expect(lanes(tester).playStep.value, 16);
    await closePanel(tester);

    await tester.tap(k('solo-melody'));
    await tester.pumpAndSettle();
    await openLoop(tester);
    expect(k('loop-compare'), findsOneWidget);
    expect(k('loop-clear-solo'), findsOneWidget);
    expect(find.text('Solo 1 · 전체와 비교'), findsOneWidget);
    await press(tester, 'loop-compare');
    expect(find.text('전체 파트 · Solo로 비교'), findsOneWidget);
    await press(tester, 'loop-restart');
    expect(lanes(tester).playStep.value, 16);
    await press(tester, 'loop-clear-solo');
    expect(k('loop-compare'), findsNothing);
    expect(k('loop-clear-solo'), findsNothing);
    await closePanel(tester);
    expect(h.overflows, isEmpty);
  });

  for (final (name, size, insets, locale, long) in const [
    ('844', kPhone, EdgeInsets.zero, 'ko', false),
    ('notch', kPhone, kPhoneInsets, 'ko', false),
    ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
    ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
    ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('the range page (a track soloed) stays on the screen and nothing overflows: $name', (tester) async {
      await h.open(tester, song(), size: size, insets: insets, locale: locale, long: long);
      await showPhoneArrange(tester);
      await tester.tap(k('solo-melody'));
      await tester.pumpAndSettle();
      await openLoop(tester);
      final panel = tester.getRect(k('playback-settings'));
      expect(panel.left, greaterThanOrEqualTo(insets.left + 8));
      expect(panel.right, lessThanOrEqualTo(size.width - insets.right - 8));
      expect(panel.bottom, lessThanOrEqualTo(size.height - insets.bottom - 8));
      // every control is reached (a small phone scrolls)
      for (final key in ['loop-whole', 'loop-range', 'loop-start-less', 'loop-end-more', 'loop-restart', 'loop-clear-solo']) {
        await tester.ensureVisible(k(key));
        await tester.pumpAndSettle();
        expect(panel.contains(tester.getCenter(k(key))), isTrue, reason: key);
      }
      expect(h.overflows, isEmpty);
      await closePanel(tester);
    });
  }
}
