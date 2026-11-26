// ui-011 D, E (docs/specs/ui/ui-011-inspector.md): the desktop editor shows
// no play-chance tools (Notes tab line, the velocity lane's switch, the
// shortcut list) and says "강약", never "세기". The stored chance is kept as
// it is (it still plays: note_chance_test.dart / drum tests cover playback).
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
import 'package:humming/looptap/widgets/shortcut_help.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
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
  late Directory root;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_no_chance_');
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

  Future<void> open(WidgetTester tester, {required String locale, required String track}) async {
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4, velocity: 100, chance: .5)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100, chance: .5)]);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'kept', title: 'Kept', bpm: 120, bars: 2, key: 'C', scale: 'major', sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, track);
    await tester.pumpAndSettle();
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  Future<void> pickAll(WidgetTester tester, String lane) async {
    await tester.tap(k(lane), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  /// No text on screen says chance ("확률" / "chance"), in any widget.
  void noChanceWord() {
    expect(find.textContaining('확률'), findsNothing);
    expect(find.textContaining(RegExp('chance', caseSensitive: false)), findsNothing);
  }

  for (final locale in const ['ko', 'en']) {
    testWidgets('$locale piano roll: no chance line, no lane switch; the lane and its fold row say "강약"; the stored chance stays', (tester) async {
      await open(tester, locale: locale, track: 'melody');
      final ko = locale == 'ko';
      expect(tester.widget<StepGrid>(find.byType(StepGrid)).showChance, isFalse);
      await tester.tap(k('note-select'));
      await tester.pumpAndSettle();
      await pickAll(tester, 'pitch-grid-viewport');
      expect(k('grid-notes-tab'), findsOneWidget);
      await tester.tap(k('note-more'));
      await tester.pumpAndSettle();
      expect(k('note-chance'), findsNothing);
      noChanceWord();
      // the folded row, then the lane itself
      expect(find.descendant(of: k('velocity-lane-fold'), matching: find.text(ko ? '강약' : 'Velocity')), findsOneWidget);
      await tester.tap(k('velocity-lane-fold'));
      await tester.pumpAndSettle();
      expect(k('velocity-lane'), findsOneWidget);
      expect(k('velocity-lane-chance'), findsNothing);
      expect(tester.widget<Text>(k('velocity-lane-velocity')).data, ko ? '강약' : 'Velocity');
      noChanceWord();
      // an edit keeps the stored chance
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      final note = tester.widget<StepGrid>(find.byType(StepGrid)).notes.single;
      expect(note.startSteps, 1, reason: 'the edit happened');
      expect(note.chance, .5, reason: 'the chance is kept');
    });

    testWidgets('$locale drum grid: no chance, "강약" for the lane and the Notes tab, never "세기"', (tester) async {
      await open(tester, locale: locale, track: 'drums');
      final ko = locale == 'ko';
      await tester.tap(find.text(ko ? '그리드' : 'Grid'));
      await tester.pumpAndSettle();
      expect(tester.widget<DrumGrid>(find.byType(DrumGrid)).showChance, isFalse);
      await tester.tap(k('drum-select-mode'));
      await tester.pumpAndSettle();
      await pickAll(tester, 'drum-grid-lanes');
      await tester.tap(k('inspector-tab-notes'));
      await tester.pumpAndSettle();
      await tester.tap(k('drum-more'));
      await tester.pumpAndSettle();
      expect(k('drum-chance'), findsNothing);
      expect(k('drum-lane-chance'), findsNothing);
      if (k('drum-velocity-lane').evaluate().isNotEmpty) {
        expect(tester.widget<Text>(k('drum-lane-heading')).data, ko ? '강약' : 'Velocity');
      }
      noChanceWord();
      expect(find.textContaining('세기'), findsNothing);
      expect(tester.widget<DrumGrid>(find.byType(DrumGrid)).notes.single.chance, .5);
    });
  }

  test('the shortcut list has no chance entry', () {
    for (final locale in const ['ko', 'en']) {
      final l = lookupL10n(Locale(locale));
      for (final s in kEditShortcuts) {
        final name = s.label(l);
        expect(name.contains('확률') || name.toLowerCase().contains('chance'), isFalse, reason: name);
      }
    }
  });
}
