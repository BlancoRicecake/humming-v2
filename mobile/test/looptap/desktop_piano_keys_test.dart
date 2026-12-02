// ui-009 H (docs/specs/ui/ui-009-edit-view-grid.md): the desktop grid's key
// gutter is drawn like a piano. White keys are dark and reach half a row into
// the black-key rows beside them; black keys are short neon keys in the
// middle of their rows; both are named. 54 px wide, 20 px rows (the phone
// keeps its 40 px gutter and 24 px rows). With "only notes in the key" every
// key keeps its own row.
import 'dart:io';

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

void main() {
  group('pianoKeys (geometry)', () {
    // one octave, top row first: C5 B A# A G# G F# F E D# D C# C
    final octave = [for (var m = 72; m >= 60; m--) m];
    PianoKey key(List<PianoKey> keys, int midi) => keys.firstWhere((k) => k.midi == midi);

    test('every semitone shown: white keys reach half a row into the black rows beside them', () {
      final keys = pianoKeys(octave, 20, 54);
      double top(int midi) => key(keys, midi).rect.top;
      double bottom(int midi) => key(keys, midi).rect.bottom;
      int row(int midi) => octave.indexOf(midi);
      // D (C# below, D# above): both ways
      expect(top(62), row(62) * 20 - 10);
      expect(bottom(62), (row(62) + 1) * 20 + 10);
      // E (D# below, F above is white): down only
      expect(top(64), row(64) * 20.0);
      expect(bottom(64), (row(64) + 1) * 20 + 10);
      // F (E below is white, F# above): up only
      expect(top(65), row(65) * 20 - 10);
      expect(bottom(65), (row(65) + 1) * 20.0);
      // B (A# below, C above is white)
      expect(top(71), row(71) * 20.0);
      expect(bottom(71), (row(71) + 1) * 20 + 10);
      // the white keys tile the gutter: each one starts where the last ended
      final whites = keys.where((k) => !k.black).toList();
      for (var i = 1; i < whites.length; i++) {
        expect(whites[i].rect.top, whites[i - 1].rect.bottom, reason: '${whites[i].midi}');
      }
      expect(whites.every((k) => k.rect.left == 0 && k.rect.right == 54), isTrue);
    });

    test('black keys: 36 wide, 70% of the row, in the middle of their own row', () {
      final keys = pianoKeys(octave, 20, 54);
      for (final k in keys.where((k) => k.black)) {
        expect(k.rect.width, 36, reason: '${k.midi}');
        expect(k.rect.height, closeTo(14, 1e-9));
        expect(k.rect.center.dy, closeTo(k.row * 20 + 10, 1e-9));
      }
      expect([for (final k in keys.where((k) => k.black)) k.midi], [70, 68, 66, 63, 61]);
    });

    test('only notes in the key: every key keeps its own row (C major, G major with F#)', () {
      final cMajor = [72, 71, 69, 67, 65, 64, 62, 60];
      for (final k in pianoKeys(cMajor, 20, 54)) {
        expect(k.black, isFalse);
        expect(k.rect.top, k.row * 20.0);
        expect(k.rect.height, 20);
      }
      final gMajor = [72, 71, 69, 67, 66, 64, 62, 60]; // F# shown, F hidden
      final keys = pianoKeys(gMajor, 20, 54);
      expect(key(keys, 66).black, isTrue, reason: 'F# is a neon key on its row');
      for (final k in keys.where((k) => !k.black)) {
        expect(k.rect.top, k.row * 20.0, reason: '${k.midi}: no half row (F is hidden)');
        expect(k.rect.height, 20);
      }
    });

    test('a kept out-of-key row between hidden ones does not pull its neighbours', () {
      // C major plus the C# row (it holds a note): D is above, C below -> both shown
      final keys = pianoKeys([64, 62, 61, 60], 20, 54);
      expect(key(keys, 62).rect.bottom, 2 * 20 + 10, reason: 'D and C are both there: they interlock around C#');
      expect(key(keys, 60).rect.top, 3 * 20 - 10);
      // only one neighbour shown: nothing interlocks
      final lone = pianoKeys([64, 61, 60], 20, 54);
      expect(key(lone, 64).rect.bottom, 20);
      expect(key(lone, 60).rect.top, 40);
    });
  });

  group('editor', () {
    late Directory root;
    setUp(() async {
      useOfflineTestFonts();
      root = await Directory.systemTemp.createTemp('humtrack_piano_keys_');
      LoopStorage.rootOverride = root;
      await LoopStorage.ensureDirs();
      LoopPrefs.instance.metro.value = false;
      LoopPrefs.instance.resetGridLayout();
      LoopPrefs.instance.editSurface.value = 'grid';
    });
    tearDown(() async {
      LoopPrefs.instance.resetGridLayout();
      EditScreen.debugDesktopOverride = null;
      LoopStorage.rootOverride = null;
      await root.delete(recursive: true);
    });

    Future<void> open(WidgetTester tester, {bool desktop = true, Size size = const Size(1280, 720)}) async {
      EditScreen.debugDesktopOverride = desktop;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final sec = Section(id: 'A', name: 'A', bars: 2)
        ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4, velocity: 100)]);
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);
      await tester.pumpWidget(
        ChangeNotifierProvider<LoopStore>.value(
          value: _Store(),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: EditScreen(song: Song(id: 'keys', title: 'Keys', bpm: 120, bars: 2, key: 'C', scale: 'major', sections: [sec])),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder k(String key) => find.byKey(ValueKey(key));
    double rowHeight(WidgetTester tester) =>
        tester.getSize(k('pitch-grid-lane')).height / tester.widget<StepGrid>(find.byType(StepGrid)).ladder.length;

    testWidgets('desktop: piano keys, 54 px gutter, 20 px rows; 1280x720 shows six tracks and 15 rows', (tester) async {
      await open(tester);
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      final surface = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));
      expect(surface.pianoKeys, isTrue);
      expect(tester.getSize(k('pitch-grid-keys')).width, 54);
      final paint = tester.widget<CustomPaint>(find.descendant(of: k('pitch-grid-keys'), matching: find.byType(CustomPaint)));
      expect(paint.painter, isA<PianoKeysPainter>());
      expect(rowHeight(tester), 20);
      // the lane starts right of the gutter (54 + the 4 px gap)
      expect(tester.getRect(k('pitch-grid-lane')).left - tester.getRect(k('pitch-grid-keys')).right, 4);
      // WO-04 acceptance: six tracks and at least 15 rows together
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).tracks, hasLength(6));
      final viewport = tester.getSize(k('pitch-grid-viewport')).height;
      debugPrint('[ui-009] 1280x720: grid viewport ${viewport.toStringAsFixed(1)} px = ${(viewport / 20).toStringAsFixed(1)} rows of 20 px');
      expect(viewport / rowHeight(tester), greaterThanOrEqualTo(15));
      // every semitone row too (the keys interlock there)
      LoopPrefs.instance.gridInKeyOnly.value = false;
      await tester.pumpAndSettle();
      expect(tester.widget<StepGrid>(find.byType(StepGrid)).ladder.length, 128);
      expect(rowHeight(tester), 20);
    });

    testWidgets('desktop: the key of a picked note is lit', (tester) async {
      await open(tester);
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      PianoKeysPainter painter() =>
          tester.widget<CustomPaint>(find.descendant(of: k('pitch-grid-keys'), matching: find.byType(CustomPaint))).painter! as PianoKeysPainter;
      expect(painter().picked, isEmpty);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      if (painter().picked.isEmpty) {
        // the roll did not have the keys yet: pick with the tool's own route
        await tester.tap(k('note-select'));
        await tester.pumpAndSettle();
        final lane = tester.getRect(k('pitch-grid-lane'));
        final ladder = tester.widget<StepGrid>(find.byType(StepGrid)).ladder.reversed.toList();
        final row = ladder.indexWhere((r) => r.midi == 60);
        final scroll = tester.widget<SingleChildScrollView>(k('pitch-grid-viewport')).controller!;
        scroll.jumpTo((row * 20.0 - 100).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
        await tester.pump();
        final now = tester.getRect(k('pitch-grid-lane'));
        await tester.tapAt(Offset(now.left + now.width * 1.5 / 32, now.top + (row + .5) * 20));
        await tester.pumpAndSettle();
        expect(lane.width, now.width);
      }
      expect(painter().picked, {60});
    });

    // ui-021 B (2026-12-03): the phone's roll has the piano keys too, with
    // its own sizes (before: the old keys, a 40 px gutter, 24 px rows)
    testWidgets('phone: the piano keys, 52 px wide, 35 px rows', (tester) async {
      await open(tester, desktop: false, size: const Size(390, 844));
      await phoneEditTrack(tester, 'melody');
      tester.widget<GestureDetector>(find.ancestor(of: find.text('Grid'), matching: find.byType(GestureDetector)).first).onTap!();
      await tester.pumpAndSettle();
      expect(tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).pianoKeys, isTrue);
      expect(tester.getSize(k('pitch-grid-keys')).width, 52);
      final paint = tester.widget<CustomPaint>(find.descendant(of: k('pitch-grid-keys'), matching: find.byType(CustomPaint)));
      expect(paint.painter, isA<PianoKeysPainter>());
      expect(rowHeight(tester), 35);
    });
  });
}
