// ui-022 part 2 (docs/specs/ui/ui-022-phone-drums-pad.md, PWO-03 A to E):
// the phone's drum track and sample pad. The drum grid, the pads of both
// hands, the drum sounds, the sample pad's screen, a pad's sound.
//
// The real editor on a landscape phone screen. The sound plugin is a fake
// that writes down the notes it is told. The numbers in the test names are
// the acceptance tests of the spec's second part.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/surfaces/phone_drum_grid.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';

/// Every drum note the editor sounds, as (channel, key).
class _Midi implements MidiPro {
  final List<(int, int)> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    if (channel != SynthEngine.clickChannel) notes.add((channel, key));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  final h = PhoneEditorHarness();
  late _Midi midi;

  setUp(() async {
    await h.setUp();
    LoopPrefs.instance.resetGridLayout();
    midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  const seven = ['crash', 'ride', 'midi_46', 'hihat', 'snare', 'cowbell', 'kick'];

  /// A song with a drum track of [kinds] and [hits] ((kind, step)), [bars]
  /// long.
  Song drumSong({
    String id = 'drums',
    List<String> kinds = const ['hihat', 'snare', 'kick'],
    List<(String, int)> hits = const [('kick', 0), ('snare', 4), ('hihat', 2)],
    int bars = 2,
  }) {
    final s = h.song(id: id, tracks: ['melody', 'drums']);
    s.sections.first
      ..bars = bars
      ..tracks['drums'] = TrackData(
        drumKinds: kinds,
        drums: [for (final (kind, step) in hits) DrumNote(kind: kind, step: step)],
      );
    return s;
  }

  /// Opens [s] on the drum track's grid.
  Future<void> openGrid(
    WidgetTester tester,
    Song s, {
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    await h.open(tester, s, size: size, locale: locale, long: long, insets: insets);
    await phoneEditTrack(tester, 'drums');
    await tester.tap(k('phone-surface-grid'));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneDrumGrid), findsOneWidget);
    midi.notes.clear();
  }

  PhoneDrumGridState grid(WidgetTester tester) => tester.state<PhoneDrumGridState>(find.byType(PhoneDrumGrid));

  /// The screen point of the middle of the cell of [kind] at [step].
  Offset cell(WidgetTester tester, String kind, int step) =>
      tester.getRect(find.byType(PhoneDrumGrid)).topLeft + grid(tester).cellCenter(kind, step);

  /// The drum track's hits as (kind, step).
  Set<(String, int)> hits(WidgetTester tester) => {
    for (final n in h.editor(tester).debugSections.first.tracks['drums']!.drumNotes) (n.kind, n.step),
  };

  Future<void> tapCell(WidgetTester tester, String kind, int step) async {
    await tester.tapAt(cell(tester, kind, step));
    // (a drum hit sends its note-off 0.22 s later)
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 1; i <= 6; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 6)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('B. the drum grid', () {
    testWidgets('7. 844 x 390, two bars: a 30 px code column, cells of 24 px or more, seven rows without scrolling', (tester) async {
      await openGrid(tester, drumSong(kinds: seven));
      expect(PhoneDrumGrid.labelWidth, 30);
      final rect = tester.getRect(find.byType(PhoneDrumGrid));
      expect(rect.left, 16, reason: 'the whole width between the panel\'s edges');
      expect(rect.right, 844 - 16);
      final g = grid(tester);
      expect(g.cellWidth, greaterThanOrEqualTo(24));
      expect(g.cellWidth * 32, closeTo(rect.width - 30, .5), reason: 'the 32 steps fill the width');
      expect(g.rowHeight, greaterThanOrEqualTo(32));
      expect(g.rowHeight * 7, closeTo(rect.height - PhoneDrumGrid.rulerHeight, .5), reason: 'the seven rows fill the height');
      expect(g.scroll, Offset.zero);
      // the tools
      for (final (name, tip) in [('add', '넣기'), ('erase', '지우기')]) {
        expect(find.descendant(of: find.byTooltip(tip), matching: k('phone-drum-tool-$name')), findsOneWidget);
      }
      expect(h.overflows, isEmpty);
    });

    testWidgets('7. eight rows still fit 844 x 390 (with a home bar too); on a shorter phone they scroll up and down', (tester) async {
      const eight = [...seven, 'rimshot'];
      await openGrid(tester, drumSong(id: 'eight', kinds: eight));
      expect(grid(tester).rowHeight, greaterThanOrEqualTo(32));
      expect(grid(tester).rowHeight * 8, closeTo(tester.getRect(find.byType(PhoneDrumGrid)).height - 16, .5));
      await openGrid(tester, drumSong(id: 'eight-notch', kinds: eight), insets: kPhoneInsets);
      expect(grid(tester).rowHeight, greaterThanOrEqualTo(32));
      expect(grid(tester).rowHeight * 8, closeTo(tester.getRect(find.byType(PhoneDrumGrid)).height - 16, .5), reason: 'still no scrolling');
      // 667 x 375 with a home bar: 8 px short
      await openGrid(tester, drumSong(id: 'eight-small', kinds: eight), size: kPhoneSmall, insets: kPhoneInsets);
      final g = grid(tester);
      expect(g.rowHeight, 32, reason: 'never lower than a finger');
      final lane = tester.getRect(find.byType(PhoneDrumGrid)).height - 16;
      expect(g.rowHeight * 8, greaterThan(lane));
      // a drag up brings the last row in
      final at = tester.getRect(find.byType(PhoneDrumGrid)).center;
      await drag(tester, at, at - const Offset(0, 60));
      expect(grid(tester).scroll.dy, greaterThan(0));
      expect(h.overflows, isEmpty);
    });

    testWidgets('8. four bars: the cells keep a finger\'s width and the grid scrolls sideways; a drag adds nothing', (tester) async {
      await openGrid(tester, drumSong(bars: 4));
      final g = grid(tester);
      expect(g.fitCell, lessThan(PhoneDrumGrid.minFingerCell), reason: '64 steps do not fit');
      expect(g.cellWidth, PhoneDrumGrid.minFingerCell);
      final before = hits(tester);
      final at = tester.getRect(find.byType(PhoneDrumGrid)).center;
      await drag(tester, at, at - const Offset(150, 0));
      expect(grid(tester).scroll.dx, closeTo(150, 12));
      expect(hits(tester), before, reason: 'a drag turns nothing on');
      // the last step can be reached and pressed
      await drag(tester, at, at - const Offset(600, 0));
      await tapCell(tester, 'kick', 63);
      expect(hits(tester), contains(('kick', 63)));
      // never past the end
      expect(grid(tester).scroll.dx, lessThanOrEqualTo(g.cellWidth * 64 - (tester.getRect(find.byType(PhoneDrumGrid)).width - 30) + .5));
    });

    testWidgets('9. add: a tap turns a cell on (it sounds once), another tap turns it off', (tester) async {
      await openGrid(tester, drumSong());
      await tapCell(tester, 'snare', 12);
      expect(hits(tester), contains(('snare', 12)));
      expect(midi.notes.map((n) => n.$2), [38], reason: 'the snare, once');
      await tapCell(tester, 'snare', 12);
      expect(hits(tester), isNot(contains(('snare', 12))));
      expect(midi.notes, hasLength(1), reason: 'turning off is quiet');
      // undo takes a cell that was turned on away again (quick taps one after
      // the other are one undo step, as they always were)
      await tapCell(tester, 'kick', 8);
      expect(hits(tester), contains(('kick', 8)));
      await tester.tap(k('phone-undo'));
      await tester.pump();
      expect(hits(tester), isNot(contains(('kick', 8))));
    });

    testWidgets('10. erase: a drag turns off the cells it passes, as one undo step; a tap never turns a cell on', (tester) async {
      await openGrid(tester, drumSong(hits: [('hihat', 4), ('hihat', 5), ('hihat', 6), ('hihat', 12), ('kick', 5)]));
      await tester.tap(k('phone-drum-tool-erase'));
      await tester.pump();
      await drag(tester, cell(tester, 'hihat', 3), cell(tester, 'hihat', 7));
      expect(hits(tester), {('hihat', 12), ('kick', 5)}, reason: 'the three it passed; the kick under them stays');
      await tester.tap(k('phone-undo'));
      await tester.pump();
      expect(hits(tester), hasLength(5), reason: 'one undo brings the three back');
      // taps
      await tapCell(tester, 'snare', 20);
      expect(hits(tester), isNot(contains(('snare', 20))), reason: 'an empty cell stays empty');
      await tapCell(tester, 'hihat', 12);
      expect(hits(tester), isNot(contains(('hihat', 12))));
      expect(midi.notes, isEmpty, reason: 'erasing is quiet');
      // back to "add": a tap turns on again
      await tester.tap(k('phone-drum-tool-add'));
      await tester.pump();
      await tapCell(tester, 'snare', 20);
      expect(hits(tester), contains(('snare', 20)));
    });

    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('23. the drum grid and its row fit: $name', (tester) async {
        await openGrid(tester, drumSong(id: 'fit-$name', kinds: seven), size: size, locale: locale, long: long, insets: insets);
        expect(h.overflows, isEmpty);
        expect(grid(tester).cellWidth, greaterThanOrEqualTo(PhoneDrumGrid.minFingerCell));
        expect(tester.getRect(k('phone-hum')).right, lessThanOrEqualTo(size.width - insets.right));
      });
    }
  });

  group('B. two fingers on the drum grid', () {
    /// Two fingers down at [a] and [b], moved by [da] and [db], then lifted
    /// one after the other.
    Future<void> twoFingers(WidgetTester tester, Offset a, Offset b, Offset da, Offset db) async {
      final g1 = await tester.startGesture(a, pointer: 21);
      await tester.pump(const Duration(milliseconds: 20));
      final g2 = await tester.startGesture(b, pointer: 22);
      await tester.pump(const Duration(milliseconds: 20));
      // (small steps: the test moves the fingers one after the other, and a
      // big step of one finger alone would read as a spread)
      const steps = 40;
      for (var i = 0; i < steps; i++) {
        await g1.moveBy(da / steps.toDouble());
        await g2.moveBy(db / steps.toDouble());
        if (i % 8 == 7) await tester.pump(const Duration(milliseconds: 16));
      }
      await g1.up();
      await tester.pump(const Duration(milliseconds: 20));
      // the finger that is left moves on and lifts: nothing more happens
      await g2.moveBy(const Offset(15, 5));
      await g2.up();
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (final erase in const [false, true]) {
      final tool = erase ? 'erase' : 'add';
      testWidgets('11. $tool: spreading makes the cells wider (48 at most), squeezing narrower (the whole section at least); no cell changes', (tester) async {
        await openGrid(tester, drumSong(bars: 4, hits: [('kick', 0), ('snare', 20), ('hihat', 21), ('hihat', 22)]));
        if (erase) {
          await tester.tap(k('phone-drum-tool-erase'));
          await tester.pump();
        }
        final before = hits(tester);
        final g = grid(tester);
        final fit = g.fitCell;
        expect(g.cellWidth, PhoneDrumGrid.minFingerCell);
        final c = tester.getRect(find.byType(PhoneDrumGrid)).center;
        // (the first finger lands on a lit cell's row: nothing is erased)
        await twoFingers(tester, c - const Offset(40, 0), c + const Offset(40, 0), const Offset(-60, 0), const Offset(60, 0));
        final wide = grid(tester).cellWidth;
        expect(wide, greaterThan(PhoneDrumGrid.minFingerCell + 5));
        await twoFingers(tester, c - const Offset(60, 0), c + const Offset(60, 0), const Offset(-250, 0), const Offset(250, 0));
        expect(grid(tester).cellWidth, PhoneDrumGrid.maxCell, reason: 'no wider than 48');
        await twoFingers(tester, c - const Offset(300, 0), c + const Offset(300, 0), const Offset(280, 0), const Offset(-280, 0));
        expect(grid(tester).cellWidth, closeTo(fit, .01), reason: 'no narrower than the whole section');
        expect(grid(tester).scroll.dx, 0);
        expect(hits(tester), before, reason: 'no cell was turned on or off');
        expect(midi.notes, isEmpty);
        // a narrow cell can still be pressed
        if (!erase) {
          await tapCell(tester, 'kick', 40);
          expect(hits(tester), contains(('kick', 40)));
        }
      });
    }

    testWidgets('11. two fingers moved together move the grid and change no width', (tester) async {
      await openGrid(tester, drumSong(bars: 4));
      final before = hits(tester);
      final width = grid(tester).cellWidth;
      final c = tester.getRect(find.byType(PhoneDrumGrid)).center;
      await twoFingers(tester, c - const Offset(40, 0), c + const Offset(40, 0), const Offset(-120, 0), const Offset(-120, 0));
      expect(grid(tester).scroll.dx, closeTo(120, 8));
      expect(grid(tester).cellWidth, width);
      expect(hits(tester), before);
    });

    testWidgets('11. a second finger gives up an erase in progress', (tester) async {
      await openGrid(tester, drumSong(hits: [('hihat', 4), ('hihat', 5), ('hihat', 6)]));
      await tester.tap(k('phone-drum-tool-erase'));
      await tester.pump();
      final g1 = await tester.startGesture(cell(tester, 'hihat', 3), pointer: 31);
      await tester.pump(const Duration(milliseconds: 20));
      await g1.moveTo(cell(tester, 'hihat', 5));
      await tester.pump(const Duration(milliseconds: 20));
      final g2 = await tester.startGesture(cell(tester, 'kick', 20), pointer: 32);
      await tester.pump(const Duration(milliseconds: 20));
      await g1.up();
      await g2.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(hits(tester), {('hihat', 4), ('hihat', 5), ('hihat', 6)}, reason: 'nothing was erased');
    });
  });
}
