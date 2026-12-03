// ui-007 E (docs/specs/ui/ui-007-top-bar-mixer.md "E. 키"): the desktop
// editor's key window picks first and applies with a button, can move every
// pitched note to the new key, and the key + notes come back with one undo.
// Phones keep the instant pick.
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
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  Song? lastSaved;
  @override
  Future<void> upsert(Song song) async => lastSaved = song;
  @override
  bool get loaded => true;
}

const _melody = [69, 72, 76, 70]; // A4 C5 E5 and A#4 (off the A minor scale)
const _bass = [45, 40];

void main() {
  late Directory root;
  late _Store store;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_key_window_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    store = _Store();
    LoopPrefs.instance.metro.value = false;
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  PitchNote note(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2);

  /// Verse (melody, bass, drums), a linked copy of it, and an Outro of its own.
  Song song({String scale = 'minor'}) {
    final verse = Section(id: 'A', name: 'Verse', bars: 2, linkId: 'L')
      ..tracks['melody'] = TrackData(notes: [for (final (i, m) in _melody.indexed) note(m, i * 4)])
      ..tracks['bass'] = TrackData(notes: [for (final (i, m) in _bass.indexed) note(m, i * 8)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 90), DrumNote(kind: 'snare', step: 4, velocity: 80)]);
    final again = Section.linkedTo(verse, id: 'B', name: 'Verse again');
    final outro = Section(id: 'C', name: 'Outro', bars: 2)..tracks['melody'] = TrackData(notes: [note(69, 0)]);
    return Song(id: 'key-window', title: 'Key window', bpm: 120, bars: 2, key: 'A', scale: scale, sections: [verse, again, outro]);
  }

  /// Ahem glyphs overflow fixed-width labels elsewhere in the editor: those
  /// reports are filtered, everything else still fails the test.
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

  Future<void> open(WidgetTester tester, Song song, {bool desktop = true, String locale = 'en', Size size = const Size(1280, 720)}) async {
    EditScreen.debugDesktopOverride = desktop;
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Song> saved(WidgetTester tester) async {
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).save();
    await tester.pumpAndSettle();
    return store.lastSaved!;
  }

  List<int> midis(Song s, int section, String track) => [for (final n in s.sections[section].tracks[track]!.pitchNotes) n.midi];
  List<String> drums(Song s) => [for (final n in s.sections[0].tracks['drums']!.drumNotes) '${n.kind}@${n.step}'];
  List<int> moved(List<int> from, String root, String scale) => [for (final m in from) moveToKey(m, 'A', 'minor', root, scale)];

  final sheet = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_KeySheet');
  Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
  final apply = find.byKey(const ValueKey('key-apply'));
  DesktopTopBar top(WidgetTester tester) => tester.widget<DesktopTopBar>(find.byType(DesktopTopBar));

  Future<void> openKey(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('top-key')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
  }

  /// The test font is wider than the real one, so the window's last row can
  /// sit below its scroll edge here: bring the button into view first.
  Future<void> tapApply(WidgetTester tester) async {
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String text) async {
    await tester.tap(inSheet(text));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  editorTest('picking changes nothing until the button; the button names both keys and is off while unchanged', (tester) async {
    await open(tester, song());
    await openKey(tester);
    expect(tester.widget<FilledButton>(apply).onPressed, isNull, reason: 'nothing picked yet');
    expect(inSheet("Only in-key notes show on the pads — you can't play a wrong note."), findsNothing);
    await pick(tester, 'C');
    expect(top(tester).keyLabel, 'A Minor', reason: 'a pick alone does not change the key');
    await pick(tester, 'Major');
    expect(top(tester).keyLabel, 'A Minor');
    expect(find.descendant(of: apply, matching: find.text('Change A Minor → C Major')), findsOneWidget);
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
    // back to the current key: off again
    await pick(tester, 'A');
    await pick(tester, 'Minor');
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    // cancel leaves everything
    await pick(tester, 'D');
    await tester.ensureVisible(find.byKey(const ValueKey('key-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('key-cancel')));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    final s = await saved(tester);
    expect((s.key, s.scale), ('A', 'minor'));
    expect(midis(s, 0, 'melody'), _melody);
  });

  editorTest('apply with "move my notes" on: every pitched track moves once, drums stay, one undo brings key and notes back', (tester) async {
    await open(tester, song());
    await openKey(tester);
    await pick(tester, 'C');
    await pick(tester, 'Major');
    await tapApply(tester);
    expect(sheet, findsNothing);
    expect(top(tester).keyLabel, 'C Major');

    var s = await saved(tester);
    expect((s.key, s.scale), ('C', 'major'));
    expect(midis(s, 0, 'melody'), moved(_melody, 'C', 'major'));
    expect(midis(s, 0, 'melody'), isNot(_melody));
    expect(midis(s, 0, 'bass'), moved(_bass, 'C', 'major'));
    expect(midis(s, 1, 'melody'), moved(_melody, 'C', 'major'), reason: 'the linked copy shares the notes: moved once, not twice');
    expect(midis(s, 2, 'melody'), moved([69], 'C', 'major'), reason: 'every section');
    expect(drums(s), ['kick@0', 'snare@4']);
    for (final n in s.sections[0].tracks['melody']!.pitchNotes) {
      expect(n.freq, closeTo(midiToFreq(n.midi), 1e-9));
    }

    await press(tester, LogicalKeyboardKey.keyZ);
    expect(top(tester).keyLabel, 'A Minor');
    s = await saved(tester);
    expect((s.key, s.scale), ('A', 'minor'));
    expect(midis(s, 0, 'melody'), _melody);
    expect(midis(s, 0, 'bass'), _bass);
    expect(midis(s, 1, 'melody'), _melody);
    expect(midis(s, 2, 'melody'), [69]);
    expect(top(tester).canUndo, isFalse, reason: 'one undo step');

    await press(tester, LogicalKeyboardKey.keyZ, shift: true);
    s = await saved(tester);
    expect((s.key, s.scale), ('C', 'major'));
    expect(midis(s, 0, 'melody'), moved(_melody, 'C', 'major'));
  });

  editorTest('apply with the check off: only the key changes', (tester) async {
    await open(tester, song());
    await openKey(tester);
    await pick(tester, 'D');
    await tester.tap(find.byKey(const ValueKey('key-move-notes')));
    await tester.pumpAndSettle();
    await tapApply(tester);
    final s = await saved(tester);
    expect((s.key, s.scale), ('D', 'minor'));
    expect(midis(s, 0, 'melody'), _melody);
    expect(midis(s, 0, 'bass'), _bass);
    // the check is on again the next time the window opens
    await openKey(tester);
    await pick(tester, 'E');
    await tapApply(tester);
    expect(midis(await saved(tester), 0, 'melody'), [for (final m in _melody) moveToKey(m, 'D', 'minor', 'E', 'minor')]);
  });

  editorTest('desktop names the chromatic scale; Korean picks 로 / 으로 by the scale', (tester) async {
    await open(tester, song(scale: 'chromatic'), locale: 'ko');
    expect(top(tester).keyLabel, 'A 크로매틱');
    await openKey(tester);
    expect(inSheet('크로매틱'), findsOneWidget);
    expect(inSheet('chromatic'), findsNothing);
    await pick(tester, '펜타토닉');
    expect(find.descendant(of: apply, matching: find.text('A 크로매틱 → A 펜타토닉으로 바꾸기')), findsOneWidget);
    await pick(tester, '메이저');
    expect(find.descendant(of: apply, matching: find.text('A 크로매틱 → A 메이저로 바꾸기')), findsOneWidget);
    final l = lookupL10n(const Locale('ko'));
    expect(l.keyApply('A 마이너', 'C 도리안', 'dorian'), 'A 마이너 → C 도리안으로 바꾸기');
    expect(l.keyApply('A 마이너', 'C 크로매틱', 'chromatic'), 'A 마이너 → C 크로매틱으로 바꾸기');
    expect(l.keyApply('A 메이저', 'C 마이너', 'minor'), 'A 메이저 → C 마이너로 바꾸기');
  });

  editorTest('phone keeps the instant pick and its hint; the scale has the same name as on the desktop (ui-027)', (tester) async {
    await open(tester, song(scale: 'chromatic'), desktop: false, size: const Size(844, 390));
    // ui-020 A: the key is a chip in the phone top bar
    await tester.tap(find.byKey(const ValueKey('phone-key')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(apply, findsNothing);
    expect(find.byKey(const ValueKey('key-move-notes')), findsNothing);
    expect(inSheet("Only in-key notes show on the pads — you can't play a wrong note."), findsOneWidget);
    expect(inSheet('Chromatic'), findsOneWidget);
    expect(inSheet('chromatic'), findsNothing);
    await pick(tester, 'C');
    final s = await saved(tester);
    expect(s.key, 'C', reason: 'applied by the pick itself');
    expect(midis(s, 0, 'melody'), _melody, reason: 'the phone sheet never moves notes');
  });
}
