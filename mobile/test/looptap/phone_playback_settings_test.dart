// ui-025 E (docs/specs/ui/ui-025-phone-sheets.md, PWO-06): the phone's
// playback settings. A small window under the top bar's BPM chip: the
// tempo (− number +, "tap tempo"), the metronome, the count-in, the way to
// the range loop. No swing, no bar count, no "clear track".
//
// The real editor at 844 x 390. The numbers in the test names are the
// spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/phone_playback_settings.dart';

import '../support/phone_editor.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  group('the tempo from presses', () {
    Duration ms(int v) => Duration(milliseconds: v);

    test('one press says nothing; the mean of the gaps after that', () {
      final t = TapTempo();
      expect(t.tap(ms(0)), isNull);
      expect(t.tap(ms(500)), 120);
      expect(t.tap(ms(1000)), 120);
      expect(t.tap(ms(1400)), 129, reason: '1400 ms over three gaps');
    });

    test('only the last four gaps count', () {
      final t = TapTempo();
      for (final at in [0, 1000, 2000, 3000]) {
        t.tap(ms(at));
      }
      // four more presses at 500 ms: the slow ones drop out one by one
      expect(t.tap(ms(3500)), 69);
      t.tap(ms(4000));
      t.tap(ms(4500));
      expect(t.tap(ms(5000)), 120);
    });

    test('more than two seconds without a press starts over', () {
      final t = TapTempo();
      t.tap(ms(0));
      expect(t.tap(ms(500)), 120);
      expect(t.tap(ms(2600)), isNull);
      expect(t.tap(ms(3000)), 150);
    });

    test('never outside 40 to 220', () {
      final fast = TapTempo()..tap(ms(0));
      expect(fast.tap(ms(100)), 220);
      final slow = TapTempo()..tap(ms(0));
      expect(slow.tap(ms(1900)), 40);
    });
  });

  group('the window', () {
    final h = PhoneEditorHarness();
    setUp(h.setUp);
    tearDown(h.tearDown);

    Future<void> openPanel(WidgetTester tester) async {
      await tester.tap(k('phone-bpm'));
      await tester.pumpAndSettle();
      expect(k('playback-settings'), findsOneWidget);
    }

    Future<void> closePanel(WidgetTester tester) async {
      await tester.tapAt(const Offset(60, 330));
      await tester.pumpAndSettle();
      expect(k('playback-settings'), findsNothing);
    }

    String chip(WidgetTester tester) =>
        tester.widget<Text>(find.descendant(of: k('phone-bpm'), matching: find.byType(Text))).textSpan!.toPlainText();

    /// A press on "tap tempo" at [at] on the pointer's own clock.
    Future<void> press(WidgetTester tester, int at) async {
      final gesture = await tester.createGesture();
      await gesture.down(tester.getCenter(k('play-tap-tempo')), timeStamp: Duration(milliseconds: at));
      await gesture.up(timeStamp: Duration(milliseconds: at + 40));
      await tester.pump();
    }

    testWidgets('28. the BPM chip opens a small window right under the top bar, under the chip; a press outside closes it', (tester) async {
      await h.open(tester, h.song());
      await openPanel(tester);
      final panel = tester.getRect(k('playback-settings'));
      final anchor = tester.getRect(k('phone-bpm'));
      expect(panel.top, greaterThanOrEqualTo(44));
      expect(panel.top, lessThan(60));
      expect((panel.center.dx - anchor.center.dx).abs(), lessThan(1));
      expect(panel.width, 360);
      expect(panel.bottom, lessThanOrEqualTo(390 - 8));
      // no title, no close button
      expect(find.text('재생 설정'), findsNothing);
      expect(find.descendant(of: k('playback-settings'), matching: find.byTooltip('닫기')), findsNothing);
      await closePanel(tester);
      // "back" closes it too
      await openPanel(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(k('playback-settings'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('29. − / + and typing the number change the tempo; four presses half a second apart make 120', (tester) async {
      await h.open(tester, h.song());
      expect(chip(tester), startsWith('92'));
      await openPanel(tester);
      await tester.tap(find.byTooltip('템포 높이기'));
      await tester.pumpAndSettle();
      expect(chip(tester), startsWith('93'));
      await tester.tap(find.byTooltip('템포 낮추기'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('템포 낮추기'));
      await tester.pumpAndSettle();
      expect(chip(tester), startsWith('91'));
      expect(find.descendant(of: k('playback-settings'), matching: find.text('91 BPM')), findsOneWidget);

      for (final key in ['play-tap-tempo']) {
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44));
      }
      expect(find.text('탭해서 맞추기'), findsOneWidget);
      await press(tester, 10000);
      expect(chip(tester), startsWith('91'), reason: 'one press says nothing');
      await press(tester, 10500);
      await press(tester, 11000);
      await press(tester, 11500);
      expect(chip(tester), startsWith('120'));
      expect(find.descendant(of: k('playback-settings'), matching: find.text('120 BPM')), findsOneWidget);
      // after a rest of more than two seconds the count starts over
      await press(tester, 14000);
      expect(chip(tester), startsWith('120'));
      await press(tester, 14400);
      expect(chip(tester), startsWith('150'));

      // the number itself: type it
      await tester.tap(find.descendant(of: k('playback-settings'), matching: find.text('150 BPM')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '76');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(chip(tester), startsWith('76'));
      await closePanel(tester);
      // one undo for the whole run of changes is the editor's rule; the
      // tempo is saved with the song
      final saved = await h.save(tester);
      expect(saved.bpm, 76);
      expect(h.overflows, isEmpty);
    });

    testWidgets('30. the metronome and the count-in are switched by their rows; "loop a range" turns the window to its range page', (tester) async {
      await h.open(tester, h.song());
      await openPanel(tester);
      bool on(String key) => tester.widget<Switch>(find.descendant(of: k(key), matching: find.byType(Switch))).value;
      for (final key in ['play-metronome', 'play-count-in', 'play-loop']) {
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(46), reason: key);
      }
      expect(on('play-metronome'), isFalse);
      await tester.tap(find.text('메트로놈'));
      await tester.pumpAndSettle();
      expect(on('play-metronome'), isTrue);
      expect(LoopPrefs.instance.metro.value, isTrue);
      expect(find.text('준비 박자'), findsOneWidget);
      expect(find.text('녹음 전에 네 번'), findsOneWidget);
      expect(on('play-count-in'), isTrue);
      await tester.tap(find.text('준비 박자'));
      await tester.pumpAndSettle();
      expect(on('play-count-in'), isFalse);
      // the values are the editor's: the window opened again shows them
      await closePanel(tester);
      await openPanel(tester);
      expect(on('play-metronome'), isTrue);
      expect(on('play-count-in'), isFalse);

      expect(find.text('구간 반복'), findsOneWidget);
      await tester.tap(k('play-loop'));
      await tester.pumpAndSettle();
      // ui-030 C: the range loop is a page of the same window
      // (phone_range_loop_test.dart)
      expect(k('playback-settings'), findsOneWidget);
      expect(k('play-loop-page'), findsOneWidget);
      expect(k('audition-sheet'), findsNothing);
      await closePanel(tester);
      LoopPrefs.instance.metro.value = false;
    });

    testWidgets('31, 32. no "count-in" word, no swing, no bar count, no "clear track"; a song with swing keeps it', (tester) async {
      await h.open(tester, h.song()..swing = .3);
      await openPanel(tester);
      final panel = k('playback-settings');
      for (final text in ['카운트인', '스윙', '마디 수', '트랙 비우기', '닫기']) {
        expect(find.descendant(of: panel, matching: find.textContaining(text)), findsNothing, reason: text);
      }
      expect(find.descendant(of: panel, matching: find.byType(Slider)), findsNothing);
      expect(find.descendant(of: panel, matching: find.byType(ChoiceChip)), findsNothing);
      await tester.tap(find.byTooltip('템포 높이기'));
      await tester.pumpAndSettle();
      await closePanel(tester);
      final saved = await h.save(tester);
      expect(saved.swing, .3);
      expect(saved.bpm, 93);
    });

    for (final (name, size, insets, locale, long) in const [
      ('notch', kPhone, kPhoneInsets, 'ko', false),
      ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
      ('932', kPhoneLarge, EdgeInsets.zero, 'ko', false),
      ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
      ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
    ]) {
      testWidgets('the window stays on the screen and nothing overflows: $name', (tester) async {
        await h.open(tester, h.song(), size: size, insets: insets, locale: locale, long: long);
        await openPanel(tester);
        final panel = tester.getRect(k('playback-settings'));
        expect(panel.left, greaterThanOrEqualTo(insets.left + 8));
        expect(panel.right, lessThanOrEqualTo(size.width - insets.right - 8));
        expect(panel.bottom, lessThanOrEqualTo(size.height - insets.bottom - 8));
        await tester.ensureVisible(k('play-loop'));
        await tester.pumpAndSettle();
        expect(panel.contains(tester.getCenter(k('play-loop'))), isTrue);
        expect(h.overflows, isEmpty);
      });
    }
  });
}
