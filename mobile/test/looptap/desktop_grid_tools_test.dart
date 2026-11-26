// ui-009 D, E (docs/specs/ui/ui-009-edit-view-grid.md): the desktop grid's
// tool row. Three tools as icons (add · select · erase, one on), "one note |
// chord" beside Add, the picked count and copy only with notes picked, paste
// only while something is copied, and at the right end the "Key" button (a
// popover with the two key switches) and the primary "Hum".
// ui-009 I: the Notes tab is one 40 px line per item (its name in the left
// 52 px, the buttons right of it).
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

PitchNote _n(int midi, int step, {int dur = 2}) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 100);

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_grid_tools_');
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

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(1280, 720),
    String locale = 'en',
    String key = 'C',
    String scale = 'major',
    List<PitchNote>? melody,
  }) async {
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)..tracks['melody'] = TrackData(notes: melody ?? [_n(60, 0), _n(64, 8)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'tools', title: 'Tools', bpm: 120, bars: 2, key: key, scale: scale, sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, 'melody');
    await tester.pumpAndSettle();
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('edit_screen.dart') && text.contains('overflowed')) errors.add(text);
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
  bool on(WidgetTester tester, String key) => tester.widget<TextButton>(k(key)).style?.backgroundColor?.resolve({}) != null;

  /// Screen point of [step] on [midi]'s row.
  Future<Offset> at(WidgetTester tester, double step, int midi) async {
    final ladder = grid(tester).ladder.reversed.toList();
    final row = ladder.indexWhere((r) => r.midi == midi);
    expect(row, isNonNegative, reason: 'row $midi shown');
    final scroll = tester.widget<SingleChildScrollView>(k('pitch-grid-viewport')).controller!;
    var lane = tester.getRect(k('pitch-grid-lane'));
    final vp = tester.getRect(k('pitch-grid-viewport'));
    final rowH = lane.height / ladder.length;
    scroll.jumpTo(((row + .5) * rowH - vp.height / 2).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
    await tester.pump();
    lane = tester.getRect(k('pitch-grid-lane'));
    final v = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).view!.view;
    return Offset(lane.left + (step - v.start) / v.length * lane.width, lane.top + (row + .5) * rowH);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: three tools, one on, named by their tooltips; no area tool, no scale-snap button', (tester) async {
      await open(tester, locale: locale);
      final names = locale == 'ko' ? ['넣기', '고르기', '지우기'] : ['Add', 'Select', 'Erase'];
      const keys = ['note-draw', 'note-select', 'note-erase'];
      for (var i = 0; i < 3; i++) {
        expect(tester.getSize(k(keys[i])), const Size(36, 30));
        expect(find.ancestor(of: k(keys[i]), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == names[i])), findsOneWidget, reason: names[i]);
        expect(find.descendant(of: k(keys[i]), matching: find.byType(Text)), findsNothing, reason: 'an icon, no label');
      }
      expect([for (final key in keys) on(tester, key)], [true, false, false], reason: 'opens on Add');
      for (final gone in const ['note-area', 'note-scale-snap', 'note-copy', 'note-paste', 'grid-picked-count']) {
        expect(k(gone), findsNothing, reason: gone);
      }
      // the tools sit left to right in one group, right of Pads | Grid
      expect(tester.getRect(k('note-draw')).right, tester.getRect(k('note-select')).left);
      expect(tester.getRect(k('note-select')).right, tester.getRect(k('note-erase')).left);
      await tap(tester, 'note-select');
      expect([for (final key in keys) on(tester, key)], [false, true, false]);
      await tap(tester, 'note-erase');
      expect([for (final key in keys) on(tester, key)], [false, false, true]);
      await tap(tester, 'note-draw');
      expect([for (final key in keys) on(tester, key)], [true, false, false]);
      // the primary button says "허밍"; the tooltip keeps the full name
      expect(find.descendant(of: k('desktop-hum'), matching: find.text(locale == 'ko' ? '허밍' : 'Hum')), findsOneWidget);
      expect(errors, isEmpty);
    });
  }

  editorTest('"one note | chord" only with Add; Chord places the chord, right click opens the chord types', (tester) async {
    await open(tester);
    expect(find.descendant(of: k('grid-add-single'), matching: find.text('Note')), findsOneWidget);
    expect(find.descendant(of: k('grid-chord-stamp'), matching: find.text('Chord')), findsOneWidget);
    expect([on(tester, 'grid-add-single'), on(tester, 'grid-chord-stamp')], [true, false]);
    await tap(tester, 'grid-chord-stamp');
    expect([on(tester, 'grid-add-single'), on(tester, 'grid-chord-stamp')], [false, true]);
    await tap(tester, 'grid-chord-stamp');
    expect(on(tester, 'grid-chord-stamp'), isTrue, reason: 'a second press keeps Chord (it is a switch of two)');
    final before = grid(tester).notes.length;
    await tester.tapAt(await at(tester, 20.5, 60));
    await tester.pumpAndSettle();
    expect(grid(tester).notes.length, greaterThan(before + 1), reason: 'a chord, not one note');
    // right click: the chord type sheet
    await tester.tap(k('grid-chord-stamp'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('chord-type-')), findsWidgets);
    Navigator.of(tester.element(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('chord-type-')).first)).pop();
    await tester.pumpAndSettle();
    await tap(tester, 'grid-add-single');
    final n = grid(tester).notes.length;
    await tester.tapAt(await at(tester, 26.5, 60));
    await tester.pumpAndSettle();
    expect(grid(tester).notes.length, n + 1, reason: 'one note again');
    // Select / Erase: the switch is gone, Add brings it back as it was
    await tap(tester, 'note-select');
    expect(k('grid-add-single'), findsNothing);
    expect(k('grid-chord-stamp'), findsNothing);
    await tap(tester, 'note-erase');
    expect(k('grid-add-single'), findsNothing);
    await tap(tester, 'note-draw');
    expect(on(tester, 'grid-add-single'), isTrue);
  });

  editorTest('the picked count and Copy only with notes picked; Paste only while something is copied', (tester) async {
    await open(tester, locale: 'ko');
    await tap(tester, 'note-select');
    expect(k('grid-picked-count'), findsNothing);
    expect(k('note-copy'), findsNothing);
    expect(k('note-paste'), findsNothing);
    expect(k('note-selection-status'), findsOneWidget, reason: 'the hint while nothing is picked');
    await tester.tapAt(await at(tester, .5, 60));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('desktop-tool-row'), matching: find.text('1개 고름')), findsOneWidget);
    expect(k('note-selection-status'), findsNothing);
    expect(k('note-copy'), findsOneWidget);
    expect(k('note-paste'), findsNothing, reason: 'nothing copied yet');
    await tap(tester, 'note-copy');
    expect(k('note-paste'), findsOneWidget);
    // nothing picked: the count and Copy go, Paste stays (something is copied)
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(k('grid-picked-count'), findsNothing);
    expect(k('note-copy'), findsNothing);
    expect(k('note-paste'), findsOneWidget);
    // also with the other tools
    await tap(tester, 'note-draw');
    expect(k('note-paste'), findsOneWidget);
    await tap(tester, 'note-erase');
    expect(k('note-paste'), findsOneWidget);
    final before = grid(tester).notes.length;
    await tap(tester, 'note-paste');
    expect(grid(tester).notes.length, before + 1);
  });

  group('the Key button', () {
    editorTest('a popover with two switches that apply at once and stay open; Esc and the button close it', (tester) async {
      await open(tester, locale: 'ko');
      expect(k('grid-in-key-only'), findsNothing, reason: 'in the popover, not in the row');
      expect(find.descendant(of: k('grid-key'), matching: find.text('키')), findsOneWidget);
      await tap(tester, 'grid-key');
      expect(k('grid-key-popover'), findsOneWidget);
      expect(find.text('키 안의 음만 보기'), findsOneWidget);
      expect(find.text('C 메이저에 없는 줄을 숨겨요'), findsOneWidget);
      expect(find.text('키에 맞춰 넣기'), findsOneWidget);
      expect(find.text('키 밖의 음은 가까운 음으로 옮겨요'), findsOneWidget);
      bool sw(String key) => tester.widget<Switch>(find.descendant(of: k(key), matching: find.byType(Switch))).value;
      expect([sw('grid-in-key-only'), sw('grid-scale-snap')], [true, false], reason: 'the saved values');

      // only notes in the key: off = every row, at once, the popover stays
      expect(grid(tester).ladder.length, lessThan(128));
      await tap(tester, 'grid-in-key-only');
      expect(LoopPrefs.instance.gridInKeyOnly.value, isFalse);
      expect(grid(tester).ladder.length, 128);
      expect(k('grid-key-popover'), findsOneWidget);
      expect(sw('grid-in-key-only'), isFalse);
      // snap to the key: the old Scale snap
      await tap(tester, 'grid-scale-snap');
      expect(LoopPrefs.instance.scaleSnap.value, isTrue);
      expect(sw('grid-scale-snap'), isTrue);
      expect(k('grid-key-popover'), findsOneWidget);
      // the switch itself works too
      await tester.tap(find.descendant(of: k('grid-scale-snap'), matching: find.byType(Switch)));
      await tester.pumpAndSettle();
      expect(LoopPrefs.instance.scaleSnap.value, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(k('grid-key-popover'), findsNothing, reason: 'Esc');
      await tap(tester, 'grid-key');
      expect(k('grid-key-popover'), findsOneWidget);
      await tap(tester, 'grid-key');
      expect(k('grid-key-popover'), findsNothing, reason: 'the button again');
      await tap(tester, 'grid-key');
      await tester.tapAt(const Offset(300, 20));
      await tester.pumpAndSettle();
      expect(k('grid-key-popover'), findsNothing, reason: 'a click outside');
      expect(errors, isEmpty);
    });

    editorTest('"snap to the key" = the old Scale snap: an out-of-key row lands on the nearest key pitch', (tester) async {
      LoopPrefs.instance.gridInKeyOnly.value = false; // every row, no in-key drawing
      await open(tester, melody: [_n(60, 0)]);
      await tester.tapAt(await at(tester, 8.5, 61)); // C#, both switches off
      await tester.pumpAndSettle();
      expect(grid(tester).notes.where((n) => n.startSteps == 8).single.midi, 61, reason: 'off: the pitch that was clicked');
      await tap(tester, 'grid-key');
      await tap(tester, 'grid-scale-snap');
      await tap(tester, 'grid-key');
      await tester.tapAt(await at(tester, 16.5, 61));
      await tester.pumpAndSettle();
      expect(grid(tester).notes.where((n) => n.startSteps == 16).single.midi, 60, reason: 'C# -> C (ties go down)');
    });

    editorTest('the button looks on while either switch is on', (tester) async {
      await open(tester);
      Color border() => ((tester.widget<Container>(find.descendant(of: k('grid-key'), matching: find.byType(Container)).first).decoration! as BoxDecoration).border! as Border).top.color;
      expect(border(), LT_LIME, reason: 'only-in-key is on by default');
      await tap(tester, 'grid-key');
      await tap(tester, 'grid-in-key-only');
      await tap(tester, 'grid-key');
      expect(border(), isNot(LT_LIME), reason: 'both off');
      await tap(tester, 'grid-key');
      await tap(tester, 'grid-scale-snap');
      await tap(tester, 'grid-key');
      expect(border(), LT_LIME, reason: 'snap on');
    });

    editorTest('chromatic: the button is off, says why, opens nothing; the saved switches are untouched', (tester) async {
      LoopPrefs.instance.scaleSnap.value = true;
      await open(tester, scale: 'chromatic', locale: 'ko');
      expect(k('grid-key'), findsOneWidget);
      expect(find.ancestor(of: k('grid-key'), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == '크로매틱에서는 모든 음이 키 안에 있어요')), findsOneWidget);
      await tap(tester, 'grid-key');
      expect(k('grid-key-popover'), findsNothing);
      expect(grid(tester).ladder.length, 128);
      expect(LoopPrefs.instance.gridInKeyOnly.value, isTrue);
      expect(LoopPrefs.instance.scaleSnap.value, isTrue);
    });

    editorTest('pads and drum tracks have no Key button', (tester) async {
      await open(tester);
      await tester.tap(find.text('Pads'));
      await tester.pumpAndSettle();
      expect(k('grid-key'), findsNothing);
      expect(k('desktop-hum'), findsOneWidget);
      final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
      lanes.onSelect(lanes.tracks.firstWhere((m) => m.kind == TrackKind.drums).id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grid'));
      await tester.pumpAndSettle();
      expect(k('grid-key'), findsNothing);
    });
  });

  for (final locale in const ['ko', 'en']) {
    editorTest('960x600 $locale: the row fits; Key and Hum stay at the right end inside the window', (tester) async {
      await open(tester, size: const Size(960, 600), locale: locale);
      await tap(tester, 'note-select');
      await tester.tapAt(await at(tester, .5, 60));
      await tester.pumpAndSettle();
      await tap(tester, 'note-copy');
      final row = tester.getRect(k('desktop-tool-row'));
      expect(row.height, 40);
      final hum = tester.getRect(k('desktop-hum')), key = tester.getRect(k('grid-key'));
      expect(hum.right, lessThanOrEqualTo(row.right));
      expect(key.right, lessThan(hum.left));
      expect(tester.getRect(k('note-paste')).right, lessThanOrEqualTo(key.left), reason: 'the tools scroll under nothing');
      expect(errors, isEmpty);
    });
  }

  group('the Notes tab (I)', () {
    for (final locale in const ['ko', 'en']) {
      editorTest('1280x720 $locale: position, octave, length, velocity in 40 px lines, in view without scrolling', (tester) async {
        await open(tester, locale: locale);
        await tester.tapAt(await at(tester, .5, 60)); // Add: a click picks the note
        await tester.pumpAndSettle();
        expect(k('grid-notes-tab'), findsOneWidget);
        expect(find.descendant(of: k('grid-notes-tab'), matching: find.text(locale == 'ko' ? '고른 노트 1개' : '1 note selected')), findsOneWidget);
        expect(find.descendant(of: k('grid-notes-tab'), matching: find.text('C4')), findsOneWidget);
        final names = locale == 'ko' ? ['위치', '옥타브', '길이', '강약'] : ['Position', 'Octave', 'Length', 'Velocity'];
        const lines = ['notes-line-position', 'notes-line-octave', 'notes-line-length', 'notes-line-note-velocity'];
        final footer = tester.getRect(k('grid-notes-footer'));
        final scroll = tester.widget<SingleChildScrollView>(find.descendant(of: k('grid-notes-tab'), matching: find.byType(SingleChildScrollView)).first);
        expect(scroll.controller?.offset ?? 0, 0);
        double? last;
        for (var i = 0; i < lines.length; i++) {
          final r = tester.getRect(k(lines[i]));
          expect(r.height, 40, reason: lines[i]);
          expect(r.bottom, lessThanOrEqualTo(footer.top), reason: '${lines[i]} is in view');
          if (last != null) expect(r.top, last, reason: 'the lines follow each other');
          last = r.bottom;
          // the name: in the left 52 px of the line
          final name = tester.getRect(find.descendant(of: k(lines[i]), matching: find.text(names[i])));
          expect(name.left, greaterThanOrEqualTo(r.left + 12));
          expect(name.right, lessThanOrEqualTo(r.left + 12 + 52 + .01));
        }
        // what each line holds, left to right
        Rect rect(String key) => tester.getRect(k(key));
        bool inLine(String key, String line) => rect(line).contains(rect(key).center);
        expect(inLine('note-time-left', lines[0]) && inLine('note-time-right', lines[0]) && inLine('note-snap', lines[0]), isTrue);
        expect(rect('note-time-left').right, lessThanOrEqualTo(rect('note-time-right').left));
        expect(rect('note-snap').left, greaterThan(rect('note-time-right').right), reason: 'grid snap at the right end');
        expect(rect('note-snap').right, closeTo(rect(lines[0]).right - 12, 1));
        expect(inLine('note-octave-down', lines[1]) && inLine('note-octave-up', lines[1]), isTrue);
        expect(find.descendant(of: k('note-octave-down'), matching: find.text('−')), findsOneWidget, reason: 'short labels: the line names it');
        expect(inLine('note-length-down', lines[2]) && inLine('note-length-value', lines[2]) && inLine('note-length-up', lines[2]), isTrue);
        expect(tester.widget<Text>(k('note-length-value')).data, '2');
        expect(inLine('note-velocity', lines[3]) && inLine('note-velocity-value', lines[3]), isTrue);
        expect(tester.widget<Text>(k('note-velocity-value')).data, '100');
        // the row buttons are 30 px
        for (final key in const ['note-time-left', 'note-octave-up', 'note-length-down']) {
          expect(rect(key).height, 30, reason: key);
        }
        // the fixed footer is as it was
        for (final key in const ['note-duplicate', 'note-mute', 'note-lock', 'note-delete']) {
          expect(footer.contains(rect(key).center), isTrue, reason: key);
        }
        expect(errors, isEmpty);
      });
    }

    editorTest('the other items follow in the same form; the buttons still do their work', (tester) async {
      await open(tester);
      await tester.tapAt(await at(tester, .5, 60));
      await tester.pumpAndSettle();
      for (final line in const ['notes-line-semitone', 'notes-line-note-chance', 'notes-line-note-velocity-deviation']) {
        expect(tester.getSize(k(line)).height, 40, reason: line);
      }
      expect(k('notes-line-select'), findsNothing, reason: 'multi / select all: with the Select tool, as before');
      // octave +, length +, position ->
      await tap(tester, 'note-octave-up');
      expect(grid(tester).notes.any((n) => n.midi == 72 && n.startSteps == 0), isTrue);
      await tap(tester, 'note-length-up');
      expect(tester.widget<Text>(k('note-length-value')).data, '3');
      await tap(tester, 'note-time-right');
      expect(grid(tester).notes.any((n) => n.midi == 72 && n.startSteps == 1), isTrue);
      // grid snap toggles in every tool
      expect(find.descendant(of: k('note-snap'), matching: find.text('Grid snap')), findsOneWidget);
      await tap(tester, 'note-snap');
      expect(find.descendant(of: k('note-snap'), matching: find.text('Free move')), findsOneWidget);
      // Select: its own line
      await tap(tester, 'note-select');
      await tester.tapAt(await at(tester, 8.5, 64));
      await tester.pumpAndSettle();
      expect(tester.getSize(k('notes-line-select')).height, 40);
      expect(find.descendant(of: k('notes-line-select'), matching: k('note-select-all')), findsOneWidget);
    });
  });
}

// ignore: constant_identifier_names
const LT_LIME = Color(0xFFA3E635);
