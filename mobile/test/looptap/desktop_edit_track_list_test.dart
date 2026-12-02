// ui-009 A, B (docs/specs/ui/ui-009-edit-view-grid.md): the desktop edit
// view's track list is thin (a 28 px header and 23 px one-line rows, 26 with the gap, no
// timeline header / zoom / band / ruler / add-track row), opens with every
// track in view, and folds away with the button beside the split handle (the
// minimap chip then chooses the track). The arrange view is untouched.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_edit_track_list_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.editTracksFolded.value = false;
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    LoopPrefs.instance.editTracksFolded.value = false;
    await root.delete(recursive: true);
  });

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('arrangement.dart') || text.contains('desktop_workspace.dart')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Future<void> open(WidgetTester tester, {Size size = const Size(1280, 720), String locale = 'en', bool desktop = true, int repeats = 1}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2, repeats: repeats)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'thin', title: 'Thin', bpm: 120, bars: 2, sections: [sec, Section(id: 'B', name: 'B', bars: 4)])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));
  double listHeight(WidgetTester tester) => tester.getSize(find.byKey(const ValueKey('edit-timeline'))).height;
  final list = find.byKey(const ValueKey('edit-timeline'));
  final fold = find.byKey(const ValueKey('edit-tracks-fold'));

  Future<void> toGrid(WidgetTester tester) async {
    await editTrack(tester, 'melody');
    await tester.pumpAndSettle();
    final grid = find.textContaining(RegExp(r'^(Grid|그리드)$'));
    if (find.byKey(const ValueKey('pitch-grid-viewport')).evaluate().isEmpty && grid.evaluate().isNotEmpty) {
      await tester.tap(grid.first);
      await tester.pumpAndSettle();
    }
  }

  editorTest('1280x720: a 28 px header and 23 px one-line rows (26 with the gap), every track in view, no old chrome', (tester) async {
    await open(tester);
    await toGrid(tester);
    final tracks = lanes(tester).tracks;
    expect(tracks, hasLength(6));
    expect(tester.getSize(find.byKey(const ValueKey('arrangement-thin-header'))).height, 28);
    for (final m in tracks) {
      final row = tester.getRect(find.byKey(ValueKey('track-label-${m.id}')));
      expect(row.height, 23, reason: m.id);
      expect(row.bottom, lessThanOrEqualTo(tester.getRect(list).bottom), reason: '${m.id} is in view');
    }
    expect(listHeight(tester), 6 + 28 + 6 * 26);
    // one line: the name, then the instrument on the same line
    final name = tester.getRect(find.byKey(const ValueKey('track-name-melody')));
    final instrument = tester.getRect(find.descendant(of: find.byKey(const ValueKey('track-label-melody')), matching: find.text(lanes(tester).instrumentNames['melody']!)));
    expect(instrument.left, greaterThan(name.right));
    expect((instrument.center.dy - name.center.dy).abs(), lessThan(3));
    // the section in one chip, not a button
    expect(find.descendant(of: find.byKey(const ValueKey('edit-section-chip')), matching: find.text('A · 2 bars')), findsOneWidget);
    // a chip as wide as its words, at the left of the lanes (not a band over them)
    final chip = tester.getRect(find.byKey(const ValueKey('edit-section-chip')));
    expect(chip.width, lessThan(160));
    expect(chip.left, closeTo(tester.getRect(find.byKey(const ValueKey('track-label-melody'))).right, 12));
    // gone from the edit view
    for (final key in const ['timeline-zoom-in', 'timeline-zoom-out', 'timeline-fit-all', 'timeline-fit-loop', 'timeline-scroll', 'timeline-ruler', 'section-add', 'song-section-band', 'desktop-section-band']) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    expect(find.text('Timeline'), findsNothing);
    expect(lanes(tester).onAddTrack, isNull, reason: 'no add-track row under the list');
    expect(lanes(tester).song, isNull);
    expect(lanes(tester).visible.length, 32, reason: 'the section over the whole width');
    // the grid: at least 15 rows of 24 px... its viewport is tall enough
    final grid = tester.getSize(find.byKey(const ValueKey('pitch-grid-viewport')));
    debugPrint('[ui-009] 1280x720 edit view: track list ${listHeight(tester)} px, grid viewport ${grid.height.toStringAsFixed(1)} px');
    expect(grid.height, greaterThanOrEqualTo(15 * 20));
    expect(errors, isEmpty);
  });

  editorTest('the header: Tracks, restart, add (opens the track cards); a repeated section shows its repeats', (tester) async {
    await open(tester, repeats: 3);
    await toGrid(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('arrangement-thin-header')), matching: find.text('Tracks')), findsOneWidget);
    expect(find.byKey(const ValueKey('audition-restart')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('edit-section-chip')), matching: find.text('A · 2 bars ×3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('edit-add-track')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-track-cards')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add-track-bass')));
    await tester.pumpAndSettle();
    expect(lanes(tester).tracks, hasLength(7));
    expect(listHeight(tester), 6 + 28 + 7 * 26, reason: 'the list grows with the new track');
    expect(errors, isEmpty);
  });

  editorTest('the handle: 1:1 between one row and every track; double-click = every track; kept across views', (tester) async {
    await open(tester);
    await toGrid(tester);
    const full = 6 + 28 + 6 * 26.0, one = 6 + 28 + 26.0;
    final handle = find.byType(DesktopSplitHandle);
    expect(tester.getSize(handle).height, DesktopSplitHandle.height);
    final g = await tester.startGesture(tester.getRect(handle).centerLeft + const Offset(40, 0), kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(0, -50));
    await tester.pump();
    expect(listHeight(tester), full - 50);
    await g.moveBy(const Offset(0, -500));
    await tester.pump();
    expect(listHeight(tester), one, reason: 'never shorter than one row');
    await g.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(listHeight(tester), one + 30, reason: 'turns back at once');
    await g.moveBy(const Offset(0, 900));
    await tester.pump();
    expect(listHeight(tester), full, reason: 'never taller than every track: more would be empty');
    await g.moveBy(const Offset(0, -80));
    await g.up();
    await tester.pumpAndSettle();
    expect(listHeight(tester), full - 80);
    // kept while the editor is open
    await showArrange(tester);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSectionTools), findsOneWidget, reason: 'the arrange view keeps its own timeline');
    expect(tester.getSize(find.byKey(const ValueKey('track-label-melody'))).height, 64);
    await showEdit(tester);
    await tester.pumpAndSettle();
    expect(listHeight(tester), full - 80);
    expect(errors, isEmpty);
  });

  editorTest('960x600: the list never takes the grid\\u0027s share', (tester) async {
    await open(tester, size: const Size(960, 600));
    await toGrid(tester);
    final handle = tester.getRect(find.byType(DesktopSplitHandle));
    expect(600 - handle.bottom, greaterThanOrEqualTo(200), reason: 'tool row + grid keep 200 px');
    expect(listHeight(tester), lessThanOrEqualTo(6 + 28 + 6 * 26));
    expect(errors, isEmpty);
  });

  group('fold (ui-009 B)', () {
    for (final (locale, hide, show) in const [('ko', '트랙 목록 접기', '트랙 목록 펼치기'), ('en', 'Hide the track list', 'Show the track list')]) {
      editorTest('$locale: the button folds the list away and brings it back; the grid takes the room', (tester) async {
        await open(tester, locale: locale);
        await toGrid(tester);
        expect(tester.getSize(fold), const Size(30, 16));
        expect(tester.widget<Tooltip>(find.ancestor(of: fold, matching: find.byType(Tooltip)).first).message, hide);
        final before = tester.getSize(find.byKey(const ValueKey('pitch-grid-viewport'))).height;
        await tester.tap(fold);
        await tester.pumpAndSettle();
        expect(list, findsNothing);
        expect(LoopPrefs.instance.editTracksFolded.value, isTrue);
        expect(find.byKey(const ValueKey('timeline-minimap')), findsOneWidget, reason: 'the minimap row stays');
        expect(tester.widget<Tooltip>(find.ancestor(of: fold, matching: find.byType(Tooltip)).first).message, show);
        expect(tester.getSize(find.byKey(const ValueKey('pitch-grid-viewport'))).height, closeTo(before + 6 + 28 + 6 * 26, 1));
        await tester.tap(fold);
        await tester.pumpAndSettle();
        expect(list, findsOneWidget);
        expect(LoopPrefs.instance.editTracksFolded.value, isFalse);
        expect(errors, isEmpty);
      });
    }

    editorTest('folded: the minimap chip lists the tracks and switches; dragging the handle down opens the list', (tester) async {
      LoopPrefs.instance.editTracksFolded.value = true;
      await open(tester);
      await toGrid(tester);
      expect(list, findsNothing, reason: 'opens folded when it was left folded');
      await tester.tap(find.byKey(const ValueKey('minimap-arrange')));
      await tester.pumpAndSettle();
      for (final id in const ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal']) {
        expect(find.byKey(ValueKey('edit-track-pick-$id')), findsOneWidget, reason: id);
      }
      expect(find.byType(SongSectionBand), findsNothing, reason: 'still the edit view');
      await tester.tap(find.byKey(const ValueKey('edit-track-pick-bass')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('minimap-label'))).data, contains('Bass'));
      // the handle opens it again
      final g = await tester.startGesture(tester.getRect(find.byType(DesktopSplitHandle)).centerLeft + const Offset(40, 0), kind: PointerDeviceKind.mouse);
      await g.moveBy(const Offset(0, 12));
      await g.up();
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      expect(LoopPrefs.instance.editTracksFolded.value, isFalse);
      expect(lanes(tester).activeId, 'bass');
      expect(errors, isEmpty);
    });

    editorTest('unfolded: the minimap chip still goes to the arrange view', (tester) async {
      await open(tester);
      await toGrid(tester);
      await tester.tap(find.byKey(const ValueKey('minimap-arrange')));
      await tester.pumpAndSettle();
      expect(find.byType(SongSectionBand), findsOneWidget);
    });
  });

  group('saved', () {
    late Directory prefsRoot;
    setUp(() async {
      prefsRoot = await Directory.systemTemp.createTemp('humtrack_edit_list_prefs_');
      LoopPrefs.rootOverride = prefsRoot;
    });
    tearDown(() async {
      LoopPrefs.rootOverride = null;
      LoopPrefs.instance.debugAllowReload();
      LoopPrefs.instance.resetGridLayout();
      await prefsRoot.delete(recursive: true);
    });

    test('editTracksFolded: default open, saved, back after a restart', () async {
      expect(LoopPrefs.instance.editTracksFolded.value, isFalse);
      await LoopPrefs.instance.setEditTracksFolded(true);
      final saved = jsonDecode(await File('${prefsRoot.path}/looptap/prefs.json').readAsString()) as Map;
      expect(saved['editTracksFolded'], isTrue);
      LoopPrefs.instance.resetGridLayout();
      expect(LoopPrefs.instance.editTracksFolded.value, isFalse);
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.editTracksFolded.value, isTrue);
    });
  });

  editorTest('phone keeps its track list', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    await showPhoneArrange(tester); // ui-020: the track rows are in the arrange view
    expect(find.byKey(const ValueKey('arrangement-thin-header')), findsNothing);
    expect(fold, findsNothing);
    expect(lanes(tester).onAddTrack, isNotNull);
  });
}
