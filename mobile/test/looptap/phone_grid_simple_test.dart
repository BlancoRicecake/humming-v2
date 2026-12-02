// The phone's piano roll on its own (StepGrid with phoneSimple), with the add
// tool (the editor's tool row picks the tool: phone_note_entry_test.dart).
// - tap empty = add a note; tap a note = pick it;
// - picked notes: a row comes up over the roll's bottom (ui-021 D,
//   2026-12-03; before: a top strip and a panel on the right): how many,
//   quantize, add a chord, arpeggio, the velocity slider, copy, delete, more;
// - long-press + drag on empty space = area select (a chord column);
//   long-press a note = add it to the selection;
// - nothing floats over the roll when nothing is picked.
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/looptap/widgets/surfaces/velocity_lane.dart';

import '../support/offline_fonts.dart';

PitchNote _n(int midi, int step, {int dur = 2, int? velocity}) =>
    PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: velocity);

final _ladder = [
  for (var m = 48; m <= 84; m++)
    Rung(midi: m, name: '${kNoteNames[m % 12]}${m ~/ 12 - 1}', degree: m % 12, index: m, freq: midiToFreq(m)),
];

class _Host extends StatefulWidget {
  const _Host({super.key, required this.notes});
  final List<PitchNote> notes;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late List<PitchNote> notes = List.of(widget.notes);
  final placed = <(int, int, int)>[];
  int edits = 0;

  @override
  Widget build(BuildContext context) => StepGrid(
    ladder: _ladder,
    notes: notes,
    focusMidi: 60,
    onPlace: (rung, a, b) => setState(() {
      placed.add((rung.midi, a, b));
      notes = [...notes, _n(rung.midi, a, dur: b - a + 1)];
    }),
    onErase: (_, _) {},
    onEdit: (before, after) {
      edits++;
      setState(() => notes = after);
      return true;
    },
    playStep: 0,
    accent: Colors.lightGreen,
    steps: 16,
    bars: 1,
    phoneSimple: true,
  );
}

void main() {
  late GlobalKey<_HostState> host;

  Future<void> mount(WidgetTester tester, List<PitchNote> notes) async {
    useOfflineTestFonts();
    host = GlobalKey<_HostState>();
    await tester.binding.setSurfaceSize(const Size(390, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(localizationsDelegates: L10n.localizationsDelegates, supportedLocales: L10n.supportedLocales, home: Scaffold(body: _Host(key: host, notes: notes))),
    );
    await tester.pumpAndSettle();
  }

  /// Screen point of [step] on [midi]'s row.
  Future<Offset> at(WidgetTester tester, double step, int midi) async {
    final rows = _ladder.reversed.toList();
    final row = rows.indexWhere((r) => r.midi == midi);
    final scroll = tester.widget<SingleChildScrollView>(find.byKey(const ValueKey('pitch-grid-viewport'))).controller!;
    var lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    final vp = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
    final rowH = lane.height / rows.length;
    scroll.jumpTo(((row + .5) * rowH - vp.height / 2).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
    await tester.pump();
    lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    final v = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).view!.view;
    return Offset(lane.left + (step - v.start) / v.length * lane.width, lane.top + (row + .5) * rowH);
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  String count(WidgetTester tester) => tester.widget<Text>(key('phone-sel-count')).data!;

  testWidgets('nothing selected: no tool row, nothing over the roll, no lane; tap empty adds a note', (tester) async {
    await mount(tester, const []);
    expect(key('note-draw'), findsNothing);
    expect(key('note-select'), findsNothing);
    expect(key('grid-focus'), findsNothing);
    expect(key('phone-more-idle'), findsNothing, reason: '"more" is in the editor\'s tool row now');
    expect(key('phone-selection-row'), findsNothing);
    expect(find.byType(VelocityLane), findsNothing);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    expect(host.currentState!.placed, hasLength(1));
    expect(host.currentState!.placed.single.$1, 60);
    expect(key('phone-selection-row'), findsNothing, reason: 'a note that was put in is not picked');
  });

  // ui-021 C (2026-12-03): a tap on empty space always adds (before, with a
  // note picked the first tap only let the pick go)
  testWidgets('tap a note picks it and the row comes up; tap empty lets it go and adds a note', (tester) async {
    await mount(tester, [_n(60, 4)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    expect(key('phone-selection-row'), findsOneWidget);
    expect(count(tester), '1 note');
    expect(tester.getSize(key('phone-selection-row')).height, 52);
    expect(key('phone-note-panel'), findsNothing, reason: 'the panel on the right is gone');
    expect(key('phone-selection-count'), findsNothing, reason: 'and the strip on top');
    expect(find.byType(VelocityLane), findsNothing, reason: 'no lane on the phone');
    await tester.tapAt(await at(tester, 8.5, 67));
    await tester.pumpAndSettle();
    expect(key('phone-selection-row'), findsNothing);
    expect(host.currentState!.placed, [(67, 8, 8)], reason: 'one tap adds');
    expect(host.currentState!.notes, hasLength(2));
  });

  testWidgets('the row: delete; its "more": octave up and duplicate', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 8)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('phone-sel-more'));
    await tester.tap(key('phone-sel-more'));
    await tester.pumpAndSettle();
    expect(key('phone-more-sheet'), findsOneWidget);
    await tester.tap(key('phone-octave-up'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.map((n) => n.midi).toSet(), {72, 64});
    expect(key('phone-more-sheet'), findsOneWidget, reason: 'the sheet follows the grid');
    await tester.tap(key('phone-duplicate'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes, hasLength(3));
    Navigator.of(tester.element(key('phone-more-sheet'))).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('phone-sel-delete'));
    await tester.tap(key('phone-sel-delete'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes, hasLength(2));
    expect(key('phone-selection-row'), findsNothing);
  });

  testWidgets('drag a note moves it (no mode switch)', (tester) async {
    await mount(tester, [_n(60, 4)]);
    final from = await at(tester, 4.5, 60);
    final to = await at(tester, 8.5, 60);
    await tester.dragFrom(from, to - from);
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.single.step, 8);
  });

  testWidgets('long-press + drag on empty space selects a whole chord column', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 4), _n(67, 4), _n(72, 12)]);
    final a = await at(tester, 3.2, 70);
    final g = await tester.startGesture(a);
    await tester.pump(const Duration(milliseconds: 1100)); // held still 1 s
    final b = await at(tester, 6.8, 58);
    await g.moveTo(b);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(count(tester), '3 notes');
    expect(host.currentState!.placed, isEmpty, reason: 'the long press did not draw');
  });

  testWidgets('long-press a note adds it to the selection', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 8)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    final g = await tester.startGesture(await at(tester, 8.5, 64));
    await tester.pump(const Duration(milliseconds: 500));
    await g.up();
    await tester.pumpAndSettle();
    expect(count(tester), '2 notes');
  });

  // ui-021 D: the slider moves every picked note by the same amount (before:
  // the panel's slider set them all to one value)
  testWidgets('the velocity slider: the average, the same change for every picked note, one undo step', (tester) async {
    await mount(tester, [_n(60, 4, velocity: 100), _n(64, 4, velocity: 60), _n(72, 12, velocity: 90)]);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpAndSettle();
    final g = await tester.startGesture(await at(tester, 3.2, 66));
    await tester.pump(const Duration(milliseconds: 1100)); // hold, then select
    await g.moveTo(await at(tester, 6.8, 58));
    await g.up();
    await tester.pumpAndSettle();
    expect(count(tester), '2 notes');
    String shown() => tester.widget<Text>(key('phone-sel-velocity-value')).data!;
    expect(shown(), '80', reason: 'the average of 100 and 60');
    expect(find.text('Mixed'), findsNothing);
    final slider = tester.widget<Slider>(key('phone-sel-velocity'));
    expect(slider.value, 80);
    final edits = host.currentState!.edits;
    // by +20: both move by 20
    slider.onChangeStart!(80);
    slider.onChanged!(90);
    await tester.pump();
    expect(shown(), '90', reason: 'the number follows the finger');
    tester.widget<Slider>(key('phone-sel-velocity')).onChanged!(100);
    await tester.pump();
    tester.widget<Slider>(key('phone-sel-velocity')).onChangeEnd!(100);
    await tester.pumpAndSettle();
    var byMidi = {for (final n in host.currentState!.notes) n.midi: n};
    expect(byMidi[60]!.velocity, 120);
    expect(byMidi[64]!.velocity, 80);
    expect(byMidi[72]!.velocity, 90, reason: 'not picked');
    expect(host.currentState!.edits, edits + 1, reason: 'the whole drag is one edit');
    expect(shown(), '100', reason: 'the new average');
    // to the end: each stops at 127
    final s2 = tester.widget<Slider>(key('phone-sel-velocity'));
    s2.onChangeStart!(100);
    s2.onChanged!(127);
    await tester.pump();
    tester.widget<Slider>(key('phone-sel-velocity')).onChangeEnd!(127);
    await tester.pumpAndSettle();
    byMidi = {for (final n in host.currentState!.notes) n.midi: n};
    expect(byMidi[60]!.velocity, 127, reason: '120 + 27, stopped at 127');
    expect(byMidi[64]!.velocity, 107);
    // a real drag on the slider works too (a touch in the middle is 64:
    // down from the average of 117)
    final rect = tester.getRect(key('phone-sel-velocity'));
    await tester.dragFrom(rect.center, const Offset(-12, 0));
    await tester.pumpAndSettle();
    byMidi = {for (final n in host.currentState!.notes) n.midi: n};
    expect(byMidi[60]!.velocity, lessThan(127));
    expect(byMidi[64]!.velocity, lessThan(107));
    expect(byMidi[60]!.velocity! - byMidi[64]!.velocity!, 20, reason: 'both moved by the same amount');
  });

  testWidgets('"more" of the row: pitch, mute; no palm mute on a track that is not a guitar', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 8)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('phone-sel-more'));
    await tester.tap(key('phone-sel-more'));
    await tester.pumpAndSettle();
    await tester.tap(key('phone-pitch-up'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.map((n) => n.midi).toSet(), {61, 64});
    await tester.ensureVisible(key('note-mute'));
    await tester.tap(key('note-mute'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.where((n) => n.muted).map((n) => n.midi).toSet(), {61});
    expect(key('phone-palm'), findsNothing, reason: 'guitar only');
    expect(key('phone-length-up'), findsOneWidget);
    expect(key('phone-octave-down'), findsOneWidget);
  });

  testWidgets('the row fits a wide, a short and a narrow roll (narrow: it scrolls sideways)', (tester) async {
    for (final size in const [Size(844, 300), Size(800, 190), Size(667, 280), Size(390, 700)]) {
      await mount(tester, [_n(60, 4)]);
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      await tester.tapAt(await at(tester, 4.5, 60));
      await tester.pumpAndSettle();
      expect(key('phone-selection-row'), findsOneWidget, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
      final row = tester.getRect(key('phone-selection-row'));
      expect(row.bottom, size.height, reason: 'at the roll\'s bottom');
      expect(tester.getSize(key('phone-sel-velocity')).width, greaterThanOrEqualTo(96), reason: '$size');
      await tester.ensureVisible(key('phone-sel-more'));
      expect(tester.getSize(key('phone-sel-more')).width, 44);
    }
  });

  testWidgets('the three named buttons: a tap does it, a long press opens its settings', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 4), _n(67, 4)]);
    // (wide enough for the words in the wide test font)
    await tester.binding.setSurfaceSize(const Size(1400, 390));
    await tester.pumpAndSettle();
    final g = await tester.startGesture(await at(tester, 3.2, 69));
    await tester.pump(const Duration(milliseconds: 1100));
    await g.moveTo(await at(tester, 6.8, 58));
    await g.up();
    await tester.pumpAndSettle();
    expect(count(tester), '3 notes');
    expect(find.descendant(of: key('phone-sel-quantize'), matching: find.text('Fix timing')), findsOneWidget);
    expect(find.descendant(of: key('phone-sel-chord'), matching: find.text('Add chord')), findsOneWidget);
    expect(find.descendant(of: key('phone-sel-arp'), matching: find.text('Arpeggio')), findsOneWidget);
    // arpeggio: the chord is spread out at once
    final before = host.currentState!.edits;
    await tester.tap(key('phone-sel-arp'));
    await tester.pumpAndSettle();
    expect(host.currentState!.edits, before + 1);
    expect(host.currentState!.notes.map((n) => n.step).toSet().length, greaterThan(1), reason: 'not one column any more');
    // a long press: the window, named as on the desktop
    await tester.longPress(key('phone-sel-quantize'));
    await tester.pumpAndSettle();
    // (the window is the one there was: with the wide test font it does not
    // fit a screen this short. Its frame is PWO-10 D's.)
    final windowError = tester.takeException();
    if (windowError != null) debugPrint('quantize window: $windowError');
    expect(find.text('Fix timing'), findsNWidgets(2), reason: 'the button and the title of the window: the name the desktop uses');
    expect(find.text('Quantize'), findsNothing);
    Navigator.of(tester.element(find.text('Fix timing').last)).pop();
    await tester.pumpAndSettle();
    // a narrow screen: the three drop their words (the name is still read out)
    await tester.binding.setSurfaceSize(const Size(700, 390));
    await tester.pumpAndSettle();
    expect(find.descendant(of: key('phone-sel-quantize'), matching: find.text('Fix timing')), findsNothing);
    expect(find.bySemanticsLabel('Fix timing'), findsOneWidget);
    expect(tester.getSize(key('phone-sel-quantize')).width, 44);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no play chance anywhere on the phone (2026-11-02)', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 8)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    expect(key('phone-lane-mode'), findsNothing);
    await tester.ensureVisible(key('phone-sel-more'));
    await tester.tap(key('phone-sel-more'));
    await tester.pumpAndSettle();
    expect(key('note-chance'), findsNothing);
    expect(find.textContaining('Chance'), findsNothing);
    expect(find.textContaining('chance'), findsNothing);
  });

  // 2026-11-02 (later): a plain drag on empty space MOVES the roll; held
  // 1 s first, the drag selects an area (adding to the selection)
  testWidgets('drag on empty space moves the roll; held 1 s it selects', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 4), _n(67, 4), _n(72, 12)]);
    final surface = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));
    final view = surface.view!;
    view.setZoom(2); // room to move sideways
    await tester.pumpAndSettle();
    final start0 = view.view.start;
    final scroll = tester.widget<SingleChildScrollView>(find.byKey(const ValueKey('pitch-grid-viewport'))).controller!;
    final y0 = scroll.offset;
    final from = await at(tester, view.view.start + view.view.length * .6, 70);
    await tester.dragFrom(from, const Offset(-120, 60));
    await tester.pumpAndSettle();
    expect(view.view.start, greaterThan(start0), reason: 'dragged left: later steps come in');
    expect(scroll.offset, lessThan(y0), reason: 'dragged down: higher rows come in');
    expect(key('phone-selection-row'), findsNothing, reason: 'a move selects nothing');
    expect(host.currentState!.placed, isEmpty, reason: 'nor draws');
    view.fit();
    await tester.pumpAndSettle();
    // held 1 s, then a drag selects
    final g = await tester.startGesture(await at(tester, 3.2, 70));
    await tester.pump(const Duration(milliseconds: 1100));
    await g.moveTo(await at(tester, 6.8, 58));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(count(tester), '3 notes');
    expect(host.currentState!.placed, isEmpty);
    // held and let go without moving: nothing changes
    final h = await tester.startGesture(await at(tester, 9.5, 66));
    await tester.pump(const Duration(milliseconds: 1100));
    await h.up();
    await tester.pumpAndSettle();
    expect(count(tester), '3 notes');
    expect(host.currentState!.notes, hasLength(4));
  });

  testWidgets('a hum (locked) note: unlock right on the row, then edit', (tester) async {
    await mount(tester, [_n(60, 4).copyWith(locked: true)]);
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    expect(count(tester), '1 note');
    expect(tester.widget<GestureDetector>(key('phone-sel-delete')).onTap, isNull, reason: 'locked: not editable yet');
    expect(tester.widget<Slider>(key('phone-sel-velocity')).onChanged, isNull);
    await tester.ensureVisible(key('phone-sel-unlock'));
    await tester.tap(key('phone-sel-unlock'));
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.single.locked, isFalse);
    expect(key('phone-sel-unlock'), findsNothing);
    expect(tester.widget<GestureDetector>(key('phone-sel-delete')).onTap, isNotNull);
  });

  testWidgets('short roll (phone landscape): no velocity lane, the roll keeps the room', (tester) async {
    await mount(tester, [_n(60, 4)]);
    await tester.binding.setSurfaceSize(const Size(800, 150));
    await tester.pumpAndSettle();
    await tester.tapAt(await at(tester, 4.5, 60));
    await tester.pumpAndSettle();
    expect(count(tester), '1 note');
    expect(find.byType(VelocityLane), findsNothing);
  });

  testWidgets('tapping a note never moves it, nor the roll (the row floats)', (tester) async {
    await mount(tester, [_n(60, 4), _n(64, 8)]);
    final at4 = await at(tester, 4.5, 60);
    final lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    final viewport = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
    final before = List.of(host.currentState!.notes);
    await tester.tapAt(at4);
    await tester.pumpAndSettle();
    expect(count(tester), '1 note');
    expect(tester.getRect(find.byKey(const ValueKey('pitch-grid-lane'))), lane, reason: 'the rows are where they were');
    expect(tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport'))), viewport, reason: 'the roll kept its size');
    expect(host.currentState!.notes, before, reason: 'the tap changed no note');
    // a tap with a little finger jitter still changes nothing
    final g = await tester.startGesture(at4);
    await g.moveBy(const Offset(3, 2));
    await g.up();
    await tester.pumpAndSettle();
    expect(host.currentState!.notes.map((n) => (n.midi, n.startSteps, n.soundingSteps)),
        before.map((n) => (n.midi, n.startSteps, n.soundingSteps)));
  });

  testWidgets('a picked note under the row comes up just above it; nothing else moves more than that', (tester) async {
    await mount(tester, [_n(60, 4)]);
    final rows = _ladder.reversed.toList();
    final row = rows.indexWhere((r) => r.midi == 60);
    final scroll = tester.widget<SingleChildScrollView>(find.byKey(const ValueKey('pitch-grid-viewport'))).controller!;
    final vp = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
    var lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    final rowH = lane.height / rows.length;
    // the note's row is the last one on the screen
    scroll.jumpTo((row + 1) * rowH - vp.height);
    await tester.pump();
    final y0 = scroll.offset;
    lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    await tester.tapAt(Offset(lane.left + 4.5 / 16 * lane.width, lane.top + (row + .5) * rowH));
    await tester.pumpAndSettle();
    expect(count(tester), '1 note');
    final bar = tester.getRect(key('phone-selection-row'));
    lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-lane')));
    final noteBottom = lane.top + (row + 1) * rowH;
    expect(noteBottom, lessThanOrEqualTo(bar.top + .5), reason: 'clear of the row');
    expect(noteBottom, greaterThan(bar.top - rowH), reason: 'by as little as it takes');
    expect(scroll.offset - y0, closeTo(52, 1));
  });

  testWidgets('a flick keeps the roll gliding; the side rail scrolls the rows fast', (tester) async {
    await mount(tester, [_n(60, 4)]);
    final scroll = tester.widget<SingleChildScrollView>(find.byKey(const ValueKey('pitch-grid-viewport'))).controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent / 2);
    await tester.pump();
    final y0 = scroll.offset;
    final lane = tester.getRect(find.byKey(const ValueKey('pitch-grid-viewport')));
    // a quick upward flick on empty space
    await tester.flingFrom(Offset(lane.center.dx - 60, lane.center.dy + 40), const Offset(0, -60), 1500);
    await tester.pump();
    final afterLift = scroll.offset;
    await tester.pump(const Duration(milliseconds: 300));
    expect(scroll.offset, greaterThan(afterLift), reason: 'still gliding after the finger left');
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(y0 + 60));
    // the rail: dragging its thumb across the track spans the whole range
    final rail = tester.getRect(find.byKey(const ValueKey('pitch-grid-scroll-rail')));
    scroll.jumpTo(0);
    await tester.pump();
    await tester.dragFrom(Offset(rail.center.dx, rail.top + 60), Offset(0, rail.height));
    await tester.pumpAndSettle();
    expect(scroll.offset, closeTo(scroll.position.maxScrollExtent, 1));
  });
}
