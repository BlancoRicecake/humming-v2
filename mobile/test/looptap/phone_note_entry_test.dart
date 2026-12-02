// ui-021 (docs/specs/ui/ui-021-phone-note-entry.md, PWO-02): the phone's
// note entry on a melody / bass track. The pads and their tool row, the grid
// and its tools, the row for the picked notes, the "more" menus.
//
// The real editor on a landscape phone screen. The sound plugin is a fake
// that writes down the notes it is told. The numbers in the test names are
// the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/surfaces/live_pads.dart';
import 'package:humming/looptap/widgets/surfaces/phone_grid_tools.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';

/// Every note the editor sounds (not the metronome's).
class _Midi implements MidiPro {
  final List<int> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    if (channel != SynthEngine.clickChannel) notes.add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  final h = PhoneEditorHarness();
  final prefs = LoopPrefs.instance;
  late _Midi midi;

  setUp(() async {
    await h.setUp();
    prefs.resetGridLayout();
    midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    prefs.resetGridLayout();
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A song in A minor with a melody and a bass track (and drums).
  Song song({String id = 'entry'}) {
    final s = h.song(id: id, tracks: ['melody', 'bass', 'drums']);
    return Song.fromJson({...s.toJson(), 'key': 'A', 'scale': 'minor'});
  }

  /// Opens [s] on [track]'s editing surface.
  Future<void> openOn(
    WidgetTester tester,
    Song s, {
    String track = 'melody',
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    await h.open(tester, s, size: size, locale: locale, long: long, insets: insets);
    await phoneEditTrack(tester, track);
    midi.notes.clear();
  }

  /// Press and release the first pad; the notes it sounded.
  Future<List<int>> pressFirstPad(WidgetTester tester) async {
    midi.notes.clear();
    final pads = tester.getRect(find.byType(NotePads));
    final count = tester.widget<NotePads>(find.byType(NotePads)).visibleCount;
    final g = await tester.startGesture(Offset(pads.left + pads.width / count / 2, pads.center.dy));
    await tester.pump(const Duration(milliseconds: 60));
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    return [...midi.notes];
  }

  /// The option [key] of a row of options is the chosen one.
  bool segmentOn(WidgetTester tester, String key) =>
      tester.widget<Semantics>(find.ancestor(of: k(key), matching: find.byType(Semantics)).first).properties.selected ?? false;

  group('A. the pads', () {
    testWidgets('1. single | chord | power: one of the three, and the pads play it', (tester) async {
      await openOn(tester, song());
      expect(find.byType(NotePads), findsOneWidget, reason: 'a new install opens on the pads');
      expect(find.text('한 음'), findsOneWidget);
      expect(find.text('코드'), findsOneWidget);
      expect(find.text('파워'), findsOneWidget);
      expect(find.text('허밍'), findsOneWidget);
      expect(find.text('허밍 to MIDI'), findsNothing);
      expect(segmentOn(tester, 'phone-pad-mode-single'), isTrue);
      expect(await pressFirstPad(tester), hasLength(1));

      await tester.tap(k('phone-pad-mode-chord'));
      await tester.pump();
      expect(segmentOn(tester, 'phone-pad-mode-chord'), isTrue);
      expect(segmentOn(tester, 'phone-pad-mode-single'), isFalse);
      final chord = await pressFirstPad(tester);
      expect(chord, hasLength(3), reason: 'the key\'s triad');

      await tester.tap(k('phone-pad-mode-power'));
      await tester.pump();
      expect(segmentOn(tester, 'phone-pad-mode-power'), isTrue);
      expect(segmentOn(tester, 'phone-pad-mode-chord'), isFalse, reason: 'one of the three');
      final power = await pressFirstPad(tester);
      expect(power, hasLength(3));
      expect(power, isNot(chord), reason: 'root, fifth, octave: no third');
      expect((power..sort()).last - power.first, 12);

      await tester.tap(k('phone-pad-mode-single'));
      await tester.pump();
      expect(await pressFirstPad(tester), hasLength(1));
      expect(h.overflows, isEmpty);
    });

    testWidgets('1. the bass has no single | chord | power: it plays one note', (tester) async {
      await openOn(tester, song(), track: 'bass');
      expect(find.byType(NotePads), findsOneWidget);
      expect(k('phone-pad-mode-single'), findsNothing);
      expect(k('phone-pad-mode-chord'), findsNothing);
      expect(k('phone-pad-octave-value'), findsOneWidget, reason: 'the octave is there');
      expect(await pressFirstPad(tester), hasLength(1));
    });

    testWidgets('2. the octave stops at -2 and +2; the pads follow it', (tester) async {
      await openOn(tester, song());
      String value() => tester.widget<Text>(k('phone-pad-octave-value')).data!;
      expect(find.text('옥타브'), findsOneWidget);
      expect(value(), '0');
      final at0 = (await pressFirstPad(tester)).single;
      for (final want in ['+1', '+2', '+2']) {
        await tester.tap(k('phone-pad-octave-up'));
        await tester.pump();
        expect(value(), want);
      }
      expect((await pressFirstPad(tester)).single, at0 + 24);
      for (final want in ['+1', '0', '-1', '-2', '-2']) {
        await tester.tap(k('phone-pad-octave-down'));
        await tester.pump();
        expect(value(), want);
      }
      expect((await pressFirstPad(tester)).single, at0 - 24);
    });

    testWidgets('3. "more": the pad range, the instrument, notes from a MIDI file', (tester) async {
      var picked = 0;
      final s = song();
      await tester.binding.setSurfaceSize(kPhone);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(
        tester,
        EditScreen(
          key: const ValueKey('editor-more'),
          song: s,
          midiFilePicker: () async {
            picked++;
            return null;
          },
        ),
      );
      await phoneEditTrack(tester, 'melody');
      // neither is in the row any more
      expect(find.text('Piano 1'), findsNothing, reason: 'the instrument button left the row');
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      expect(k('phone-more-menu'), findsOneWidget);
      expect(find.text('음역'), findsOneWidget);
      expect(find.text('악기 바꾸기'), findsOneWidget);
      expect(find.text('MIDI 파일에서 가져오기'), findsOneWidget);

      // the range: one pad at a time, the pads follow, the menu stays open
      String range() => tester.widget<Text>(k('phone-more-range-value')).data!;
      int offset() => tester.widget<NotePads>(find.byType(NotePads)).offset;
      final before = range(), at = offset();
      await tester.tap(k('phone-more-range-plus'));
      await tester.pump();
      expect(offset(), at + 1);
      expect(range(), isNot(before));
      expect(k('phone-more-menu'), findsOneWidget);
      await tester.tap(k('phone-more-range-minus'));
      await tester.pump();
      expect(offset(), at);
      expect(range(), before);

      // the instrument window
      await tester.tap(k('phone-more-instrument'));
      await tester.pumpAndSettle();
      expect(k('phone-more-menu'), findsNothing, reason: 'an action closes the menu');
      final sheet = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_InstrumentSheet');
      expect(sheet, findsOneWidget);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();

      // notes from a MIDI file: the file picker
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-more-midi'));
      await tester.pumpAndSettle();
      expect(picked, 1);
      expect(k('phone-more-menu'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('4. pads | grid is remembered for melody and bass, and kept when the app starts again', (tester) async {
      expect(prefs.editSurface.value, 'pads', reason: 'a new install');
      await openOn(tester, song(id: 'a'));
      expect(find.byType(NotePads), findsOneWidget);
      expect(segmentOn(tester, 'phone-surface-pads'), isTrue);
      await tester.tap(k('phone-surface-grid'));
      await tester.pumpAndSettle();
      expect(find.byType(StepGrid), findsOneWidget);
      expect(find.byType(NotePads), findsNothing);
      expect(prefs.editSurface.value, 'grid', reason: 'the saved value the desktop uses');
      expect(k('phone-pad-mode-single'), findsNothing, reason: 'the pads\' buttons go with the pads');
      expect(k('phone-pad-octave-value'), findsNothing);
      // the bass follows
      await phoneEditTrack(tester, 'bass');
      expect(find.byType(StepGrid), findsOneWidget);
      // another song, opened later
      await openOn(tester, song(id: 'b'));
      expect(find.byType(StepGrid), findsOneWidget);
      // and back to the pads
      await tester.tap(k('phone-surface-pads'));
      await tester.pumpAndSettle();
      expect(prefs.editSurface.value, 'pads');
      await openOn(tester, song(id: 'c'), track: 'bass');
      expect(find.byType(NotePads), findsOneWidget);
    });

    testWidgets('a drum track keeps its row: pads | grid, hum, its own "more"', (tester) async {
      await openOn(tester, song(), track: 'drums');
      expect(k('phone-surface-pads'), findsOneWidget);
      expect(find.text('허밍'), findsOneWidget);
      // (ui-022 part 2: the kit and the MIDI import are in its "more")
      expect(k('phone-tool-more'), findsOneWidget);
      expect(k('phone-pad-mode-single'), findsNothing);
      expect(k('phone-pad-octave-value'), findsNothing);
      // its own side: a pitched track's choice does not move it
      await phoneEditTrack(tester, 'melody');
      await tester.tap(k('phone-surface-grid'));
      await tester.pumpAndSettle();
      await phoneEditTrack(tester, 'drums');
      expect(segmentOn(tester, 'phone-surface-pads'), isTrue);
    });

    for (final (name, size, locale, long, insets) in const [
      ('844', kPhone, 'ko', false, EdgeInsets.zero),
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('22. the pads and their row fit: $name', (tester) async {
        await openOn(tester, song(id: 'fit-$name'), size: size, locale: locale, long: long, insets: insets);
        expect(find.byType(NotePads), findsOneWidget);
        expect(h.overflows, isEmpty);
        // "hum" and "more" stay on the screen whatever the row holds
        final width = size.width - insets.right;
        expect(tester.getRect(k('phone-hum')).right, lessThanOrEqualTo(width));
        expect(tester.getRect(k('phone-tool-more')).right, lessThanOrEqualTo(width));
        expect(tester.getSize(k('phone-tool-more')).width, greaterThanOrEqualTo(44));
        // the menu fits the screen too
        await tester.tap(k('phone-tool-more'));
        await tester.pumpAndSettle();
        final menu = tester.getRect(k('phone-more-menu'));
        expect(menu.top, greaterThanOrEqualTo(0));
        expect(menu.bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(menu.right, lessThanOrEqualTo(width));
        expect(h.overflows, isEmpty);
        Navigator.of(tester.element(k('phone-more-menu'))).pop();
        await tester.pumpAndSettle();
      });
    }
  });

  // ── the grid ──────────────────────────────────────────────────────
  PitchNote note(int midi, int step, {int dur = 2, int velocity = 100}) =>
      PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: velocity);

  /// [s] with [notes] on its melody track.
  Song withMelody(Song s, List<PitchNote> notes) {
    s.sections.first.tracks['melody'] = TrackData(notes: notes);
    return s;
  }

  /// Opens [s] on the melody track's grid.
  Future<void> openGrid(
    WidgetTester tester,
    Song s, {
    String track = 'melody',
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    prefs.editSurface.value = 'grid';
    await openOn(tester, s, track: track, size: size, locale: locale, long: long, insets: insets);
    expect(find.byType(StepGrid), findsOneWidget);
  }

  PitchGridSurface roll(WidgetTester tester) => tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));
  List<int> rows(WidgetTester tester) => [for (final r in roll(tester).ladder) r.midi];

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(k('phone-tool-more'));
    await tester.pumpAndSettle();
    expect(k('phone-more-menu'), findsOneWidget);
  }

  Future<void> closeMore(WidgetTester tester) async {
    Navigator.of(tester.element(k('phone-more-menu'))).pop();
    await tester.pumpAndSettle();
  }

  group('B. the grid\'s frame', () {
    testWidgets('5. 844 x 390: rows of 35, a ruler of 16, a key column of 56, eight whole rows', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0), note(72, 4)]));
      final look = roll(tester).look!;
      expect(look.rowHeight, 35);
      expect(tester.getSize(k('pitch-grid-ruler')).height, 16);
      final keys = tester.getRect(k('pitch-grid-keys'));
      final lane = tester.getRect(k('pitch-grid-lane'));
      expect(keys.width, 52);
      expect(lane.left - keys.left, 56, reason: 'the keys and the gap before the lane');
      final viewport = tester.getSize(k('pitch-grid-viewport'));
      expect(viewport.height / 35, greaterThanOrEqualTo(8), reason: 'eight whole rows are on the screen');
      // (390 - the top bar 44 - the tool row 40 - the ruler 16, less the
      // panel's own edge)
      expect(viewport.height, inInclusiveRange(280, 290));
      // nothing of the old frame: no pad-range rail, no zoom buttons in the corner
      expect(find.byIcon(Icons.drag_indicator), findsNothing);
      expect(k('grid-zoom-in'), findsNothing);
      expect(k('grid-zoom-out'), findsNothing);
      expect(roll(tester).pianoKeys, isTrue, reason: 'the desktop\'s piano keys');
      expect(h.overflows, isEmpty);
    });

    testWidgets('5. a phone with a home bar: no overflow, the rows are cut at the bottom', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0)]), insets: kPhoneInsets);
      final viewport = tester.getSize(k('pitch-grid-viewport'));
      expect(viewport.height / 35, inInclusiveRange(7, 8));
      expect(h.overflows, isEmpty);
    });

    testWidgets('6. in-key rows only (the desktop\'s saved value): seven rows an octave, and the rows that hold notes', (tester) async {
      const aMinor = {9, 11, 0, 2, 4, 5, 7};
      // C#4 (61) is not in A minor
      await openGrid(tester, withMelody(song(), [note(69, 0), note(61, 4)]));
      expect(prefs.gridInKeyOnly.value, isTrue, reason: 'the default');
      final shown = rows(tester);
      expect(shown.where((m) => !aMinor.contains(m % 12)), [61], reason: 'only the row that holds a note');
      expect(shown.where((m) => m >= 72 && m < 84), hasLength(7));
      expect(roll(tester).keyHighlight!.root, 9, reason: 'the tonic row is tinted');

      // off: every row
      await openMore(tester);
      expect(find.text('키 안의 음만 보기'), findsOneWidget);
      expect(tester.widget<Switch>(k('phone-more-in-key-switch')).value, isTrue);
      await tester.tap(k('phone-more-in-key'));
      await tester.pumpAndSettle();
      expect(prefs.gridInKeyOnly.value, isFalse);
      expect(tester.widget<Switch>(k('phone-more-in-key-switch')).value, isFalse);
      expect(k('phone-more-menu'), findsOneWidget, reason: 'a switch keeps the menu open');
      await closeMore(tester);
      expect(rows(tester), hasLength(128));
      expect(rows(tester).where((m) => m >= 60 && m < 72), hasLength(12));
      expect(roll(tester).pianoKeys, isTrue);
      expect(h.overflows, isEmpty);

      // on again
      await openMore(tester);
      await tester.tap(k('phone-more-in-key'));
      await tester.pumpAndSettle();
      await closeMore(tester);
      expect(prefs.gridInKeyOnly.value, isTrue);
      expect(rows(tester).where((m) => m >= 60 && m < 72), hasLength(8), reason: 'seven of the key and C#');
    });

    testWidgets('6. a song without a key (chromatic): every row, the switch is off limits', (tester) async {
      final s = Song.fromJson({...song().toJson(), 'scale': 'chromatic'});
      await openGrid(tester, withMelody(s, [note(69, 0)]));
      expect(rows(tester), hasLength(128));
      await openMore(tester);
      await tester.tap(k('phone-more-in-key'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(prefs.gridInKeyOnly.value, isTrue, reason: 'nothing changed');
      await closeMore(tester);
    });

    testWidgets('7. rows larger / smaller: 28, 35, 44, saved', (tester) async {
      await openGrid(tester, withMelody(song(id: 'rows-a'), [note(69, 0)]));
      await openMore(tester);
      expect(find.text('줄 크게 · 작게'), findsOneWidget);
      await tester.tap(k('phone-more-rows-plus'));
      await tester.pumpAndSettle();
      expect(prefs.phoneGridRow.value, 44);
      expect(roll(tester).look!.rowHeight, 44);
      await tester.tap(k('phone-more-rows-plus'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(prefs.phoneGridRow.value, 44, reason: 'the largest');
      await tester.tap(k('phone-more-rows-minus'));
      await tester.pumpAndSettle();
      expect(prefs.phoneGridRow.value, 35);
      await tester.tap(k('phone-more-rows-minus'));
      await tester.pumpAndSettle();
      expect(prefs.phoneGridRow.value, 28);
      await tester.tap(k('phone-more-rows-minus'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(prefs.phoneGridRow.value, 28, reason: 'the smallest');
      await closeMore(tester);
      expect(roll(tester).look!.rowHeight, 28);
      expect(h.overflows, isEmpty);
      // another song, later: the same rows
      prefs.editSurface.value = 'grid';
      await openOn(tester, withMelody(song(id: 'rows-b'), [note(69, 0)]));
      expect(roll(tester).look!.rowHeight, 28);
    });

    testWidgets('"more" zooms the grid sideways', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0)]));
      expect(k('grid-hscroll'), findsNothing, reason: 'the whole section is in view');
      await openMore(tester);
      expect(find.text('좌우 확대 · 축소'), findsOneWidget);
      await tester.tap(k('phone-more-zoom-plus'));
      await tester.pumpAndSettle();
      await closeMore(tester);
      expect(k('grid-hscroll'), findsOneWidget, reason: 'zoomed in: the sideways scroll bar');
      await openMore(tester);
      await tester.tap(k('phone-more-zoom-minus'));
      await tester.pumpAndSettle();
      await closeMore(tester);
      expect(k('grid-hscroll'), findsNothing);
    });

    testWidgets('the grid\'s "more" has no pad range; the pads\' has no grid rows', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0)]));
      await openMore(tester);
      expect(k('phone-more-range'), findsNothing);
      expect(k('phone-more-rows'), findsOneWidget);
      expect(k('phone-more-instrument'), findsOneWidget);
      expect(k('phone-more-midi'), findsOneWidget);
      await closeMore(tester);
      await tester.tap(k('phone-surface-pads'));
      await tester.pumpAndSettle();
      await openMore(tester);
      expect(k('phone-more-range'), findsOneWidget);
      expect(k('phone-more-rows'), findsNothing);
      expect(k('phone-more-in-key'), findsNothing);
      await closeMore(tester);
    });

    testWidgets('the bass track has the same grid', (tester) async {
      final s = song();
      s.sections.first.tracks['bass'] = TrackData(notes: [note(45, 0)]);
      await openGrid(tester, s, track: 'bass');
      expect(roll(tester).look!.rowHeight, 35);
      expect(rows(tester).where((m) => m >= 36 && m < 48), hasLength(7));
    });
  });

  // ── the tools ─────────────────────────────────────────────────────
  /// The melody's notes as (midi, step, length) in step order.
  List<(int, int, int)> melody(WidgetTester tester) {
    final notes = [...h.editor(tester).debugSections.first.tracks['melody']!.pitchNotes]
      ..sort((a, b) => a.step != b.step ? a.step.compareTo(b.step) : a.midi.compareTo(b.midi));
    return [for (final n in notes) (n.midi, n.step, n.dur)];
  }

  Set<int> picked(WidgetTester tester) => {for (final n in roll(tester).selected) n.midi};

  /// The point of [step] (a fraction is inside the cell) on [midi]'s row.
  Offset at(WidgetTester tester, double step, int midi) {
    final lane = tester.getRect(k('pitch-grid-lane'));
    final highToLow = rows(tester).reversed.toList();
    final row = highToLow.indexOf(midi);
    expect(row, isNot(-1), reason: 'the row of $midi is in the roll');
    return Offset(
      lane.left + step * lane.width / roll(tester).steps,
      lane.top + (row + .5) * roll(tester).look!.rowHeight,
    );
  }

  double stepWidth(WidgetTester tester) => tester.getRect(k('pitch-grid-lane')).width / roll(tester).steps;

  Future<void> tapAt(WidgetTester tester, double step, int midi) async {
    await tester.tapAt(at(tester, step, midi));
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset by) async {
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 30));
    for (var i = 1; i <= 4; i++) {
      await g.moveBy(by / 4);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 500)); // (a flick glides on a little)
  }

  Future<void> tool(WidgetTester tester, String name) async {
    await tester.tap(k('phone-tool-$name'));
    await tester.pump();
  }

  Future<void> undo(WidgetTester tester) async {
    await tester.tap(k('phone-undo'));
    await tester.pump();
  }

  /// A4 for a beat, C5 for a beat, E5 for half a beat (two bars: a step is
  /// about 24 px on an 844 px screen).
  List<PitchNote> three() => [note(69, 0, dur: 4), note(72, 8, dur: 4), note(76, 16, dur: 2)];

  group('C. the tools', () {
    testWidgets('the tool row of the grid: add | pick | erase with names on a long press, single | chord', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      for (final (name, tip) in [('add', '넣기'), ('pick', '고르기'), ('erase', '지우기')]) {
        expect(find.descendant(of: find.byTooltip(tip), matching: k('phone-tool-$name')), findsOneWidget);
        expect(tester.getSize(k('phone-tool-$name')).height, 40);
      }
      expect(segmentOn(tester, 'phone-tool-add'), isTrue, reason: 'the add tool first');
      expect(find.text('한 음'), findsOneWidget);
      expect(find.text('코드'), findsOneWidget);
      expect(find.text('파워'), findsNothing, reason: 'the pads\' only');
      // single | chord belongs to the add tool
      await tool(tester, 'pick');
      expect(segmentOn(tester, 'phone-tool-pick'), isTrue);
      await tester.tap(k('phone-add-chord'), warnIfMissed: false);
      await tester.pump();
      expect(segmentOn(tester, 'phone-add-chord'), isFalse, reason: 'off limits outside the add tool');
      await tool(tester, 'add');
      await tester.tap(k('phone-add-chord'));
      await tester.pump();
      expect(segmentOn(tester, 'phone-add-chord'), isTrue);
      // the tool stays when the track changes
      await tool(tester, 'erase');
      await phoneEditTrack(tester, 'bass');
      expect(segmentOn(tester, 'phone-tool-erase'), isTrue);
      expect(h.overflows, isEmpty);
    });

    testWidgets('8. add: a tap puts in a one-step note that is not picked; a drag moves the roll and adds nothing', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      midi.notes.clear();
      await tapAt(tester, 12.5, 71);
      expect(melody(tester), contains((71, 12, 1)));
      expect(melody(tester), hasLength(4));
      expect(picked(tester), isEmpty, reason: 'the new note is not picked');
      expect(midi.notes, [71], reason: 'it sounds once');
      // a drag of more than 8 px: the roll moves, nothing is added
      final before = melody(tester);
      final top = tester.getRect(k('pitch-grid-lane')).top;
      await drag(tester, at(tester, 20.5, 71), const Offset(0, -60));
      expect(melody(tester), before);
      expect(tester.getRect(k('pitch-grid-lane')).top, lessThan(top), reason: 'the rows moved up');
      // less than 8 px is still a tap
      await drag(tester, at(tester, 24.5, 71), const Offset(3, 2));
      expect(melody(tester), contains((71, 24, 1)));
    });

    testWidgets('8. add: with a note picked, one tap on empty space still adds (and lets the pick go)', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 1.5, 69);
      expect(picked(tester), {69}, reason: 'a tap on a note picks it');
      expect(melody(tester), hasLength(3));
      await tapAt(tester, 12.5, 71);
      expect(melody(tester), contains((71, 12, 1)), reason: 'added by the first tap');
      expect(picked(tester), isEmpty);
    });

    testWidgets('9. add: the right end of a note that is not picked changes its length; its middle moves it', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      final w = stepWidth(tester);
      expect(w, greaterThan(20), reason: 'a step is wide enough to have a handle');
      // 6 px inside the end of A4 (steps 0..4)
      await drag(tester, at(tester, 4, 69) - const Offset(6, 0), Offset(w * 2, 0));
      expect(melody(tester), contains((69, 0, 6)), reason: 'two steps longer');
      // its middle: moved by two steps, the length kept
      await drag(tester, at(tester, 2, 69), Offset(w * 2, 0));
      expect(melody(tester), contains((69, 2, 6)));
      // a one-step note: the last part is the handle, the first part moves it
      await tapAt(tester, 18.5, 71);
      expect(melody(tester), contains((71, 18, 1)));
      await drag(tester, at(tester, 18, 71) + const Offset(4, 0), Offset(-w * 2, 0));
      expect(melody(tester), contains((71, 16, 1)), reason: 'the front half moves it');
      await drag(tester, at(tester, 17, 71) - const Offset(3, 0), Offset(w * 2, 0));
      expect(melody(tester), contains((71, 16, 3)), reason: 'the back half is the handle');
    });

    testWidgets('9. add: a note shorter than 20 px only moves', (tester) async {
      // 16 bars: a step is about 3 px, a four-step note about 12 px
      final s = song();
      s.sections.first.bars = 16;
      await openGrid(tester, withMelody(s, [note(69, 8, dur: 4)]));
      final w = stepWidth(tester);
      expect(w * 4, lessThan(20));
      await drag(tester, at(tester, 12, 69) - const Offset(2, 0), Offset(w * 8, 0));
      expect(melody(tester), [(69, 16, 4)], reason: 'moved from its end, not made longer');
    });

    testWidgets('10. pick: a tap adds a note to the pick or takes it out; an area; a tap on empty space lets go', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tool(tester, 'pick');
      await tapAt(tester, 1.5, 69);
      expect(picked(tester), {69});
      await tapAt(tester, 9.5, 72);
      expect(picked(tester), {69, 72}, reason: 'added');
      await tapAt(tester, 1.5, 69);
      expect(picked(tester), {72}, reason: 'a second tap takes it out');
      expect(melody(tester), hasLength(3), reason: 'nothing was added or moved');
      // empty space: nothing picked, nothing added
      await tapAt(tester, 20.5, 71);
      expect(picked(tester), isEmpty);
      expect(melody(tester), hasLength(3));
      // an area over C5 and E5 (not A4)
      final from = at(tester, 7, 77) - const Offset(0, 10);
      await drag(tester, from, at(tester, 19, 71) - from);
      expect(picked(tester), {72, 76});
      // an area adds to what is picked
      final from2 = at(tester, .2, 71);
      await drag(tester, from2, at(tester, 3, 67) - from2);
      expect(picked(tester), {69, 72, 76});
      expect(melody(tester), hasLength(3));
    });

    testWidgets('10. pick: dragging a picked note moves everything picked; the end of one changes their length', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tool(tester, 'pick');
      await tapAt(tester, 1.5, 69);
      await tapAt(tester, 9.5, 72);
      final w = stepWidth(tester);
      await drag(tester, at(tester, 9.5, 72), Offset(w * 2, 0));
      expect(melody(tester), [(69, 2, 4), (72, 10, 4), (76, 16, 2)]);
      expect(picked(tester), {69, 72}, reason: 'still picked after the move');
      await undo(tester);
      expect(melody(tester), [(69, 0, 4), (72, 8, 4), (76, 16, 2)], reason: 'one undo');
    });

    testWidgets('11. erase: a tap takes the whole note away; undo brings it back; empty space does nothing', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tool(tester, 'erase');
      // the third step of the four-step A4: the whole note goes, not a cell
      await tapAt(tester, 2.5, 69);
      expect(melody(tester), [(72, 8, 4), (76, 16, 2)]);
      await undo(tester);
      expect(melody(tester), [(69, 0, 4), (72, 8, 4), (76, 16, 2)]);
      await tapAt(tester, 20.5, 71);
      expect(melody(tester), hasLength(3), reason: 'nothing on empty space');
      // a drag that starts on a note moves the roll; the note stays
      final top = tester.getRect(k('pitch-grid-lane')).top;
      await drag(tester, at(tester, 9.5, 72), const Offset(0, -60));
      expect(melody(tester), hasLength(3));
      expect(tester.getRect(k('pitch-grid-lane')).top, lessThan(top));
      expect(picked(tester), isEmpty);
    });

    testWidgets('11. erase lets go of what was picked', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 1.5, 69);
      expect(picked(tester), {69});
      await tool(tester, 'erase');
      expect(picked(tester), isEmpty);
      expect(melody(tester), hasLength(3));
    });

    testWidgets('18. chord: three notes at once, picked; one undo takes them away', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tester.tap(k('phone-add-chord'));
      await tester.pump();
      midi.notes.clear();
      await tapAt(tester, 24.5, 69);
      final added = melody(tester).where((n) => n.$2 == 24).toList();
      expect(added, hasLength(3), reason: 'the key\'s triad on A');
      expect([for (final n in added) n.$1], [69, 72, 76]);
      expect(midi.notes.toSet(), {69, 72, 76});
      expect(picked(tester), {69, 72, 76}, reason: 'a chord that was put in is picked');
      await undo(tester);
      expect(melody(tester), [(69, 0, 4), (72, 8, 4), (76, 16, 2)]);
      // a long press on "chord": its kind. (The window is the one there
      // was; with the wide test font it does not fit a landscape phone.
      // Its frame is PWO-10 D's.)
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.toString().contains('chord_type_sheet.dart')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);
      await tester.longPress(k('phone-add-chord'));
      await tester.pumpAndSettle();
      expect(find.text('코드 종류'), findsWidgets);
      FlutterError.onError = onError;
    });

    testWidgets('the tools are the phone\'s: PhoneGridTools has add, pick, erase', (tester) async {
      expect(PhoneGridTool.values, hasLength(3));
    });
  });

  // ── two fingers ───────────────────────────────────────────────────
  group('C. two fingers', () {
    /// Two fingers down at [a] and [b], moved by [da] and [db], then lifted
    /// one after the other.
    Future<void> twoFingers(WidgetTester tester, Offset a, Offset b, Offset da, Offset db) async {
      final g1 = await tester.startGesture(a, pointer: 11);
      await tester.pump(const Duration(milliseconds: 30));
      final g2 = await tester.startGesture(b, pointer: 12);
      await tester.pump(const Duration(milliseconds: 30));
      for (var i = 0; i < 5; i++) {
        await g1.moveBy(da / 5);
        await g2.moveBy(db / 5);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await g1.up();
      await tester.pump(const Duration(milliseconds: 30));
      // the finger that is left moves on and lifts: nothing more happens
      await g2.moveBy(const Offset(20, 10));
      await tester.pump(const Duration(milliseconds: 30));
      await g2.up();
      await tester.pump(const Duration(milliseconds: 500));
    }

    for (final name in const ['add', 'pick', 'erase']) {
      testWidgets('12. $name: spreading two fingers zooms sideways; nothing is added, picked or taken away', (tester) async {
        await openGrid(tester, withMelody(song(), three()));
        await tool(tester, name);
        final before = melody(tester);
        expect(k('grid-hscroll'), findsNothing);
        // the first finger lands on a note, the second on empty space
        final a = at(tester, 9.5, 72), b = at(tester, 14.5, 71);
        await twoFingers(tester, a, b, const Offset(-60, 0), const Offset(80, 0));
        expect(k('grid-hscroll'), findsOneWidget, reason: 'zoomed in');
        expect(melody(tester), before);
        expect(picked(tester), isEmpty);
        // squeezing zooms out again
        final c = at(tester, 4, 71), d = at(tester, 28, 71);
        await twoFingers(tester, c, d, const Offset(150, 0), const Offset(-150, 0));
        expect(k('grid-hscroll'), findsNothing, reason: 'the whole section again');
        expect(melody(tester), before);
        expect(picked(tester), isEmpty);
      });

      testWidgets('12. $name: two fingers moved together move the roll and do not zoom', (tester) async {
        await openGrid(tester, withMelody(song(), three()));
        await tool(tester, name);
        final before = melody(tester);
        final top = tester.getRect(k('pitch-grid-lane')).top;
        final a = at(tester, 9.5, 72), b = at(tester, 14.5, 71);
        await twoFingers(tester, a, b, const Offset(0, -70), const Offset(0, -70));
        expect(tester.getRect(k('pitch-grid-lane')).top, lessThan(top), reason: 'the rows moved up');
        expect(k('grid-hscroll'), findsNothing, reason: 'no zoom');
        expect(melody(tester), before);
        expect(picked(tester), isEmpty);
      });
    }

    testWidgets('12. a second finger undoes what the first had picked', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 1.5, 69);
      expect(picked(tester), {69});
      // the first finger presses another note (which would pick it alone)
      await twoFingers(tester, at(tester, 9.5, 72), at(tester, 20.5, 71), const Offset(0, -30), const Offset(0, -30));
      expect(picked(tester), {69}, reason: 'as it was before the press');
      expect(melody(tester), hasLength(3));
    });
  });

  // ── the row for the picked notes ──────────────────────────────────
  /// Velocities of the melody's notes by pitch.
  Map<int, int?> velocities(WidgetTester tester) => {
    for (final n in h.editor(tester).debugSections.first.tracks['melody']!.pitchNotes) n.midi: n.velocity,
  };

  group('D. the row for the picked notes', () {
    testWidgets('13. the row comes up and goes; the roll keeps its size and the notes their place', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      expect(k('phone-selection-row'), findsNothing);
      final lane = tester.getRect(k('pitch-grid-lane'));
      final viewport = tester.getRect(k('pitch-grid-viewport'));
      await tapAt(tester, 9.5, 72);
      await tester.pump(const Duration(milliseconds: 100));
      expect(k('phone-selection-row'), findsOneWidget);
      final row = tester.getRect(k('phone-selection-row'));
      expect(row.height, 52);
      expect(row.bottom, viewport.bottom, reason: 'over the roll\'s last 52 px');
      expect(tester.widget<Text>(k('phone-sel-count')).data, '음 1개');
      expect(tester.getRect(k('pitch-grid-viewport')), viewport, reason: 'the roll is not resized');
      expect(tester.getRect(k('pitch-grid-lane')), lane, reason: 'no note moved');
      // nothing of the strip and the panel there were
      expect(k('phone-note-panel'), findsNothing);
      expect(k('phone-selection-count'), findsNothing);
      expect(k('phone-more-idle'), findsNothing);
      // the tool row's "more" is still there
      expect(k('phone-tool-more'), findsOneWidget);
      await tapAt(tester, 20.5, 76);
      expect(k('phone-selection-row'), findsNothing, reason: 'nothing picked: the row is gone');
      expect(tester.getRect(k('pitch-grid-lane')), lane);
      expect(h.overflows, isEmpty);
    });

    testWidgets('13. a note in the last rows on the screen comes up above the row when it is picked', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      // the row of the lowest note on the screen: E4 or F4 (eight rows from E5)
      final viewport = tester.getRect(k('pitch-grid-viewport'));
      final highToLow = rows(tester).reversed.toList();
      int rowAtBottom() {
        final lane = tester.getRect(k('pitch-grid-lane'));
        // (the row 20 px above the roll's bottom: its middle is on the
        // screen, and it is in the 52 px the row will cover)
        return ((viewport.bottom - 20 - lane.top) / 35).floor();
      }

      final low = highToLow[rowAtBottom()];
      await tapAt(tester, 20.5, low); // a note in that row (not picked)
      expect(melody(tester), contains((low, 20, 1)));
      expect(k('phone-selection-row'), findsNothing);
      final before = tester.getRect(k('pitch-grid-lane')).top;
      await tapAt(tester, 20.5, low); // picked: it would be under the row
      await tester.pump(const Duration(milliseconds: 100));
      final row = tester.getRect(k('phone-selection-row'));
      final lane = tester.getRect(k('pitch-grid-lane'));
      final noteBottom = lane.top + (highToLow.indexOf(low) + 1) * 35;
      expect(noteBottom, lessThanOrEqualTo(row.top + .5), reason: 'clear of the row');
      expect(before - lane.top, inInclusiveRange(1, 52 + 35), reason: 'moved up by as little as it takes');
    });

    testWidgets('14. the velocity slider: the average; every picked note by the same amount; one undo', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0, dur: 4, velocity: 60), note(72, 8, dur: 4, velocity: 100), note(76, 16, velocity: 90)]));
      await tool(tester, 'pick');
      await tapAt(tester, 1.5, 69);
      await tapAt(tester, 9.5, 72);
      expect(tester.widget<Text>(k('phone-sel-count')).data, '음 2개');
      expect(find.text('강약'), findsOneWidget);
      expect(find.text('세기'), findsNothing);
      String shown() => tester.widget<Text>(k('phone-sel-velocity-value')).data!;
      Slider slider() => tester.widget<Slider>(k('phone-sel-velocity'));
      expect(shown(), '80');
      slider().onChangeStart!(80);
      slider().onChanged!(90);
      await tester.pump();
      slider().onChanged!(100);
      await tester.pump();
      expect(shown(), '100');
      slider().onChangeEnd!(100);
      await tester.pump();
      expect(velocities(tester), {69: 80, 72: 120, 76: 90});
      // on to the end: 127 is where a note stops
      slider().onChangeStart!(100);
      slider().onChanged!(127);
      await tester.pump();
      slider().onChangeEnd!(127);
      await tester.pump();
      expect(velocities(tester), {69: 107, 72: 127, 76: 90});
      // each drag was one step
      await undo(tester);
      expect(velocities(tester), {69: 80, 72: 120, 76: 90});
      await undo(tester);
      expect(velocities(tester), {69: 60, 72: 100, 76: 90});
    });

    testWidgets('15. quantize, add a chord, arpeggio: a tap does it (one undo); a long press opens the window with the desktop\'s name', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 9.5, 72);
      final before = melody(tester);
      // add a chord under the picked C5
      await tester.tap(k('phone-sel-chord'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(melody(tester).length, greaterThan(before.length), reason: 'the chord\'s notes came in');
      await undo(tester);
      expect(melody(tester), before);
      // the window of "fix timing"
      await tapAt(tester, 9.5, 72);
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        // (the window there was; with the wide test font it does not fit a
        // landscape phone: PWO-10 D)
        if (!d.toString().contains('note_tool_sheets.dart')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);
      await tester.longPress(k('phone-sel-quantize'));
      await tester.pumpAndSettle();
      expect(find.text('박자 맞추기'), findsWidgets);
      expect(find.text('퀀타이즈'), findsNothing);
      FlutterError.onError = onError;
    });

    testWidgets('16. copy, then "more" › paste puts the notes in; delete takes the picked notes away', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await openMore(tester);
      expect(tester.widget<InkWell>(k('phone-more-paste')).onTap, isNull, reason: 'nothing copied yet');
      await closeMore(tester);
      await tapAt(tester, 1.5, 69);
      await tester.tap(k('phone-sel-copy'));
      await tester.pump();
      expect(melody(tester), hasLength(3));
      await openMore(tester);
      await tester.tap(k('phone-more-paste'));
      await tester.pumpAndSettle();
      expect(k('phone-more-menu'), findsNothing);
      expect(melody(tester), hasLength(4), reason: 'pasted');
      expect(melody(tester).where((n) => n.$1 == 69), hasLength(2));
      await undo(tester);
      expect(melody(tester), hasLength(3));
      // delete
      await tapAt(tester, 9.5, 72);
      await tester.tap(k('phone-sel-delete'));
      await tester.pump();
      expect(melody(tester), [(69, 0, 4), (76, 16, 2)]);
      expect(k('phone-selection-row'), findsNothing);
    });

    testWidgets('17. the row\'s "more": what the strip and the panel had (duplicate, octave, length, pitch, mute)', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 9.5, 72);
      await tester.tap(k('phone-sel-more'));
      await tester.pumpAndSettle();
      expect(k('phone-more-sheet'), findsOneWidget);
      for (final key in ['phone-duplicate', 'phone-octave-down', 'phone-octave-up', 'phone-pitch-down', 'phone-pitch-up', 'phone-length-down', 'phone-length-up', 'note-mute', 'note-lock']) {
        expect(k(key), findsOneWidget, reason: key);
      }
      expect(k('phone-palm'), findsNothing, reason: 'a guitar track\'s');
      expect(find.textContaining('확률'), findsNothing);
      await tester.tap(k('phone-octave-down'));
      await tester.pumpAndSettle();
      expect(melody(tester), contains((60, 8, 4)));
      await tester.tap(k('phone-length-up'));
      await tester.pumpAndSettle();
      expect(melody(tester), contains((60, 8, 5)));
      Navigator.of(tester.element(k('phone-more-sheet'))).pop();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('phone-sel-count')).data, '음 1개', reason: 'still picked');
    });

    testWidgets('a locked (hummed) note: "unlock" is on the row', (tester) async {
      await openGrid(tester, withMelody(song(), [note(69, 0, dur: 4).copyWith(locked: true)]));
      await tapAt(tester, 1.5, 69);
      expect(k('phone-sel-unlock'), findsOneWidget);
      expect(tester.widget<Slider>(k('phone-sel-velocity')).onChanged, isNull);
      await tester.tap(k('phone-sel-unlock'));
      await tester.pump();
      expect(k('phone-sel-unlock'), findsNothing);
      expect(tester.widget<Slider>(k('phone-sel-velocity')).onChanged, isNotNull);
    });

    for (final (name, size, locale, long, insets) in const [
      ('844', kPhone, 'ko', false, EdgeInsets.zero),
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('22. the grid, its row and its "more" fit: $name', (tester) async {
        await openGrid(tester, withMelody(song(id: 'fit-grid-$name'), three()), size: size, locale: locale, long: long, insets: insets);
        expect(h.overflows, isEmpty);
        final right = size.width - insets.right, bottom = size.height - insets.bottom;
        expect(tester.getRect(k('phone-tool-more')).right, lessThanOrEqualTo(right));
        await tapAt(tester, 9.5, 72);
        final row = tester.getRect(k('phone-selection-row'));
        expect(row.bottom, lessThanOrEqualTo(bottom + .5), reason: 'above the home bar');
        expect(row.left, greaterThanOrEqualTo(insets.left));
        expect(row.right, lessThanOrEqualTo(right + .5));
        expect(tester.getSize(k('phone-sel-velocity')).width, greaterThanOrEqualTo(96));
        expect(h.overflows, isEmpty);
        await openMore(tester);
        final menu = tester.getRect(k('phone-more-menu'));
        expect(menu.top, greaterThanOrEqualTo(0));
        expect(menu.bottom, lessThanOrEqualTo(bottom));
        expect(menu.right, lessThanOrEqualTo(right));
        expect(h.overflows, isEmpty);
        await closeMore(tester);
      });
    }
  });

  group('F. the grid\'s "more"', () {
    testWidgets('19. paste, select all, in-key rows, snap to key, row size, zoom, instrument, MIDI; "more" is there with notes picked', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 1.5, 69);
      expect(k('phone-selection-row'), findsOneWidget);
      expect(k('phone-tool-more'), findsOneWidget, reason: 'also with notes picked');
      await openMore(tester);
      final labels = [
        for (final id in ['paste', 'select-all', 'in-key', 'key-snap', 'rows', 'zoom', 'instrument', 'midi'])
          tester.widget<Text>(find.descendant(of: k('phone-more-$id'), matching: find.byType(Text)).first).data,
      ];
      expect(labels, ['붙여넣기', '전체 선택', '키 안의 음만 보기', '키에 맞춰 넣기', '줄 크게 · 작게', '좌우 확대 · 축소', '악기 바꾸기', 'MIDI 파일에서 가져오기']);
      for (final gone in ['스케일 맞춤', '코드 찍기', '격자에 맞춰 이동', '자유롭게 이동', '편집 도구']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      // select all
      await tester.tap(k('phone-more-select-all'));
      await tester.pumpAndSettle();
      expect(picked(tester), {69, 72, 76});
      expect(tester.widget<Text>(k('phone-sel-count')).data, '음 3개');
    });

    testWidgets('19. snap to key: a note put on a row outside the key goes to the nearest note of the key', (tester) async {
      prefs.gridInKeyOnly.value = false; // every row, so that a row outside the key can be pressed
      await openGrid(tester, withMelody(song(), three()));
      addTearDown(() => prefs.setScaleSnap(false));
      await openMore(tester);
      expect(tester.widget<Switch>(k('phone-more-key-snap-switch')).value, isFalse);
      await closeMore(tester);
      await tapAt(tester, 12.5, 73); // C#5: not in A minor
      expect(melody(tester), contains((73, 12, 1)), reason: 'off: where it was pressed');
      await undo(tester);
      await openMore(tester);
      await tester.tap(k('phone-more-key-snap'));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(k('phone-more-key-snap-switch')).value, isTrue);
      expect(prefs.scaleSnap.value, isTrue, reason: 'the saved value "scale snap" was');
      await closeMore(tester);
      await tapAt(tester, 12.5, 73);
      expect(melody(tester).where((n) => n.$2 == 12).single.$1, isIn([72, 74]), reason: 'the nearest note of the key');
    });
  });

  group('C. past the end of the section', () {
    testWidgets('20. a note moved past the end makes the section longer; undo takes that back', (tester) async {
      // two bars (32 steps); A4 from step 20 for eight steps
      await openGrid(tester, withMelody(song(), [note(69, 20, dur: 8)]));
      expect(h.editor(tester).debugSections.first.bars, 2);
      final w = stepWidth(tester);
      // by its front part, eleven steps to the right: it would end at 39
      await drag(tester, at(tester, 20.5, 69), Offset(w * 11, 0));
      expect(h.editor(tester).debugSections.first.bars, 4, reason: 'the next length that holds it');
      expect(melody(tester), [(69, 31, 8)]);
      expect(k('section-grew'), findsOneWidget, reason: 'the notice with "undo"');
      expect(find.text('섹션을 4마디로 늘렸어요'), findsOneWidget);
      await undo(tester);
      expect(h.editor(tester).debugSections.first.bars, 2);
      expect(melody(tester), [(69, 20, 8)]);
    });

    testWidgets('20. a new note never goes past the end: the last step is the last place', (tester) async {
      await openGrid(tester, withMelody(song(), three()));
      await tapAt(tester, 31.5, 71);
      expect(melody(tester), contains((71, 31, 1)));
      expect(h.editor(tester).debugSections.first.bars, 2);
    });
  });

  group('G. the words', () {
    /// Every text on the screen (the routes on top too).
    String words(WidgetTester tester) => [
      for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '',
    ].join(' | ');

    const old = ['퀀타이즈', '펼치기', '코드 깔기', '세기', '허밍 to MIDI', '피아노롤', '스케일 맞춤', '코드 찍기'];

    testWidgets('21. none of the old words on the pads, the grid, the row, the menus and the windows', (tester) async {
      await openOn(tester, song());
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'pads: $w');
      }
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'the pads\' more: $w');
      }
      Navigator.of(tester.element(k('phone-more-menu'))).pop();
      await tester.pumpAndSettle();

      await openGrid(tester, withMelody(song(id: 'words'), three()));
      await tapAt(tester, 9.5, 72);
      expect(words(tester), contains('박자 맞추기'));
      expect(words(tester), contains('화음 넣기'));
      expect(words(tester), contains('아르페지오'));
      expect(words(tester), contains('강약'));
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'the grid and its row: $w');
      }
      await openMore(tester);
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'the grid\'s more: $w');
      }
      await closeMore(tester);
      // the row's "more": the list there was, in the desktop's words
      await tester.tap(k('phone-sel-more'));
      await tester.pumpAndSettle();
      expect(words(tester), contains('박자 맞추기 1/16'));
      expect(words(tester), contains('화음 넣기 '));
      expect(words(tester), contains('강약 변화'));
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'the row\'s more: $w');
      }
      // the windows
      await tester.longPress(k('note-arpeggiate'));
      await tester.pumpAndSettle();
      expect(words(tester), contains('아르페지오'));
      for (final w in old) {
        expect(words(tester), isNot(contains(w)), reason: 'the arpeggio window: $w');
      }
    });

    testWidgets('21. English: the desktop\'s names', (tester) async {
      await openGrid(tester, withMelody(song(), three()), locale: 'en');
      await tapAt(tester, 9.5, 72);
      expect(tester.widget<Text>(k('phone-sel-count')).data, '1 note');
      await tester.tap(k('phone-sel-more'));
      await tester.pumpAndSettle();
      final all = words(tester);
      expect(all, contains('Fix timing 1/16'));
      expect(all, contains('Add chord '));
      expect(all, contains('Arpeggio'));
      for (final w in ['Quantize', 'Arpeggiate', 'Chord below', 'Hum to MIDI']) {
        expect(all, isNot(contains(w)), reason: w);
      }
    });
  });
}
