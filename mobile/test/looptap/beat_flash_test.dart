// ui-028 (docs/specs/ui/ui-028-hum-beat-flash.md) B: the beat for the eye.
// A border that lights up once a beat, and a number with four cells.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/widgets/beat_flash.dart';

import '../support/offline_fonts.dart';

void main() {
  setUp(useOfflineTestFonts);

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<BeatSignal> show(WidgetTester tester, {int bpm = 120, bool reduce = false}) async {
    final signal = BeatSignal();
    addTearDown(signal.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: BeatFlash(
              signal: signal,
              bpm: bpm,
              child: Center(child: BeatCount(signal: signal)),
            ),
          ),
        ),
      ),
    );
    return signal;
  }

  BeatFlashState flash(WidgetTester tester) => tester.state<BeatFlashState>(find.byType(BeatFlash));
  String number(WidgetTester tester) => tester.widget<Text>(k('beat-count-number')).data!;
  int cellsOn(WidgetTester tester) => [
    for (var i = 1; i <= 4; i++)
      if (k('beat-count-cell-$i-on').evaluate().isNotEmpty) i,
  ].length;

  testWidgets('1. the border lights up on a beat and fades; the first beat is brighter and thicker', (tester) async {
    final signal = await show(tester);
    expect(flash(tester).level, 0, reason: 'dark before the first beat');
    expect(k('beat-count'), findsNothing, reason: 'no number without a beat');

    signal.tick(beat: 1, accent: true);
    await tester.pump();
    final first = flash(tester).level;
    expect(first, 1);
    expect(flash(tester).strokeWidth, 3);
    await tester.pump(const Duration(milliseconds: 100));
    expect(flash(tester).level, inExclusiveRange(0, first), reason: 'fading');
    await tester.pump(const Duration(milliseconds: 200));
    expect(flash(tester).level, 0, reason: 'dark again well before the next beat (500 ms)');

    signal.tick(beat: 2, accent: false);
    await tester.pump();
    expect(flash(tester).level, .5, reason: 'the other beats: half as bright');
    expect(flash(tester).strokeWidth, 2);
    await tester.pump(const Duration(milliseconds: 300));
    expect(flash(tester).level, 0);
  });

  testWidgets('1. the number and the four cells follow the beat', (tester) async {
    final signal = await show(tester);
    for (final beat in [1, 2, 3, 4, 1]) {
      signal.tick(beat: beat, accent: beat == 1);
      await tester.pump();
      expect(number(tester), '$beat');
      expect(cellsOn(tester), beat);
      await tester.pump(const Duration(milliseconds: 500));
    }
    // a count-in has its own number: this one stays away
    signal.tick(beat: 1, accent: true, countIn: true);
    await tester.pump();
    expect(k('beat-count'), findsNothing);
    expect(flash(tester).level, 1, reason: 'the border counts in too');
    // the take is over
    signal.clear();
    await tester.pump(const Duration(milliseconds: 300));
    expect(k('beat-count'), findsNothing);
    expect(flash(tester).level, 0);
  });

  testWidgets('2. "reduce motion": the border stays dark, the number and the cells still change', (tester) async {
    final signal = await show(tester, reduce: true);
    for (final beat in [1, 2, 3]) {
      signal.tick(beat: beat, accent: beat == 1);
      await tester.pump();
      expect(flash(tester).level, 0);
      expect(number(tester), '$beat');
      expect(cellsOn(tester), beat);
      await tester.pump(const Duration(milliseconds: 100));
      expect(flash(tester).level, 0);
    }
  });

  testWidgets('3. faster than 180 BPM: the border on the first beat of the bar only, the number on every beat', (tester) async {
    final signal = await show(tester, bpm: 200);
    signal.tick(beat: 1, accent: true);
    await tester.pump();
    expect(flash(tester).level, 1);
    await tester.pump(const Duration(milliseconds: 300));
    for (final beat in [2, 3, 4]) {
      signal.tick(beat: beat, accent: false);
      await tester.pump();
      expect(flash(tester).level, 0, reason: 'beat $beat does not flash');
      expect(number(tester), '$beat');
      await tester.pump(const Duration(milliseconds: 300));
    }
    signal.tick(beat: 1, accent: true);
    await tester.pump();
    expect(flash(tester).level, 1);
    await tester.pump(const Duration(milliseconds: 300));

    // at 180 itself every beat still flashes (three a second)
    final at180 = await show(tester, bpm: 180);
    at180.tick(beat: 2, accent: false);
    await tester.pump();
    expect(flash(tester).level, .5);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('the fade is half a beat, at most 240 ms', (tester) async {
    // 60 BPM: half a beat is 500 ms, the fade stops at 240
    final slow = await show(tester, bpm: 60);
    slow.tick(beat: 1, accent: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 239));
    expect(flash(tester).level, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 2));
    expect(flash(tester).level, 0);
    // 170 BPM: half a beat is 176 ms
    final fast = await show(tester, bpm: 170);
    fast.tick(beat: 1, accent: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(flash(tester).level, 0);
  });

  testWidgets('a signal told while the tree is taken down does nothing', (tester) async {
    final signal = await show(tester);
    signal.tick(beat: 1, accent: true);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    signal.tick(beat: 2, accent: false);
    signal.clear();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
