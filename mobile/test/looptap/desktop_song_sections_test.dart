// ui-008 B, C, E (docs/specs/ui/ui-008-arrange-view.md): the arrange view's
// section band (chips as wide as their sections, rename in place, add after
// the selected one, drag to reorder, drag the edge to resize) and the section
// tools row (name, bars 1/2/4/8/16, repeats, duplicate, delete with a
// confirmation). The top bar no longer has the section length.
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
import 'package:humming/looptap/widgets/desktop_section_band.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  Song? lastSaved;
  @override
  Future<void> upsert(Song song) async => lastSaved = song;
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  late _Store store;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_song_sections_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    store = _Store();
    LoopPrefs.instance.metro.value = false;
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
    await root.delete(recursive: true);
  });

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('desktop_song_sections.dart')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  PitchNote note(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2);

  /// Verse (2 bars, notes), Chorus (2 bars x2, empty), Outro (2 bars, empty).
  List<Section> three() => [
    Section(id: 'A', name: 'Verse', bars: 2)..tracks['melody'] = TrackData(notes: [note(60, 0), note(64, 8), note(67, 40), note(69, 56)]),
    Section(id: 'B', name: 'Chorus', bars: 2, repeats: 2),
    Section(id: 'C', name: 'Outro', bars: 2),
  ];

  Future<void> open(WidgetTester tester, List<Section> sections, {Size size = const Size(1280, 720), String locale = 'en'}) async {
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'song-sections', title: 'Sections', bpm: 120, bars: 2, sections: sections)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await showArrange(tester);
    await tester.pumpAndSettle();
  }

  SongSectionBand band(WidgetTester tester) => tester.widget<SongSectionBand>(find.byType(SongSectionBand));
  DesktopSectionTools tools(WidgetTester tester) => tester.widget<DesktopSectionTools>(find.byType(DesktopSectionTools));
  List<String> names(WidgetTester tester) => [for (final s in band(tester).sections) s.name];
  List<String> ids(WidgetTester tester) => [for (final s in band(tester).sections) s.id];
  Rect chip(WidgetTester tester, String id) => tester.getRect(find.byKey(ValueKey(id)));

  /// (The test font is wider than the real one: a tool at the row's end may
  /// need the row scrolled first.)
  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  Future<void> ctrlZ(WidgetTester tester) async {
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
    await tester.pumpAndSettle();
  }

  group('band', () {
    editorTest('chips are as wide as their sections and sit over them; the arrange view has no old band', (tester) async {
      await open(tester, three());
      expect(find.byType(DesktopSectionBand), findsNothing);
      final lanes = tester.getRect(find.byKey(const ValueKey('song-spans')));
      final a = chip(tester, 'A'), b = chip(tester, 'B'), c = chip(tester, 'C');
      // 8 bars in all: Verse 2, Chorus 2x2, Outro 2
      expect(a.left, closeTo(lanes.left, 2));
      expect(a.width, closeTo(lanes.width * 2 / 8, 3));
      expect(b.width, closeTo(lanes.width * 4 / 8, 3), reason: 'both repeats');
      expect(b.left, closeTo(lanes.left + lanes.width * 2 / 8, 2));
      expect(c.right, closeTo(lanes.right, 2));
      expect(find.descendant(of: find.byKey(const ValueKey('B')), matching: find.text('2 bars ×2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('A')), matching: find.text('2 bars')), findsOneWidget);
      expect(band(tester).activeIdx, 0);
      await tester.tap(find.byKey(const ValueKey('C')));
      await tester.pumpAndSettle();
      expect(band(tester).activeIdx, 2);
      expect(errors, isEmpty);
    });

    editorTest('+ is fixed in front of the first chip and adds an empty section right after the selected one', (tester) async {
      await open(tester, three());
      final add = find.byKey(const ValueKey('section-add'));
      expect(tester.getRect(add).right, lessThanOrEqualTo(chip(tester, 'A').left));
      final before = tester.getRect(add);
      await tester.tap(find.byKey(const ValueKey('B')));
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(ids(tester).sublist(0, 2), ['A', 'B']);
      expect(ids(tester).last, 'C');
      expect(band(tester).sections, hasLength(4));
      expect(band(tester).activeIdx, 2, reason: 'the new section is selected');
      expect(band(tester).sections[2].bars, 2, reason: 'as long as the selected one');
      expect(band(tester).sections[2].tracks.values.every((t) => t.pitchNotes.isEmpty && t.drumNotes.isEmpty), isTrue);
      // zoomed in and scrolled: + stays where it was
      await tapKey(tester, 'timeline-zoom-in');
      await tapKey(tester, 'timeline-zoom-in');
      expect(tester.getRect(add), before);
      await ctrlZ(tester);
      expect(ids(tester), ['A', 'B', 'C']);
      expect(errors, isEmpty);
    });

    editorTest('double-click renames in place (Enter keeps, Esc drops); the tools Name button starts it too', (tester) async {
      await open(tester, three());
      final b = find.byKey(const ValueKey('B'));
      await tester.tap(b);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(b);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('section-rename-field'));
      expect(field, findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(tester.widget<TextField>(field).controller!.text, 'Chorus');
      await tester.enterText(field, 'Hook');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(names(tester), ['Verse', 'Hook', 'Outro']);
      expect(field, findsNothing);

      await tapKey(tester, 'section-tool-rename');
      expect(field, findsOneWidget);
      await tester.enterText(field, 'Dropped');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(names(tester), ['Verse', 'Hook', 'Outro']);
      expect(tools(tester).name, 'Hook');
      expect(errors, isEmpty);
    });

    editorTest('drag a chip to reorder (one undo); a small move is a click; Esc cancels', (tester) async {
      await open(tester, three());
      final a = chip(tester, 'A'), c = chip(tester, 'C');
      // Verse dragged past the Outro: to the end
      var g = await tester.startGesture(a.center, kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(20, 0));
      await g.moveTo(Offset(c.right - 10, a.center.dy));
      await tester.pump();
      expect(find.byKey(const ValueKey('section-drop-line')), findsOneWidget);
      await g.up();
      await tester.pumpAndSettle();
      expect(ids(tester), ['B', 'C', 'A']);
      expect(band(tester).sections[band(tester).activeIdx].id, 'A', reason: 'the selection follows the section');
      await ctrlZ(tester);
      expect(ids(tester), ['A', 'B', 'C']);

      // a press that moves 3 px is a click
      g = await tester.startGesture(chip(tester, 'C').center, kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(3, 0));
      await g.up();
      await tester.pumpAndSettle();
      expect(ids(tester), ['A', 'B', 'C']);
      expect(band(tester).activeIdx, 2);

      // Esc while dragging: nothing moves
      g = await tester.startGesture(chip(tester, 'C').center, kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(-20, 0));
      await g.moveTo(Offset(chip(tester, 'A').left + 5, a.center.dy));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(ids(tester), ['A', 'B', 'C']);
      expect(find.byKey(const ValueKey('section-drop-line')), findsNothing);
      expect(errors, isEmpty);
    });

    editorTest('the right edge of the selected chip drags the length to 1 / 2 / 4 / 8 / 16 bars', (tester) async {
      await open(tester, [Section(id: 'A', name: 'Verse', bars: 2), Section(id: 'B', name: 'Chorus', bars: 2)]);
      final handle = find.byKey(const ValueKey('section-resize'));
      expect(handle, findsOneWidget);
      final a = chip(tester, 'A');
      final g = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(10, 0));
      await g.moveBy(Offset(a.width - 10, 0)); // twice as wide: 4 bars
      await tester.pump();
      expect(find.descendant(of: find.byKey(const ValueKey('A')), matching: find.text('4 bars')), findsOneWidget, reason: 'previewed while dragging');
      expect(band(tester).sections[0].bars, 2, reason: 'applied on release');
      await g.up();
      await tester.pumpAndSettle();
      expect(band(tester).sections[0].bars, 4);
      expect(tools(tester).bars, 4);
      await ctrlZ(tester);
      expect(band(tester).sections[0].bars, 2);
      expect(errors, isEmpty);
    });

    editorTest('right-click menu: rename, duplicates, MIDI import and delete; no move or repeat rows', (tester) async {
      await open(tester, three());
      await tester.tap(find.byKey(const ValueKey('B')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('section-menu-rename')), findsOneWidget);
      expect(find.byKey(const ValueKey('section-dup-linked')), findsOneWidget);
      expect(find.byKey(const ValueKey('section-midi-import')), findsOneWidget);
      expect(find.byKey(const ValueKey('section-menu-delete')), findsOneWidget);
      expect(find.text('Move left'), findsNothing);
      expect(find.text('Move right'), findsNothing);
      expect(find.byKey(const ValueKey('section-menu-repeats')), findsNothing);
      await tapKey(tester, 'section-menu-rename');
      expect(find.byKey(const ValueKey('section-rename-field')), findsOneWidget);
      expect(band(tester).activeIdx, 1);
    });
  });

  group('tools row', () {
    editorTest('bars 1 / 2 / 4 / 8 / 16: shrinking keeps the notes, growing brings them back', (tester) async {
      await open(tester, [Section(id: 'A', name: 'Verse', bars: 4)..tracks['melody'] = TrackData(notes: [note(60, 0), note(67, 40), note(69, 56)])]);
      expect(tester.getSize(find.byKey(const ValueKey('section-tools'))).height, DesktopSectionTools.height);
      expect(tools(tester).bars, 4);
      for (final b in const [1, 2, 4, 8, 16]) {
        expect(find.byKey(ValueKey('section-tool-bars-$b')), findsOneWidget);
      }
      await tapKey(tester, 'section-tool-bars-2');
      expect(band(tester).sections[0].bars, 2);
      expect(find.byKey(const ValueKey('confirm-delete')), findsNothing, reason: 'no question: nothing is deleted');
      expect(band(tester).sections[0].tracks['melody']!.pitchNotes, hasLength(3), reason: 'notes past the end are kept');
      await tapKey(tester, 'section-tool-bars-16');
      expect(band(tester).sections[0].bars, 16);
      await tapKey(tester, 'section-tool-bars-4');
      expect([for (final n in band(tester).sections[0].tracks['melody']!.pitchNotes) n.step], [0, 40, 56]);
      expect(find.byKey(const ValueKey('top-song-settings')), findsNothing);
      expect(errors, isEmpty);
    });

    editorTest('repeats 1..8, duplicate after the section, and its title follows the selection', (tester) async {
      await open(tester, three());
      expect(tools(tester).name, 'Verse');
      expect(find.text('Section Verse'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('B')));
      await tester.pumpAndSettle();
      expect(tools(tester).name, 'Chorus');
      expect(tools(tester).repeats, 2);
      await tapKey(tester, 'section-tool-repeat-minus');
      expect(band(tester).sections[1].repeats, 1);
      await tapKey(tester, 'section-tool-repeat-minus'); // at the limit: nothing
      expect(band(tester).sections[1].repeats, 1);
      for (var i = 0; i < 9; i++) {
        await tapKey(tester, 'section-tool-repeat-plus');
      }
      expect(band(tester).sections[1].repeats, 8);
      // the wheel on a chip still changes its repeats
      tester.binding.handlePointerEvent(PointerScrollEvent(position: chip(tester, 'B').center, scrollDelta: const Offset(0, 20)));
      await tester.pumpAndSettle();
      expect(band(tester).sections[1].repeats, 7);

      await tapKey(tester, 'section-tool-duplicate');
      expect(band(tester).sections, hasLength(4));
      expect(ids(tester)[0], 'A');
      expect(ids(tester)[1], 'B');
      expect(ids(tester)[3], 'C');
      expect(band(tester).activeIdx, 2, reason: 'the copy, right after its source');
      expect(band(tester).sections[2].linkId, isNull, reason: 'an independent copy');
      expect(errors, isEmpty);
    });

    editorTest('delete: asks when the section has notes, at once when empty, off for the only section; undo brings it back', (tester) async {
      await open(tester, three());
      // Verse has notes
      await tapKey(tester, 'section-tool-delete');
      expect(find.byKey(const ValueKey('confirm-delete')), findsOneWidget);
      expect(find.textContaining('Delete section Verse?'), findsOneWidget);
      await tapKey(tester, 'confirm-delete-cancel');
      expect(ids(tester), ['A', 'B', 'C']);
      await tapKey(tester, 'section-tool-delete');
      await tapKey(tester, 'confirm-delete-ok');
      expect(ids(tester), ['B', 'C']);
      await ctrlZ(tester);
      expect(ids(tester), ['A', 'B', 'C']);
      expect(band(tester).sections[0].tracks['melody']!.pitchNotes, hasLength(4));
      // Outro is empty: no question
      await tester.tap(find.byKey(const ValueKey('C')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'section-tool-delete');
      expect(find.byKey(const ValueKey('confirm-delete')), findsNothing);
      expect(ids(tester), ['A', 'B']);
      // down to one section: delete is off
      await tester.tap(find.byKey(const ValueKey('B')));
      await tester.pumpAndSettle();
      await tapKey(tester, 'section-tool-delete');
      expect(ids(tester), ['A']);
      expect(tools(tester).canDelete, isFalse);
      expect(tester.widget<TextButton>(find.byKey(const ValueKey('section-tool-delete'))).onPressed, isNull);
      expect(errors, isEmpty);
    });

    for (final locale in const ['ko', 'en']) {
      editorTest('960x600 $locale: the row does not overflow and the zoom stays at its right end', (tester) async {
        await open(tester, three(), size: const Size(960, 600), locale: locale);
        final row = tester.getRect(find.byKey(const ValueKey('section-tools')));
        final zoomIn = tester.getRect(find.byKey(const ValueKey('timeline-zoom-in')));
        expect(zoomIn.right, lessThanOrEqualTo(row.right + .5));
        expect(tester.getSize(find.byKey(const ValueKey('timeline-zoom-in'))).width, greaterThanOrEqualTo(36));
        expect(errors, isEmpty);
        // the last tool is reachable by scrolling the row
        await tester.ensureVisible(find.byKey(const ValueKey('section-tool-delete')));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(const ValueKey('section-tool-delete'))).right, lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('timeline-zoom-out'))).left));
      });
    }

    editorTest('the edit view keeps the plain timeline header and the old band', (tester) async {
      await open(tester, three());
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSectionTools), findsNothing);
      expect(find.byType(SongSectionBand), findsNothing);
      expect(find.byType(DesktopSectionBand), findsOneWidget);
      expect(find.byKey(const ValueKey('timeline-fit-all')), findsOneWidget);
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).song, isNull);
    });
  });
}
