// ui-009 C (docs/specs/ui/ui-009-edit-view-grid.md): on desktop every pitched
// track opens on the side the user chose last, pads or grid, across tracks,
// songs and restarts (LoopPrefs.editSurface). A grid the program opened by
// itself stays on that one track and is not saved. Drums and the phone keep a
// side per track.
import 'dart:convert';
import 'dart:io';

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
import 'package:humming/looptap/widgets/desktop_section_band.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';
import '../support/desktop_view.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_edit_surface_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    LoopPrefs.instance.resetGridLayout();
    await root.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, {String id = 'one', bool desktop = true, Size size = const Size(1280, 720)}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4, velocity: 3)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        // a new key: a new editor, the way opening another song makes one
        key: ValueKey(id),
        value: _Store(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: id, title: id, bpm: 120, bars: 2, sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));
  String idOf(WidgetTester tester, TrackKind kind, {int nth = 0}) => lanes(tester).tracks.where((m) => m.kind == kind).elementAt(nth).id;
  Future<void> select(WidgetTester tester, String id) async {
    lanes(tester).onSelect(id);
    await tester.pumpAndSettle();
  }

  Future<void> side(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).first);
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
  }

  final pitchGrid = find.byKey(const ValueKey('pitch-grid-viewport'));
  Finder pads(String id) => find.byKey(ValueKey('pads-$id'));

  testWidgets('first run: pads. Grid chosen once = every pitched track, another song', (tester) async {
    await open(tester);
    final melody = idOf(tester, TrackKind.pitched);
    final bass = idOf(tester, TrackKind.bass);
    await select(tester, melody);
    expect(pads(melody), findsOneWidget);
    expect(pitchGrid, findsNothing);
    expect(LoopPrefs.instance.editSurface.value, 'pads');

    await side(tester, 'Grid');
    expect(pitchGrid, findsOneWidget);
    expect(LoopPrefs.instance.editSurface.value, 'grid');

    await select(tester, bass);
    expect(pitchGrid, findsOneWidget, reason: 'the bass opens on the grid too');
    expect(pads(bass), findsNothing);

    // another song
    await open(tester, id: 'two');
    await select(tester, idOf(tester, TrackKind.pitched));
    expect(pitchGrid, findsOneWidget);

    // and back to pads, from the bass: the melody follows
    await select(tester, idOf(tester, TrackKind.bass));
    await side(tester, 'Pads');
    expect(LoopPrefs.instance.editSurface.value, 'pads');
    await select(tester, idOf(tester, TrackKind.pitched));
    expect(pitchGrid, findsNothing);
    expect(pads(idOf(tester, TrackKind.pitched)), findsOneWidget);
  });

  testWidgets('drums and the sample pad are outside the memory: one screen, no switch (ui-010)', (tester) async {
    await open(tester);
    final drums = idOf(tester, TrackKind.drums);
    final melody = idOf(tester, TrackKind.pitched);
    await select(tester, drums);
    expect(find.text('Grid'), findsNothing, reason: 'no Pads | Grid switch on a drum track');
    expect(find.byKey(const ValueKey('drum-grid-lanes')), findsOneWidget);
    expect(LoopPrefs.instance.editSurface.value, 'pads');
    await select(tester, melody);
    expect(pitchGrid, findsNothing, reason: 'the melody is still on the saved side');
    expect(pads(melody), findsOneWidget);
    // the sample pad (the other drums-kind track): the same one screen (ui-010 C)
    final samplePad = lanes(tester).tracks.where((m) => m.kind == TrackKind.drums).elementAt(1).id;
    await select(tester, samplePad);
    expect(find.text('Grid'), findsNothing, reason: 'no Pads | Grid switch on the sample pad');
    expect(find.byKey(const ValueKey('drum-grid-lanes')), findsOneWidget);
    expect(LoopPrefs.instance.editSurface.value, 'pads', reason: 'a drums-kind track never changes the saved side');
    await select(tester, melody);
    expect(pitchGrid, findsNothing);
  });

  testWidgets('a grid the program opened stays on that track and is not saved', (tester) async {
    await open(tester);
    final melody = idOf(tester, TrackKind.pitched);
    final bass = idOf(tester, TrackKind.bass);
    // "see the velocity" on a quiet Solo track opens that track's grid
    lanes(tester).onToggleSolo!(melody);
    await tester.pumpAndSettle();
    tester.widget<DesktopSoloHeader>(find.byType(DesktopSoloHeader)).onOpenVelocity!(melody);
    await tester.pumpAndSettle();
    expect(pitchGrid, findsOneWidget);
    expect(LoopPrefs.instance.editSurface.value, 'pads');
    await select(tester, bass);
    expect(pitchGrid, findsNothing, reason: 'other pitched tracks still follow the saved side');
    await select(tester, melody);
    expect(pitchGrid, findsOneWidget, reason: 'the opened track keeps its grid');
    // the toggle on that track: from then on it follows the saved side
    await side(tester, 'Pads');
    expect(pitchGrid, findsNothing);
    await select(tester, bass);
    await side(tester, 'Grid');
    await select(tester, melody);
    expect(pitchGrid, findsOneWidget);
  });

  testWidgets('phone: a side per track, nothing saved', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    await showPhoneEdit(tester); // ui-020 D: a song with notes opens in the arrange view
    await side(tester, 'Grid');
    expect(LoopPrefs.instance.editSurface.value, 'pads');
    // a saved grid does not open the phone's tracks on the grid
    LoopPrefs.instance.editSurface.value = 'grid';
    await open(tester, id: 'two', desktop: false, size: const Size(844, 390));
    await showPhoneEdit(tester);
    expect(find.text('Pads'), findsWidgets);
    expect(find.byKey(const ValueKey('pitch-grid-viewport')), findsNothing);
    expect(find.byKey(const ValueKey('grid-phone-quick')), findsNothing);
  });

  group('saved', () {
    late Directory prefsRoot;
    setUp(() async {
      prefsRoot = await Directory.systemTemp.createTemp('humtrack_edit_surface_prefs_');
      LoopPrefs.rootOverride = prefsRoot;
    });
    tearDown(() async {
      LoopPrefs.rootOverride = null;
      LoopPrefs.instance.debugAllowReload();
      LoopPrefs.instance.resetGridLayout();
      await prefsRoot.delete(recursive: true);
    });

    test('editSurface: pads by default, saved, back after a restart; a bad value is ignored', () async {
      expect(LoopPrefs.instance.editSurface.value, 'pads');
      await LoopPrefs.instance.setEditSurface('grid');
      final file = File('${prefsRoot.path}/looptap/prefs.json');
      final saved = jsonDecode(await file.readAsString()) as Map;
      expect(saved['editSurface'], 'grid');
      LoopPrefs.instance.resetGridLayout();
      expect(LoopPrefs.instance.editSurface.value, 'pads');
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.editSurface.value, 'grid');

      LoopPrefs.instance.resetGridLayout();
      await file.writeAsString(jsonEncode({...saved, 'editSurface': 'roll'}));
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.editSurface.value, 'pads');
    });
  });
}
