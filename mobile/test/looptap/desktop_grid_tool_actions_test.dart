// ui-009 F (docs/specs/ui/ui-009-edit-view-grid.md): what the desktop grid's
// tools do.
//   F.1 Add also edits what is there (click = hear and pick, drag = move,
//       the right end = length); empty space still draws.
//   F.2 A right click on a note deletes that note, with any tool.
//   F.3 The grid's shortcuts work with every tool once notes are picked.
//   F.4 A note just placed (a chord: all of it) is the picked one.
//   F.5 A note that is not picked resizes from its end too; the cursor says
//       so.
// ui-009 G (WO-03 D): a paste or a drag that runs past the section's end
// makes the section longer (1 -> 2 -> 4 -> 8 -> 16 bars) in the same undo
// step, with a notice; past 16 bars it is refused.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

PitchNote _n(int midi, int step, {int dur = 2, bool locked = false}) =>
    PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 100, locked: locked);

void main() {
  late Directory root;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_grid_actions_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.scaleSnap.value = false;
    LoopPrefs.instance.editSurface.value = 'grid';
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.scaleSnap.value = false;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Song? song;
  Future<void> open(
    WidgetTester tester, {
    List<PitchNote>? melody,
    int bars = 2,
    bool desktop = true,
    Size size = const Size(1280, 720),
    bool linked = false,
  }) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: bars, linkId: linked ? 'L' : null)
      ..tracks['melody'] = TrackData(notes: melody ?? [_n(60, 0), _n(64, 8)]);
    song = Song(
      id: 'actions',
      title: 'Actions',
      bpm: 120,
      bars: bars,
      key: 'C',
      scale: 'major',
      sections: [sec, if (linked) Section(id: 'A2', name: 'A2', bars: bars, linkId: 'L')..tracks.addAll(sec.tracks)],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (desktop) {
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
    }
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  StepGrid grid(WidgetTester tester) => tester.widget<StepGrid>(find.byType(StepGrid));
  Finder k(String key) => find.byKey(ValueKey(key));
  List<String> notes(WidgetTester tester) => [
    for (final n in grid(tester).notes.toList()..sort((a, b) => a.startSteps != b.startSteps ? a.startSteps.compareTo(b.startSteps) : a.midi.compareTo(b.midi)))
      '${n.midi}@${n.startSteps.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}+${n.soundingSteps.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}',
  ];
  double pxPerStep(WidgetTester tester) {
    final lane = tester.getRect(k('pitch-grid-lane'));
    return lane.width / tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).view!.view.length;
  }

  /// Brings [midi]'s row to the middle of the viewport.
  Future<void> showRow(WidgetTester tester, int midi) async {
    final ladder = grid(tester).ladder.reversed.toList();
    final row = ladder.indexWhere((r) => r.midi == midi);
    expect(row, isNonNegative, reason: 'row $midi shown');
    final scroll = tester.widget<SingleChildScrollView>(k('pitch-grid-viewport')).controller!;
    final lane = tester.getRect(k('pitch-grid-lane'));
    final vp = tester.getRect(k('pitch-grid-viewport'));
    final rowH = lane.height / ladder.length;
    scroll.jumpTo(((row + .5) * rowH - vp.height / 2).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
    await tester.pump();
  }

  /// Screen point of [step] on [midi]'s row (no scrolling: after [showRow]).
  Offset at(WidgetTester tester, double step, int midi) {
    final ladder = grid(tester).ladder.reversed.toList();
    final row = ladder.indexWhere((r) => r.midi == midi);
    expect(row, isNonNegative, reason: 'row $midi shown');
    final lane = tester.getRect(k('pitch-grid-lane'));
    final rowH = lane.height / ladder.length;
    final v = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).view!.view;
    return Offset(lane.left + (step - v.start) / v.length * lane.width, lane.top + (row + .5) * rowH);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  Future<void> click(WidgetTester tester, Offset p, {int buttons = kPrimaryButton}) async {
    final g = await tester.startGesture(p, kind: PointerDeviceKind.mouse, buttons: buttons);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final g = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await g.moveTo(Offset.lerp(from, to, .5)!);
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
  }

  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  Future<void> undo(WidgetTester tester) async {
    commands(tester).undo();
    await tester.pumpAndSettle();
  }

  group('F.1 the Add tool edits what is there', () {
    editorTest('a click on a note picks it (no new note); a drag moves it; empty space still draws', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      expect(notes(tester), ['60@0+2', '64@8+2']);
      await click(tester, at(tester, .5, 60));
      expect(notes(tester), ['60@0+2', '64@8+2'], reason: 'nothing added on top of the note');
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1 selected')), findsOneWidget);
      // the Add tool is still the one that is on
      expect(tester.widget<TextButton>(k('note-draw')).style?.backgroundColor?.resolve({}), isNotNull);

      await drag(tester, at(tester, .5, 60), at(tester, 4.5, 62));
      expect(notes(tester), ['62@4+2', '64@8+2'], reason: 'moved 4 steps right and up to D');
      await undo(tester);
      expect(notes(tester), ['60@0+2', '64@8+2'], reason: 'one undo step');

      await click(tester, at(tester, 20.5, 60));
      expect(notes(tester), ['60@0+2', '64@8+2', '60@20+1'], reason: 'empty space: a new one-step note');
    });

    editorTest('the right end of a picked note changes its length', (tester) async {
      await open(tester, melody: [_n(60, 0, dur: 4)]);
      await showRow(tester, 60);
      await click(tester, at(tester, 1.5, 60));
      final edge = at(tester, 4, 60) - const Offset(3, 0);
      await drag(tester, edge, edge + Offset(2 * pxPerStep(tester), 0));
      expect(notes(tester), ['60@0+6']);
      await undo(tester);
      expect(notes(tester), ['60@0+4']);
    });

    editorTest('Select and Erase keep their meaning', (tester) async {
      // (the eraser works a cell at a time: a one-step note goes whole)
      await open(tester, melody: [_n(60, 0, dur: 1), _n(64, 8)]);
      await showRow(tester, 62);
      await tap(tester, 'note-erase');
      await click(tester, at(tester, .5, 60));
      expect(notes(tester), ['64@8+2'], reason: 'Erase erases');
      await tap(tester, 'note-select');
      await click(tester, at(tester, 20.5, 60));
      expect(notes(tester), ['64@8+2'], reason: 'Select never draws');
      await drag(tester, at(tester, 8.5, 64), at(tester, 12.5, 64));
      expect(notes(tester), ['64@12+2']);
    });
  });

  group('F.2 right click deletes', () {
    for (final tool in const ['note-draw', 'note-select', 'note-erase']) {
      editorTest('$tool: a right click on a note deletes that note; empty space does nothing; one undo', (tester) async {
        await open(tester, melody: [_n(60, 0, dur: 4), _n(64, 8)]);
        await showRow(tester, 62);
        await tap(tester, tool);
        await click(tester, at(tester, 20.5, 62), buttons: kSecondaryButton);
        expect(notes(tester), ['60@0+4', '64@8+2'], reason: 'empty space');
        await click(tester, at(tester, 2.5, 60), buttons: kSecondaryButton);
        expect(notes(tester), ['64@8+2'], reason: 'the whole note, not a cell');
        await undo(tester);
        expect(notes(tester), ['60@0+4', '64@8+2']);
      });
    }

    editorTest('a locked note stays; of several picked notes only the clicked one goes', (tester) async {
      await open(tester, melody: [_n(60, 0), _n(62, 4), _n(64, 8), _n(65, 12, locked: true)]);
      await showRow(tester, 62);
      await click(tester, at(tester, 12.5, 65), buttons: kSecondaryButton);
      expect(notes(tester), hasLength(4), reason: 'locked');
      await tap(tester, 'note-select');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('4 selected')), findsOneWidget);
      await click(tester, at(tester, 4.5, 62), buttons: kSecondaryButton);
      expect(notes(tester), ['60@0+2', '64@8+2', '65@12+2']);
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('3 selected')), findsOneWidget, reason: 'the rest stay picked');
    });

    editorTest('phone: the roll takes no right clicks', (tester) async {
      await open(tester, desktop: false, size: const Size(390, 844));
      tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('melody');
      await tester.pumpAndSettle();
      tester.widget<GestureDetector>(find.ancestor(of: find.text('Grid'), matching: find.byType(GestureDetector)).first).onTap!();
      await tester.pumpAndSettle();
      expect(tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).onSecondaryDown, isNull);
    });
  });

  group('F.3 shortcuts with every tool', () {
    Future<void> key(WidgetTester tester, LogicalKeyboardKey key, {bool ctrl = false, bool shift = false}) async {
      if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    bool addOn(WidgetTester tester) => tester.widget<TextButton>(k('note-draw')).style?.backgroundColor?.resolve({}) != null;

    editorTest('Add: arrows, Delete, Ctrl+A / C / V / D on the picked notes; the tool stays Add', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      await click(tester, at(tester, .5, 60));
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(notes(tester), ['60@1+2', '64@8+2']);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(notes(tester).first, isNot(startsWith('60@')), reason: 'a pitch step up');
      await undo(tester);
      await undo(tester);
      expect(notes(tester), ['60@0+2', '64@8+2']);

      await click(tester, at(tester, .5, 60));
      await key(tester, LogicalKeyboardKey.keyC, ctrl: true);
      await key(tester, LogicalKeyboardKey.keyV, ctrl: true);
      expect(notes(tester), hasLength(3), reason: 'pasted');
      expect(addOn(tester), isTrue, reason: 'paste does not change the tool');
      await key(tester, LogicalKeyboardKey.keyD, ctrl: true);
      expect(notes(tester), hasLength(4), reason: 'duplicated');
      await key(tester, LogicalKeyboardKey.delete);
      expect(notes(tester), hasLength(3), reason: 'the duplicate (picked) is deleted');

      await key(tester, LogicalKeyboardKey.keyA, ctrl: true);
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('3 selected')), findsOneWidget);
      await key(tester, LogicalKeyboardKey.delete);
      expect(notes(tester), isEmpty);
      await undo(tester);
      expect(notes(tester), hasLength(3), reason: 'one undo step');
      expect(addOn(tester), isTrue);
    });

    editorTest('Add with nothing picked: the keys change nothing and go on to the editor', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      // focus the roll without picking: add a note, then Esc clears the pick
      await click(tester, at(tester, 20.5, 60));
      await key(tester, LogicalKeyboardKey.escape);
      final before = notes(tester);
      expect(k('grid-picked-count'), findsNothing);
      for (final plain in [LogicalKeyboardKey.delete, LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowUp]) {
        await key(tester, plain);
      }
      // Ctrl+L is the editor's loop switch, not "legato on the whole track"
      await key(tester, LogicalKeyboardKey.keyL, ctrl: true);
      await key(tester, LogicalKeyboardKey.keyD, ctrl: true);
      expect(notes(tester), before);
    });

    editorTest('Erase: Ctrl+A then Delete clears the track, one undo', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      await tap(tester, 'note-erase');
      await click(tester, at(tester, 20.5, 62)); // focus (empty space)
      await key(tester, LogicalKeyboardKey.keyA, ctrl: true);
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('2 selected')), findsOneWidget);
      await key(tester, LogicalKeyboardKey.delete);
      expect(notes(tester), isEmpty);
      await undo(tester);
      expect(notes(tester), ['60@0+2', '64@8+2']);
    });
  });

  group('F.4 a placed note is picked', () {
    editorTest('one note: picked, the Notes tab opens; the next one replaces the pick', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      expect(k('grid-notes-tab'), findsNothing);
      await click(tester, at(tester, 20.5, 60));
      expect(notes(tester), contains('60@20+1'));
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1 selected')), findsOneWidget);
      expect(k('grid-notes-tab'), findsOneWidget, reason: 'the Notes tab');
      expect(find.descendant(of: k('grid-notes-tab'), matching: find.textContaining('C4')), findsOneWidget);
      await click(tester, at(tester, 24.5, 62));
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1 selected')), findsOneWidget);
      expect(find.descendant(of: k('grid-notes-tab'), matching: find.textContaining('D4')), findsOneWidget);
      // and it can be worked on at once: Delete removes the note just placed
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      expect(notes(tester), ['60@0+2', '64@8+2', '60@20+1']);
    });

    editorTest('a note dragged longer while placing is picked whole', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      await drag(tester, at(tester, 16.5, 62), at(tester, 19.5, 62));
      expect(notes(tester), contains('62@16+4'));
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1 selected')), findsOneWidget);
    });

    editorTest('a chord: all of its notes are picked', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      await tap(tester, 'grid-chord-stamp');
      final before = notes(tester).length;
      await click(tester, at(tester, 20.5, 60));
      final added = notes(tester).length - before;
      expect(added, greaterThan(1));
      expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('$added selected')), findsOneWidget);
    });

    editorTest('the cell right after the picked note is still a place to draw (4 bars, narrow cells)', (tester) async {
      await open(tester, bars: 4, melody: [_n(60, 0)]);
      await showRow(tester, 60);
      await click(tester, at(tester, 20.5, 60));
      // 2 px into the next cell: inside the old 8 px "past the end" handle
      await click(tester, at(tester, 21, 60) + const Offset(2, 0));
      expect(notes(tester), ['60@0+2', '60@20+1', '60@21+1']);
      await click(tester, at(tester, 22, 60) + const Offset(2, 0));
      expect(notes(tester), ['60@0+2', '60@20+1', '60@21+1', '60@22+1']);
    });

    editorTest('Erase places nothing and picks nothing', (tester) async {
      await open(tester);
      await showRow(tester, 62);
      await tap(tester, 'note-erase');
      await click(tester, at(tester, 20.5, 60));
      expect(k('grid-picked-count'), findsNothing);
      expect(notes(tester), ['60@0+2', '64@8+2']);
    });
  });

  group('F.5 the end of a note that is not picked', () {
    MouseCursor laneCursor(WidgetTester tester) =>
        tester.widget<MouseRegion>(k('pitch-grid-lane-cursor')).cursor;

    for (final tool in const ['note-draw', 'note-select']) {
      editorTest('$tool: dragging the last 8 px changes the length at once; the rest of the note moves it', (tester) async {
        await open(tester, melody: [_n(60, 0, dur: 4), _n(64, 8, dur: 4)]);
        await showRow(tester, 62);
        await tap(tester, tool);
        expect(k('grid-picked-count'), findsNothing, reason: 'nothing picked');
        final edge = at(tester, 4, 60) - const Offset(3, 0);
        await drag(tester, edge, edge + Offset(2 * pxPerStep(tester), 0));
        expect(notes(tester), ['60@0+6', '64@8+4'], reason: 'longer, not moved');
        expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1 selected')), findsOneWidget);
        await undo(tester);
        // shorter
        final edge2 = at(tester, 12, 64) - const Offset(3, 0);
        await drag(tester, edge2, edge2 - Offset(2 * pxPerStep(tester), 0));
        expect(notes(tester), ['60@0+4', '64@8+2']);
        await undo(tester);
        // the middle still moves
        await drag(tester, at(tester, 1.5, 60), at(tester, 3.5, 60));
        expect(notes(tester), ['60@2+4', '64@8+4']);
      });
    }

    editorTest('the cursor: left-right arrows over the handle only', (tester) async {
      await open(tester, melody: [_n(60, 0, dur: 4), _n(65, 8, dur: 4, locked: true)]);
      await showRow(tester, 62);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: at(tester, 20.5, 62));
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(laneCursor(tester), MouseCursor.defer, reason: 'empty space');
      await mouse.moveTo(at(tester, 4, 60) - const Offset(3, 0));
      await tester.pump();
      expect(laneCursor(tester), SystemMouseCursors.resizeLeftRight);
      await mouse.moveTo(at(tester, 1.5, 60));
      await tester.pump();
      expect(laneCursor(tester), MouseCursor.defer, reason: 'the middle of the note');
      await mouse.moveTo(at(tester, 12, 65) - const Offset(3, 0));
      await tester.pump();
      expect(laneCursor(tester), MouseCursor.defer, reason: 'a locked note does not resize');
      // Select: the same; Erase: never
      await tap(tester, 'note-select');
      await mouse.moveTo(at(tester, 4, 60) - const Offset(4, 0));
      await tester.pump();
      expect(laneCursor(tester), SystemMouseCursors.resizeLeftRight);
      await tap(tester, 'note-erase');
      await mouse.moveTo(at(tester, 4, 60) - const Offset(2, 0));
      await tester.pump();
      expect(laneCursor(tester), MouseCursor.defer);
    });

    editorTest('a note shorter than 12 px on screen only moves (8 bars)', (tester) async {
      await open(tester, bars: 8, melody: [_n(60, 4, dur: 1)]);
      await showRow(tester, 60);
      expect(pxPerStep(tester), lessThan(12));
      final from = at(tester, 5, 60) - const Offset(2, 0);
      await drag(tester, from, from + Offset(3 * pxPerStep(tester), 0));
      expect(notes(tester), ['60@7+1'], reason: 'moved, same length');
    });
  });

  group('G past the end of the section', () {
    Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    editorTest('a note dragged past the end: the next length, a notice, one undo for both', (tester) async {
      await open(tester, melody: [_n(60, 24, dur: 8)]);
      await showRow(tester, 60);
      expect(grid(tester).steps, 32);
      await drag(tester, at(tester, 24.5, 60), at(tester, 30.5, 60));
      expect(grid(tester).steps, 64, reason: '2 -> 4 bars');
      expect(notes(tester), ['60@30+8']);
      expect(find.text('The section is 4 bars now'), findsOneWidget);
      expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
      await undo(tester);
      expect(grid(tester).steps, 32, reason: 'the length comes back with the note');
      expect(notes(tester), ['60@24+8']);
    });

    editorTest('the notice\'s Undo does the same', (tester) async {
      await open(tester, melody: [_n(60, 24, dur: 8)]);
      await showRow(tester, 60);
      await drag(tester, at(tester, 24.5, 60), at(tester, 30.5, 60));
      expect(grid(tester).steps, 64);
      await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
      await tester.pumpAndSettle();
      expect(grid(tester).steps, 32);
      expect(notes(tester), ['60@24+8']);
    });

    editorTest('a drag that stays inside changes no length', (tester) async {
      await open(tester, melody: [_n(60, 16, dur: 8)]);
      await showRow(tester, 60);
      await drag(tester, at(tester, 16.5, 60), at(tester, 24.5, 60));
      expect(notes(tester), ['60@24+8'], reason: 'right up to the end');
      expect(grid(tester).steps, 32);
      expect(find.byKey(const ValueKey('section-grew')), findsNothing);
    });

    editorTest('a paste past the end: the smallest length that holds it (1 -> 2 bars)', (tester) async {
      await open(tester, bars: 1, melody: [_n(60, 0, dur: 8), _n(62, 8, dur: 8)]);
      await showRow(tester, 62);
      await tap(tester, 'note-select');
      await click(tester, at(tester, 15.5, 64)); // empty space: the roll has the keys
      await key(tester, LogicalKeyboardKey.keyA);
      await key(tester, LogicalKeyboardKey.keyC);
      await click(tester, at(tester, 15.5, 64)); // paste from step 15: ends at 31
      await key(tester, LogicalKeyboardKey.keyV);
      expect(grid(tester).steps, 32, reason: '1 -> 2 bars holds 15 + 16 = 31');
      expect(notes(tester), ['60@0+8', '62@8+8', '60@15+8', '62@23+8']);
      expect(find.text('The section is 2 bars now'), findsOneWidget);
      await undo(tester);
      expect(grid(tester).steps, 16);
      expect(notes(tester), ['60@0+8', '62@8+8']);
    });

    editorTest('linked sections grow together', (tester) async {
      await open(tester, melody: [_n(60, 24, dur: 8)], linked: true);
      await showRow(tester, 60);
      await drag(tester, at(tester, 24.5, 60), at(tester, 30.5, 60));
      expect(grid(tester).steps, 64);
      // the editor works on its own copy of the song: read the arrange view
      await showArrange(tester);
      List<int> bars() => [for (final sec in tester.widget<SongSectionBand>(find.byType(SongSectionBand)).sections) sec.bars];
      expect(bars(), [4, 4]);
      await undo(tester);
      expect(bars(), [2, 2]);
    });

    editorTest('16 bars is the longest: a paste that does not fit is refused and says so', (tester) async {
      await open(tester, bars: 16, melody: [_n(60, 232, dur: 16)]);
      await showRow(tester, 60);
      await tap(tester, 'note-select');
      await click(tester, at(tester, 250.5, 62)); // empty space: the roll has the keys
      await key(tester, LogicalKeyboardKey.keyA);
      await key(tester, LogicalKeyboardKey.keyC);
      await click(tester, at(tester, 250.5, 62));
      await key(tester, LogicalKeyboardKey.keyV);
      expect(notes(tester), ['60@232+16']);
      expect(grid(tester).steps, 256);
      expect(find.text('16 bars is the longest'), findsOneWidget);
    });

    editorTest('phone: edits stop at the end as before', (tester) async {
      await open(tester, desktop: false, size: const Size(390, 844));
      tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('melody');
      await tester.pumpAndSettle();
      tester.widget<GestureDetector>(find.ancestor(of: find.text('Grid'), matching: find.byType(GestureDetector)).first).onTap!();
      await tester.pumpAndSettle();
      expect(grid(tester).onEditGrow, isNull);
      expect(grid(tester).growSteps, isNull);
    });
  });
}
