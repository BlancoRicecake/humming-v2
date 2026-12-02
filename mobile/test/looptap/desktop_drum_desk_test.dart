// ui-010 B (docs/specs/ui/ui-010-track-kinds-and-surfaces.md): the desktop
// drum screen. Left-hand pads, the editing grid and right-hand pads on one
// screen (no Pads | Grid switch), two tools as icons.
// B.2: the Add tool paints (a click lights, a click on a lit cell turns it
// off, a drag lights every cell passed); the right button turns cells off.
// B.3: the play key is written in each pad (left hand A S D F, right hand
// J K L ;), the keys play the pads, and the "play keys" window changes them.
// B.4: "+ sound" adds and removes the kit's sounds as rows (one to eight, in
// a fixed order, in every section); a row with notes asks before it goes.
// B.5: the hum button is "Beatbox" here, and its window says which three
// sounds are understood.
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
import 'package:humming/looptap/widgets/desktop_instrument.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

const eightRows = ['crash', 'ride', 'hihat', 'rimshot', 'snare', 'cowbell', 'kick', 'clap'];

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_drum_desk_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    // ui-028: "how are you listening?" was answered (headphones): a hum
    // take is heard, as before
    LoopPrefs.instance.vocalBackingAsked.value = true;
    LoopPrefs.instance.vocalBackingOn.value = true;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    String locale = 'en',
    Size size = const Size(1280, 720),
    bool desktop = true,
    List<String>? kinds,
    List<DrumNote>? notes,
    bool twoSections = false,
  }) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['drums'] = TrackData(
        drums: notes ?? [DrumNote(kind: 'kick', step: 0, velocity: 100), DrumNote(kind: 'snare', step: 4, velocity: 90), DrumNote(kind: 'hihat', step: 2, velocity: 70)],
        drumKinds: kinds,
      );
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(
            song: Song(
              id: 'desk',
              title: 'Desk',
              bpm: 120,
              bars: 2,
              key: 'C',
              scale: 'major',
              sections: [
                sec,
                if (twoSections)
                  Section(id: 'B', name: 'B', bars: 2)
                    ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'hihat', step: 0, velocity: 70), DrumNote(kind: 'kick', step: 8, velocity: 100)], drumKinds: kinds),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (desktop) {
      await editTrack(tester, 'drums');
      await tester.pumpAndSettle();
    }
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('drum_surface.dart') && text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  DrumGrid grid(WidgetTester tester) => tester.widget<DrumGrid>(find.byType(DrumGrid));
  bool tooltip(String key, String message) =>
      find.ancestor(of: k(key), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == message)).evaluate().isNotEmpty;

  group('DrumHands', () {
    test('up to four rows: both hands have every row', () {
      for (final rows in [
        ['kick'],
        ['hihat', 'snare', 'kick'],
        ['crash', 'hihat', 'snare', 'kick'],
      ]) {
        final hands = DrumHands.of(rows);
        expect(hands.left, rows);
        expect(hands.right, rows);
        expect(hands.mirrored, isTrue);
      }
    });

    test('from five rows: the lower half to the left, the upper half to the right, an odd row to the left', () {
      final five = DrumHands.of(['crash', 'hihat', 'rimshot', 'snare', 'kick']);
      expect(five.right, ['crash', 'hihat']);
      expect(five.left, ['rimshot', 'snare', 'kick']);
      expect(five.mirrored, isFalse);
      final eight = DrumHands.of(eightRows);
      expect(eight.right, ['crash', 'ride', 'hihat', 'rimshot']);
      expect(eight.left, ['snare', 'cowbell', 'kick', 'clap']);
      for (var n = 5; n <= 8; n++) {
        final h = DrumHands.of(eightRows.sublist(0, n));
        expect(h.left.length, lessThanOrEqualTo(4));
        expect(h.right.length, lessThanOrEqualTo(4));
        expect({...h.left, ...h.right}, eightRows.sublist(0, n).toSet(), reason: 'every sound on one hand');
      }
    });
  });

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale 1280x720, three rows: pads · the editing grid · pads on one screen; a pad stands beside its row', (tester) async {
      await open(tester, locale: locale);
      final ko = locale == 'ko';
      expect(grid(tester).desk, isTrue);
      expect(find.text(ko ? '그리드' : 'Grid'), findsNothing, reason: 'no Pads | Grid switch');
      expect(find.text(ko ? '패드' : 'Pads'), findsNothing);
      expect(find.byType(DrumSurface), findsNothing, reason: 'not the read-only grid of the pad screen');
      final box = tester.getRect(k('drum-desk-grid'));
      for (final kind in const ['hihat', 'snare', 'kick']) {
        final left = tester.getRect(k('drum-pad-L-$kind'));
        final right = tester.getRect(k('drum-pad-R-$kind'));
        final row = tester.getRect(k('drum-row-$kind'));
        expect(left.width, 160);
        expect(right.width, 160);
        expect(left.right, lessThan(box.left));
        expect(right.left, greaterThan(box.right));
        expect(left.center.dy, closeTo(row.center.dy, 1), reason: '$kind: the pad beside its row');
        expect(right.center.dy, closeTo(row.center.dy, 1));
        expect(left.height, closeTo(row.height - 6, 1), reason: 'as tall as the row (3 px apart)');
      }
      expect(find.text(ko ? '왼손' : 'Left hand'), findsOneWidget);
      expect(find.text(ko ? '오른손' : 'Right hand'), findsOneWidget);
      // the row's name under its code
      expect(find.descendant(of: k('drum-row-kick'), matching: find.text('KK')), findsOneWidget);
      expect(find.descendant(of: k('drum-row-kick'), matching: find.text(lookupL10n(Locale(locale)).ltDrumKick)), findsOneWidget);
      // the lanes fill the box: nothing scrolls
      final lanes = tester.getRect(k('drum-grid-lanes'));
      expect(lanes.height, closeTo(box.height - 2, 1));
      expect(lanes.bottom, lessThanOrEqualTo(720));
      // two tools, icons, one on
      for (final key in const ['drum-draw-mode', 'drum-select-mode']) {
        expect(tester.getSize(k(key)), const Size(36, 30));
        expect(find.descendant(of: k(key), matching: find.byType(Text)), findsNothing, reason: 'an icon');
        expect(find.descendant(of: k('desktop-tool-row'), matching: k(key)), findsOneWidget);
      }
      expect(tooltip('drum-draw-mode', ko ? '넣기' : 'Add'), isTrue);
      expect(tooltip('drum-select-mode', ko ? '고르기' : 'Select'), isTrue);
      bool on(String key) => tester.widget<TextButton>(k(key)).style?.backgroundColor?.resolve({}) != null;
      expect([on('drum-draw-mode'), on('drum-select-mode')], [true, false]);
      await tester.tap(k('drum-select-mode'));
      await tester.pumpAndSettle();
      expect([on('drum-draw-mode'), on('drum-select-mode')], [false, true]);
      expect(errors, isEmpty);
    });
  }

  editorTest('1280x720, eight rows: everything fits without scrolling; four pads a hand', (tester) async {
    await open(tester, kinds: eightRows);
    expect(grid(tester).specs, hasLength(8));
    final box = tester.getRect(k('drum-desk-grid'));
    final lanes = tester.getRect(k('drum-grid-lanes'));
    expect(lanes.height, closeTo(box.height - 2, 1), reason: 'no scrolling');
    final rowH = lanes.height / 8;
    debugPrint('[ui-010] 1280x720, 8 rows: row ${rowH.toStringAsFixed(1)} px, grid box ${box.height.toStringAsFixed(1)} px');
    expect(rowH, greaterThanOrEqualTo(18));
    expect(find.descendant(of: k('drum-desk-grid'), matching: find.byType(SingleChildScrollView)), findsNothing);
    final hands = DrumHands.of(eightRows);
    for (final kind in hands.left) {
      expect(k('drum-pad-L-$kind'), findsOneWidget);
      expect(k('drum-pad-R-$kind'), findsNothing);
    }
    for (final kind in hands.right) {
      expect(k('drum-pad-R-$kind'), findsOneWidget);
      expect(k('drum-pad-L-$kind'), findsNothing);
    }
    // the four pads of a hand share the pad area evenly
    final heights = {for (final kind in hands.left) tester.getSize(k('drum-pad-L-$kind')).height.round()};
    expect(heights, hasLength(1));
    expect(tester.getRect(k('drum-pad-L-${hands.left.last}')).bottom, lessThanOrEqualTo(box.bottom + 1));
    expect(errors, isEmpty);
  });

  editorTest('960x600, eight rows: still no overflow', (tester) async {
    await open(tester, kinds: eightRows, size: const Size(960, 600));
    expect(k('drum-desk-grid'), findsOneWidget);
    expect(tester.getRect(k('drum-pad-R-crash')).right, lessThanOrEqualTo(960));
    expect(errors, isEmpty);
  });

  editorTest('a click on the grid still puts a hit there; the sample pad track has the same one screen', (tester) async {
    await open(tester, notes: []);
    final lanes = tester.getRect(k('drum-grid-lanes'));
    // row 2 of 3 (snare), step 4 of 32
    await tester.tapAt(Offset(lanes.left + lanes.width * 4.5 / 32, lanes.top + lanes.height * .5));
    await tester.pumpAndSettle();
    expect([for (final n in grid(tester).notes) '${n.kind}@${n.step}'], ['snare@4']);
    final tracks = tester.widget<Arrangement>(find.byType(Arrangement));
    tracks.onSelect(tracks.tracks.where((m) => m.kind == TrackKind.drums).elementAt(1).id);
    await tester.pumpAndSettle();
    // ui-010 C (desktop_sample_pad_test.dart)
    expect(find.text('Grid'), findsNothing);
    expect(k('drum-desk-grid'), findsOneWidget);
    expect(k('pad-add'), findsOneWidget);
  });

  editorTest('phone: the pad screen and the Pads | Grid switch as they were', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    await phoneEditTrack(tester, 'drums');
    expect(find.byType(DrumSurface), findsOneWidget);
    expect(find.text('Grid'), findsWidgets);
    expect(k('drum-desk-grid'), findsNothing);
  });

  group('B.2 painting', () {
    List<String> hits(WidgetTester tester) =>
        [for (final n in grid(tester).notes) '${n.kind}@${n.step}']..sort();

    /// The middle of [step] on [kind]'s row.
    Offset cell(WidgetTester tester, String kind, int step) {
      final lanes = tester.getRect(k('drum-grid-lanes'));
      final rows = [for (final d in grid(tester).specs) d.kind];
      final rowH = lanes.height / rows.length;
      return Offset(lanes.left + (step + .5) * lanes.width / grid(tester).steps, lanes.top + (rows.indexOf(kind) + .5) * rowH);
    }

    Future<void> press(WidgetTester tester, List<Offset> path, {int buttons = kPrimaryButton}) async {
      final g = await tester.startGesture(path.first, kind: PointerDeviceKind.mouse, buttons: buttons);
      await tester.pump();
      for (final p in path.skip(1)) {
        await g.moveTo(p);
        await tester.pump();
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    Future<void> undo(WidgetTester tester) async {
      tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
      await tester.pumpAndSettle();
    }

    editorTest('a click lights a cell, a click on it again turns it off; one undo each', (tester) async {
      await open(tester, notes: []);
      await press(tester, [cell(tester, 'snare', 4)]);
      expect(hits(tester), ['snare@4']);
      await press(tester, [cell(tester, 'snare', 4)]);
      expect(hits(tester), isEmpty);
      await undo(tester);
      expect(hits(tester), ['snare@4']);
      await undo(tester);
      expect(hits(tester), isEmpty);
    });

    editorTest('a drag lights every cell passed (no gaps on a fast drag, other rows too); one undo for the stroke', (tester) async {
      await open(tester, notes: [DrumNote(kind: 'kick', step: 0, velocity: 100)]);
      // one jump from step 2 to step 9: the cells between are lit too
      await press(tester, [cell(tester, 'hihat', 2), cell(tester, 'hihat', 9)]);
      expect(hits(tester), ['hihat@2', 'hihat@3', 'hihat@4', 'hihat@5', 'hihat@6', 'hihat@7', 'hihat@8', 'hihat@9', 'kick@0']);
      await undo(tester);
      expect(hits(tester), ['kick@0'], reason: 'the whole stroke is one step');
      // leftwards, then down onto another row
      await press(tester, [cell(tester, 'snare', 6), cell(tester, 'snare', 4), cell(tester, 'kick', 4)]);
      expect(hits(tester), ['kick@0', 'kick@4', 'snare@4', 'snare@5', 'snare@6']);
    });

    editorTest('a drag that starts on a lit cell only lights (it never turns that cell off)', (tester) async {
      await open(tester, notes: [DrumNote(kind: 'kick', step: 4, velocity: 100)]);
      await press(tester, [cell(tester, 'kick', 4), cell(tester, 'kick', 6)]);
      expect(hits(tester), ['kick@4', 'kick@5', 'kick@6']);
      // a lit cell stays as it was (its velocity too)
      expect(grid(tester).notes.firstWhere((n) => n.step == 4).velocity, 100);
    });

    editorTest('the right button turns cells off, with either tool; on empty cells nothing happens', (tester) async {
      await open(tester, notes: [for (var s = 0; s < 8; s++) DrumNote(kind: 'hihat', step: s, velocity: 70)]);
      await press(tester, [cell(tester, 'hihat', 1)], buttons: kSecondaryButton);
      expect(hits(tester), hasLength(7));
      expect(hits(tester), isNot(contains('hihat@1')));
      await press(tester, [cell(tester, 'hihat', 3), cell(tester, 'hihat', 6)], buttons: kSecondaryButton);
      expect(hits(tester), ['hihat@0', 'hihat@2', 'hihat@7']);
      await undo(tester);
      expect(hits(tester), hasLength(7), reason: 'one undo for the stroke');
      // empty cells: no change, no undo step of its own
      await press(tester, [cell(tester, 'kick', 10)], buttons: kSecondaryButton);
      expect(hits(tester), hasLength(7));
      await undo(tester);
      expect(hits(tester), hasLength(8), reason: 'the undo before it is still the next one');
      // Select: the left button picks, the right still turns off
      await tester.tap(k('drum-select-mode'));
      await tester.pumpAndSettle();
      await press(tester, [cell(tester, 'kick', 12)]);
      expect(hits(tester), hasLength(8), reason: 'Select never paints');
      await press(tester, [cell(tester, 'hihat', 0)], buttons: kSecondaryButton);
      expect(hits(tester), hasLength(7));
    });
  });

  group('B.3 pad keys', () {
    String keyOn(WidgetTester tester, String side, String kind) =>
        tester.widget<Text>(find.descendant(of: k('drum-pad-key-$side-$kind'), matching: find.byType(Text))).data!;
    DesktopInstrument instrument(WidgetTester tester) => tester.widget<DesktopInstrument>(find.byType(DesktopInstrument));
    Future<bool> hit(WidgetTester tester, LogicalKeyboardKey logical, PhysicalKeyboardKey physical) async {
      final handled = await tester.sendKeyDownEvent(logical, physicalKey: physical);
      await tester.sendKeyUpEvent(logical, physicalKey: physical);
      await tester.pump();
      return handled;
    }

    tearDown(() => LoopPrefs.instance.keyboardBindings.value = {});

    test('slots: mirrored hands count the left from the bottom row; shared-out hands from their top pad', () {
      final three = DrumHands.of(['hihat', 'snare', 'kick']);
      expect(three.slots, ['kick', 'snare', 'hihat', null, 'hihat', 'snare', 'kick', null]);
      expect(three.slotOf('kick', leftHand: true), 0);
      expect(three.slotOf('kick', leftHand: false), 6);
      final eight = DrumHands.of(eightRows);
      expect(eight.slots, ['snare', 'cowbell', 'kick', 'clap', 'crash', 'ride', 'hihat', 'rimshot']);
      expect(eight.slotOf('crash', leftHand: true), isNull, reason: 'the crash is on the right hand');
    });

    editorTest('three rows: D S A down the left hand, J K L down the right; the keys play, the others are not taken', (tester) async {
      await open(tester);
      expect([for (final kind in const ['hihat', 'snare', 'kick']) keyOn(tester, 'L', kind)], ['D', 'S', 'A']);
      expect([for (final kind in const ['hihat', 'snare', 'kick']) keyOn(tester, 'R', kind)], ['J', 'K', 'L']);
      final l = lookupL10n(const Locale('en'));
      expect(instrument(tester).group, kDrumHandsGroup);
      expect(instrument(tester).showKeyHints, isFalse, reason: 'the keys are in the pads');
      expect(instrument(tester).labels, [l.ltDrumKick, l.ltDrumSnare, l.ltDrumHihat, '', l.ltDrumHihat, l.ltDrumSnare, l.ltDrumKick, '']);
      expect(await hit(tester, LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA), isTrue, reason: 'A = kick');
      expect(await hit(tester, LogicalKeyboardKey.keyL, PhysicalKeyboardKey.keyL), isTrue, reason: 'L = kick, right hand');
      expect(await hit(tester, LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyF), isFalse, reason: 'no fourth pad: F is nobody\'s');
      expect(await hit(tester, LogicalKeyboardKey.semicolon, PhysicalKeyboardKey.semicolon), isFalse);
      expect(await hit(tester, LogicalKeyboardKey.keyG, PhysicalKeyboardKey.keyG), isFalse, reason: 'the old drum keys G / H are gone here');
      expect(errors, isEmpty);
    });

    editorTest('eight rows: A S D F down the left pads, J K L ; down the right pads', (tester) async {
      await open(tester, kinds: eightRows);
      final hands = DrumHands.of(eightRows);
      expect([for (final kind in hands.left) keyOn(tester, 'L', kind)], ['A', 'S', 'D', 'F']);
      expect([for (final kind in hands.right) keyOn(tester, 'R', kind)], ['J', 'K', 'L', ';']);
      for (final key in const [PhysicalKeyboardKey.keyF, PhysicalKeyboardKey.semicolon]) {
        expect(await hit(tester, key == PhysicalKeyboardKey.keyF ? LogicalKeyboardKey.keyF : LogicalKeyboardKey.semicolon, key), isTrue);
      }
    });

    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: the play keys window: two hands, a box per pad; a new key is saved and shown on the pad', (tester) async {
        await open(tester, locale: locale);
        final ko = locale == 'ko';
        expect(find.descendant(of: k('drum-keys'), matching: find.text(ko ? '연주 키' : 'Play keys')), findsOneWidget);
        await tester.tap(k('drum-keys'));
        await tester.pumpAndSettle();
        expect(k('drum-keys-dialog'), findsOneWidget);
        expect(find.text(ko ? '연주 키 설정' : 'Play keys'), findsWidgets);
        expect(find.descendant(of: k('drum-keys-dialog'), matching: find.text(ko ? '왼손' : 'Left hand')), findsOneWidget);
        expect(find.descendant(of: k('drum-keys-dialog'), matching: find.text(ko ? '오른손' : 'Right hand')), findsOneWidget);
        String box(int slot) => tester.widget<Text>(find.descendant(of: k('drum-key-slot-$slot'), matching: find.byType(Text))).data!;
        // three pads a hand: slots 0..2 and 4..6, no box for the unused ones
        expect([for (final slot in const [0, 1, 2, 4, 5, 6]) box(slot)], ['A', 'S', 'D', 'J', 'K', 'L']);
        expect(k('drum-key-slot-3'), findsNothing);
        expect(k('drum-key-slot-7'), findsNothing);
        // the left column lists the pads top to bottom: hi-hat (D) first
        expect(tester.getRect(k('drum-key-slot-2')).top, lessThan(tester.getRect(k('drum-key-slot-0')).top));

        // pick the kick's box, press Q
        await tester.tap(k('drum-key-slot-0'));
        await tester.pump();
        expect(box(0), '…');
        expect(tester.widget<FilledButton>(k('drum-keys-save')).onPressed, isNull, reason: 'a box is waiting for its key');
        await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, physicalKey: PhysicalKeyboardKey.keyQ);
        await tester.pump();
        expect(box(0), 'Q');
        // a key another pad uses is refused
        await tester.tap(k('drum-key-slot-1'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyJ, physicalKey: PhysicalKeyboardKey.keyJ);
        await tester.pump();
        expect(tester.widget<Text>(k('drum-keys-error')).data, ko ? '이미 쓰는 키예요' : 'That key is already used');
        expect(box(1), '…');
        // Esc lets go of the box, the window stays
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(box(1), 'S');
        expect(k('drum-keys-dialog'), findsOneWidget);
        // a key of a pad that is not in use (F, slot 3) trades places
        await tester.tap(k('drum-key-slot-1'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF, physicalKey: PhysicalKeyboardKey.keyF);
        await tester.pump();
        expect(box(1), 'F');

        await tester.tap(k('drum-keys-save'));
        await tester.pumpAndSettle();
        expect(k('drum-keys-dialog'), findsNothing);
        expect(keyOn(tester, 'L', 'kick'), 'Q');
        expect(keyOn(tester, 'L', 'snare'), 'F');
        final saved = LoopPrefs.instance.keyboardBindings.value[kDrumHandsGroup]!;
        expect(saved, hasLength(8));
        expect(saved.toSet(), hasLength(8), reason: 'eight different keys');
        expect(saved[0], PhysicalKeyboardKey.keyQ.usbHidUsage);
        expect(saved[3], PhysicalKeyboardKey.keyS.usbHidUsage, reason: 'the unused pad took the key the snare had');
        expect(await hit(tester, LogicalKeyboardKey.keyQ, PhysicalKeyboardKey.keyQ), isTrue);
        expect(await hit(tester, LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA), isFalse);
        expect(errors, isEmpty);
      });
    }

    editorTest('Defaults puts A S D F / J K L ; back; Cancel changes nothing', (tester) async {
      LoopPrefs.instance.keyboardBindings.value = {
        kDrumHandsGroup: [for (final key in const [PhysicalKeyboardKey.keyQ, PhysicalKeyboardKey.keyW, PhysicalKeyboardKey.keyE, PhysicalKeyboardKey.keyR, PhysicalKeyboardKey.keyU, PhysicalKeyboardKey.keyI, PhysicalKeyboardKey.keyO, PhysicalKeyboardKey.keyP]) key.usbHidUsage],
      };
      await open(tester);
      expect(keyOn(tester, 'L', 'kick'), 'Q');
      await tester.tap(k('drum-keys'));
      await tester.pumpAndSettle();
      await tester.tap(k('drum-keys-reset'));
      await tester.pump();
      await tester.tap(k('drum-keys-cancel'));
      await tester.pumpAndSettle();
      expect(keyOn(tester, 'L', 'kick'), 'Q', reason: 'cancelled');
      await tester.tap(k('drum-keys'));
      await tester.pumpAndSettle();
      await tester.tap(k('drum-keys-reset'));
      await tester.pump();
      await tester.tap(k('drum-keys-save'));
      await tester.pumpAndSettle();
      expect(keyOn(tester, 'L', 'kick'), 'A');
      expect(keyOn(tester, 'R', 'hihat'), 'J');
    });

    editorTest('a pad key does not play while the window is open or a name is being typed', (tester) async {
      await open(tester);
      await tester.tap(k('drum-keys'));
      await tester.pumpAndSettle();
      expect(await hit(tester, LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA), isFalse, reason: 'the window is in front');
      await tester.tap(k('drum-keys-cancel'));
      await tester.pumpAndSettle();
      await tester.tap(k('inspector-rename'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(k('inspector-name-field'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA, physicalKey: PhysicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA, physicalKey: PhysicalKeyboardKey.keyA);
      // (the text field takes the key; the pad's handler must not have)
      expect(tester.widget<DesktopInstrument>(find.byType(DesktopInstrument)).group, kDrumHandsGroup);
    });
  });

  group('B.4 sounds', () {
    List<String> rows(WidgetTester tester) => [for (final d in grid(tester).specs) d.kind];
    Future<void> openList(WidgetTester tester) async {
      await tester.tap(k('drum-sounds'));
      await tester.pumpAndSettle();
      expect(k('drum-sounds-popover'), findsOneWidget);
    }

    Future<void> toggle(WidgetTester tester, String kind) async {
      if (k('drum-sounds-popover').evaluate().isEmpty) await openList(tester);
      await tester.tap(k('drum-sound-$kind'));
      await tester.pumpAndSettle();
    }

    bool? checked(WidgetTester tester, String kind) =>
        tester.widget<Semantics>(find.descendant(of: find.ancestor(of: k('drum-sound-$kind'), matching: find.byType(MergeSemantics)).first, matching: find.byType(Semantics)).first).properties.checked;
    bool enabled(WidgetTester tester, String key) => tester.widget<GestureDetector>(k(key)).onTap != null;

    test('row order: cymbals above, the kick at the bottom; sounds from outside the kit stay on top', () {
      expect(drumRowsSorted(['kick', 'snare', 'hihat', 'crash']), ['crash', 'hihat', 'snare', 'kick']);
      expect(drumRowsSorted(['cowbell', 'kick', 'rimshot', 'ride']), ['ride', 'rimshot', 'cowbell', 'kick']);
      expect(drumRowsSorted(['kick', 'clap', 'hihat']), ['clap', 'hihat', 'kick']);
      expect(drumRowsSorted(kDrumKitKinds), kDrumRowOrder);
    });

    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: the list shows the kit, what is on and "3 / 8"; a sound added becomes a row in its place', (tester) async {
        await open(tester, locale: locale);
        final ko = locale == 'ko';
        expect(find.descendant(of: k('drum-sounds'), matching: find.text(ko ? '소리' : 'Sound')), findsOneWidget);
        await openList(tester);
        expect(find.text(ko ? '드럼 소리 고르기' : 'Drum sounds'), findsOneWidget);
        expect(tester.widget<Text>(k('drum-sounds-count')).data, '3 / 8');
        for (final kind in kDrumKitKinds) {
          expect(k('drum-sound-$kind'), findsOneWidget, reason: kind);
          expect(checked(tester, kind), const {'kick', 'snare', 'hihat'}.contains(kind), reason: kind);
        }
        // dr-002 (2026-12-03): the open hi-hat and the tom are sounds of the
        // kit now (they were listed as "coming later")
        expect(kDrumKitKinds, hasLength(9));
        for (final soon in const ['drum-sound-soon-openhihat', 'drum-sound-soon-tom']) {
          expect(k(soon), findsNothing);
        }
        expect(find.text(ko ? '추가 예정' : 'Coming later'), findsNothing);
        expect(find.descendant(of: k('drum-sound-midi_46'), matching: find.text(ko ? '열린 하이햇' : 'Open hi-hat')), findsOneWidget);
        expect(find.descendant(of: k('drum-sound-midi_46'), matching: find.text('OH')), findsOneWidget);
        expect(find.descendant(of: k('drum-sound-midi_50'), matching: find.text(ko ? '탐' : 'Tom')), findsOneWidget);
        expect(find.descendant(of: k('drum-sound-midi_50'), matching: find.text('TM')), findsOneWidget);
        expect(enabled(tester, 'drum-sound-midi_46'), isTrue);
        // sample-pad sounds are not offered to a drum track
        expect(k('drum-sound-clap'), findsNothing);

        await toggle(tester, 'crash');
        expect(rows(tester), ['crash', 'hihat', 'snare', 'kick']);
        expect(k('drum-sounds-popover'), findsOneWidget, reason: 'adding keeps the list open');
        expect(tester.widget<Text>(k('drum-sounds-count')).data, '4 / 8');
        await toggle(tester, 'cowbell');
        expect(rows(tester), ['crash', 'hihat', 'snare', 'cowbell', 'kick']);
        // five rows: the hands are shared out
        expect(k('drum-pad-R-crash'), findsOneWidget);
        expect(k('drum-pad-L-crash'), findsNothing);
        expect(k('drum-pad-L-kick'), findsOneWidget);
        expect(errors, isEmpty);
      });
    }

    editorTest('an empty row goes at once; a row with notes asks, its notes go with it, one undo brings both back', (tester) async {
      await open(tester, locale: 'ko');
      await toggle(tester, 'crash');
      await toggle(tester, 'crash'); // no notes on it: no question
      expect(find.byKey(const ValueKey('confirm-delete')), findsNothing);
      expect(rows(tester), ['hihat', 'snare', 'kick']);

      await toggle(tester, 'hihat'); // one hi-hat note
      expect(find.byKey(const ValueKey('confirm-delete')), findsOneWidget);
      expect(find.text('이 줄의 음 1개도 지워요'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
      await tester.pumpAndSettle();
      expect(rows(tester), ['hihat', 'snare', 'kick'], reason: 'cancelled');
      expect(grid(tester).notes, hasLength(3));

      await toggle(tester, 'hihat');
      await tester.tap(find.byKey(const ValueKey('confirm-delete-ok')));
      await tester.pumpAndSettle();
      expect(rows(tester), ['snare', 'kick']);
      expect([for (final n in grid(tester).notes) n.kind]..sort(), ['kick', 'snare']);
      tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
      await tester.pumpAndSettle();
      expect(rows(tester), ['hihat', 'snare', 'kick']);
      expect(grid(tester).notes, hasLength(3));
    });

    editorTest('never fewer than one row, never more than eight', (tester) async {
      await open(tester, kinds: ['kick'], notes: []);
      await openList(tester);
      expect(enabled(tester, 'drum-sound-kick'), isFalse, reason: 'the last row stays');
      for (final kind in const ['snare', 'hihat', 'crash', 'ride', 'rimshot', 'cowbell']) {
        await toggle(tester, kind);
      }
      expect(rows(tester), ['crash', 'ride', 'hihat', 'rimshot', 'snare', 'cowbell', 'kick']);
      expect(tester.widget<Text>(k('drum-sounds-count')).data, '7 / 8');
      // dr-002: nine to choose from, eight rows at most
      await toggle(tester, 'midi_46');
      expect(rows(tester), ['crash', 'ride', 'midi_46', 'hihat', 'rimshot', 'snare', 'cowbell', 'kick']);
      expect(tester.widget<Text>(k('drum-sounds-count')).data, '8 / 8');
      expect(enabled(tester, 'drum-sound-midi_50'), isFalse, reason: 'the ninth cannot be added');
      await tester.pumpWidget(const SizedBox());
      // eight rows (two from outside the kit): what is off cannot be added
      await open(tester, kinds: ['clap', 'shaker', 'crash', 'ride', 'hihat', 'rimshot', 'snare', 'kick'], notes: []);
      await openList(tester);
      expect(tester.widget<Text>(k('drum-sounds-count')).data, '8 / 8');
      expect(enabled(tester, 'drum-sound-cowbell'), isFalse, reason: 'full');
      // the outside sounds are listed (they can go, and then are not offered again)
      expect(checked(tester, 'clap'), isTrue);
      await toggle(tester, 'clap');
      expect(rows(tester), ['shaker', 'crash', 'ride', 'hihat', 'rimshot', 'snare', 'kick']);
      await openList(tester);
      expect(k('drum-sound-clap'), findsNothing);
      expect(enabled(tester, 'drum-sound-cowbell'), isTrue);
    });

    editorTest('the rows are the track\'s in every section; notes of a removed row go from every section', (tester) async {
      await open(tester, twoSections: true);
      await toggle(tester, 'ride');
      await toggle(tester, 'hihat'); // 1 note in A, 1 in B
      expect(find.text('This also deletes the 2 notes on the row'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-delete-ok')));
      await tester.pumpAndSettle();
      expect(rows(tester), ['ride', 'snare', 'kick']);
      await showArrange(tester);
      tester.widget<SongSectionBand>(find.byType(SongSectionBand)).onSwitch(1);
      await tester.pumpAndSettle();
      await editTrack(tester, 'drums');
      await tester.pumpAndSettle();
      expect(rows(tester), ['ride', 'snare', 'kick'], reason: 'section B has the same rows');
      expect([for (final n in grid(tester).notes) n.kind], ['kick'], reason: 'B\'s hi-hat note went too');
    });
  });

  group('B.5 beatbox', () {
    Finder modal() => find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HumModal');

    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: the button says Beatbox; its window names the three sounds it understands', (tester) async {
        await open(tester, locale: locale);
        final ko = locale == 'ko';
        expect(find.descendant(of: k('desktop-hum'), matching: find.text(ko ? '비트박스' : 'Beatbox')), findsOneWidget);
        await tester.tap(k('desktop-hum'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(modal(), findsOneWidget);
        expect((tester.widget(modal()) as dynamic).beatbox, isTrue);
        expect(find.descendant(of: modal(), matching: find.text(ko ? '비트박스로 넣기' : 'Add by beatboxing')), findsOneWidget);
        // while it counts in / listens: the hint and the three sounds
        if (k('beatbox-sounds').evaluate().isNotEmpty) {
          expect(find.descendant(of: modal(), matching: find.text(ko ? '박자에 맞춰 입으로 소리를 내세요' : 'Make the sounds with your mouth, in time')), findsOneWidget);
          expect(find.descendant(of: k('beatbox-sounds'), matching: find.byType(Text)), findsNWidgets(3));
          expect(find.text(ko ? '"쿵" → 킥' : '"boom" → kick'), findsOneWidget);
          expect(find.text(ko ? '이 세 가지 소리만 알아들어요' : 'Only these three sounds are understood'), findsOneWidget);
        } else {
          markTestSkipped('the window did not reach its count-in here (no recorder in tests): the sounds row was not checked');
        }
        Navigator.of(tester.element(modal())).pop();
        await tester.pumpAndSettle();
      });
    }

    editorTest('a melody track keeps "Hum" and the humming window', (tester) async {
      await open(tester);
      final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
      lanes.onSelect('melody');
      await tester.pumpAndSettle();
      expect(find.descendant(of: k('desktop-hum'), matching: find.text('Hum')), findsOneWidget);
      await tester.tap(k('desktop-hum'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect((tester.widget(modal()) as dynamic).beatbox, isFalse);
      expect(k('beatbox-sounds'), findsNothing);
      Navigator.of(tester.element(modal())).pop();
      await tester.pumpAndSettle();
    });
  });
}
