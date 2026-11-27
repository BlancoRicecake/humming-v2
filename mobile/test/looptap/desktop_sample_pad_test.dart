// ui-010 C (docs/specs/ui/ui-010-track-kinds-and-surfaces.md, "둘째 회차"):
// the desktop sample pad screen. The drum desk's frame (left-hand pads, the
// editing grid, right-hand pads; no Pads | Grid switch, no hum button), with
// what is the sample pad's own: the pads are in the order they were given,
// each has a "sound" button that opens the pad sound window (all fifteen
// built-in sounds; the notes follow the pad's new sound), "+ pad" adds one
// (eight at most) and "remove this pad" takes one away.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_instrument.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/sheets/pad_sound_dialog.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/looptap/widgets/surfaces/fill_launchpad.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

const sixPads = ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_sample_pad_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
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
    Section? second,
    String track = 'beatDec',
  }) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['beatDec'] = TrackData(
        drums: notes ?? [DrumNote(kind: 'clap', step: 0, velocity: 100), DrumNote(kind: 'shaker', step: 4, velocity: 90)],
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
            song: Song(id: 'pads', title: 'Desk', bpm: 120, bars: 2, key: 'C', scale: 'major', sections: [sec, if (second != null) second]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (desktop) {
      await editTrack(tester, track);
      await tester.pumpAndSettle();
    }
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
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
  List<String> rows(WidgetTester tester) => [for (final s in grid(tester).specs) s.kind];
  List<String> notes(WidgetTester tester) => [for (final n in grid(tester).notes) '${n.kind}@${n.step}']..sort();
  List<Section> sections(WidgetTester tester) => (tester.state(find.byType(EditScreen)) as EditScreenDebug).debugSections;
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  String padKey(WidgetTester tester, String side, String kind) =>
      tester.widget<Text>(find.descendant(of: k('drum-pad-key-$side-$kind'), matching: find.byType(Text))).data!;

  group('DrumHands of a sample pad', () {
    test('up to four pads: both hands have every pad, the keys count from the top', () {
      final three = DrumHands.of(['clap', 'shaker', 'kick'], samplePad: true);
      expect(three.mirrored, isTrue);
      expect(three.slots, ['clap', 'shaker', 'kick', null, 'clap', 'shaker', 'kick', null]);
      // (a drum track counts its left hand from the bottom row)
      expect(DrumHands.of(['clap', 'shaker', 'kick']).slots.sublist(0, 3), ['kick', 'shaker', 'clap']);
    });

    test('from five pads: the upper rows to the left hand, an odd one to the left', () {
      final six = DrumHands.of(sixPads, samplePad: true);
      expect(six.left, ['clap', 'shaker', 'tambourine']);
      expect(six.right, ['cowbell', 'maracas', 'claves']);
      expect(six.slots, ['clap', 'shaker', 'tambourine', null, 'cowbell', 'maracas', 'claves', null]);
      final five = DrumHands.of(sixPads.sublist(0, 5), samplePad: true);
      expect([five.left.length, five.right.length], [3, 2]);
      final eight = DrumHands.of([...sixPads, 'kick', 'snare'], samplePad: true);
      expect([eight.left.length, eight.right.length], [4, 4]);
      expect(eight.slots, [...sixPads.sublist(0, 4), 'maracas', 'claves', 'kick', 'snare']);
    });
  });

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      editorTest('$locale ${size.width.toInt()}x${size.height.toInt()}: one screen, six pads over two hands, no switch and no hum', (tester) async {
        await open(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        expect(k('drum-desk-grid'), findsOneWidget);
        expect(find.byType(FillLaunchpad), findsNothing);
        expect(rows(tester), sixPads, reason: 'the pads of the section, in their order');
        // no Pads | Grid switch, no hum / beatbox; the play keys are there
        expect(find.descendant(of: k('desktop-tool-row'), matching: find.text(ko ? '그리드' : 'Grid')), findsNothing);
        expect(k('desktop-hum'), findsNothing);
        expect(k('drum-keys'), findsOneWidget);
        expect(k('drum-draw-mode'), findsOneWidget);
        expect(k('drum-select-mode'), findsOneWidget);
        // "+ pad" where the drum desk has "+ sound"
        expect(k('pad-add'), findsOneWidget);
        expect(k('drum-sounds'), findsNothing);
        expect(find.descendant(of: k('pad-add'), matching: find.text(ko ? '패드' : 'Pad')), findsOneWidget);
        // three pads a hand, with their keys and a "sound" button each
        for (final (i, kind) in sixPads.indexed) {
          final side = i < 3 ? 'L' : 'R', other = i < 3 ? 'R' : 'L';
          expect(k('drum-pad-$side-$kind'), findsOneWidget);
          expect(k('drum-pad-$other-$kind'), findsNothing);
          expect(k('pad-sound-$side-$kind'), findsOneWidget);
          expect(padKey(tester, side, kind), 'ASDJKL'[i]);
        }
        final box = tester.getRect(k('drum-desk-grid'));
        final lanes = tester.getRect(k('drum-grid-lanes'));
        expect(lanes.height, closeTo(box.height - 2, 1), reason: 'no scrolling');
        expect(tester.getRect(k('drum-pad-R-claves')).right, lessThanOrEqualTo(size.width));
        expect(tester.getRect(k('drum-pad-L-tambourine')).bottom, lessThanOrEqualTo(box.bottom + 1));
        expect(errors, isEmpty);
      });
    }
  }

  editorTest('the keys play the pads: A S D the left hand, J K L the right', (tester) async {
    await open(tester);
    final l = await L10n.delegate.load(const Locale('en'));
    final instrument = tester.widget<DesktopInstrument>(find.byType(DesktopInstrument));
    expect(instrument.group, kDrumHandsGroup);
    expect(instrument.labels, [
      for (final kind in sixPads.sublist(0, 3)) drumLabel(l, kind),
      '',
      for (final kind in sixPads.sublist(3)) drumLabel(l, kind),
      '',
    ]);
  });

  editorTest('eight pads fit; "+ pad" is off at eight', (tester) async {
    await open(tester, kinds: [...sixPads, 'kick', 'snare']);
    expect(rows(tester), hasLength(8));
    final box = tester.getRect(k('drum-desk-grid'));
    final lanes = tester.getRect(k('drum-grid-lanes'));
    expect(lanes.height, closeTo(box.height - 2, 1), reason: 'no scrolling');
    expect(grid(tester).pads!.onAdd, isNull);
    await tester.tap(k('pad-add'));
    await tester.pumpAndSettle();
    expect(rows(tester), hasLength(8));
    expect(k('pad-sound-dialog'), findsNothing);
    expect(errors, isEmpty);
  });

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: the pad sound window lists the fifteen sounds; a pick changes the pad, the row and its notes; one undo', (tester) async {
      final ko = locale == 'ko';
      final second = Section(id: 'B', name: 'B', bars: 2)..tracks['beatDec'] = TrackData(drums: [DrumNote(kind: 'clap', step: 8, velocity: 80)]);
      await open(tester, locale: locale, second: second);
      await tester.tap(k('pad-sound-L-clap'));
      await tester.pumpAndSettle();
      expect(k('pad-sound-dialog'), findsOneWidget);
      expect(tester.widget<Text>(k('pad-sound-title')).data, ko ? '패드 소리 · A' : 'Pad sound · A');
      expect(find.descendant(of: k('pad-sound-dialog'), matching: find.text(ko ? '기본 소리' : 'Built-in sounds')), findsOneWidget);
      expect(find.descendant(of: k('pad-sound-mine'), matching: find.text(ko ? '준비 중' : 'Coming later')), findsOneWidget);
      for (final kind in kPadSoundKinds) {
        expect(k('pad-sound-$kind'), findsOneWidget);
      }
      expect(kPadSoundKinds, hasLength(15));
      expect(find.descendant(of: k('pad-sound-kick'), matching: find.text(ko ? '킥' : 'KICK')), findsOneWidget);
      // a sound another pad has cannot be picked
      await tester.tap(k('pad-sound-shaker'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(rows(tester), sixPads);
      // kick, then snare: the window stays open
      await tester.tap(k('pad-sound-kick'));
      await tester.pumpAndSettle();
      expect(rows(tester), ['kick', ...sixPads.sublist(1)]);
      expect(notes(tester), ['kick@0', 'shaker@4'], reason: 'the notes of the pad follow');
      expect(k('pad-sound-dialog'), findsOneWidget);
      await tester.tap(k('pad-sound-snare'));
      await tester.pumpAndSettle();
      expect(rows(tester), ['snare', ...sixPads.sublist(1)]);
      expect(notes(tester), ['shaker@4', 'snare@0']);
      // every section has the same pads, and its notes followed too
      for (final s in sections(tester)) {
        expect(s.tracks['beatDec']!.drumKinds, ['snare', ...sixPads.sublist(1)], reason: s.name);
      }
      expect(sections(tester)[1].tracks['beatDec']!.drumNotes.single.kind, 'snare');
      await tester.tap(k('pad-sound-close'));
      await tester.pumpAndSettle();
      expect(k('pad-sound-dialog'), findsNothing);
      expect(k('drum-pad-L-snare'), findsOneWidget);
      // one step back: everything the window did
      commands(tester).undo();
      await tester.pumpAndSettle();
      expect(rows(tester), sixPads);
      expect(notes(tester), ['clap@0', 'shaker@4']);
      expect(sections(tester)[1].tracks['beatDec']!.drumNotes.single.kind, 'clap');
      commands(tester).undo();
      await tester.pumpAndSettle();
      expect(notes(tester), ['clap@0', 'shaker@4'], reason: 'nothing older');
      expect(errors, isEmpty);
    });
  }

  editorTest('"+ pad" adds a pad with a free sound and opens its window; "remove this pad" takes one away', (tester) async {
    await open(tester);
    await tester.tap(k('pad-add'));
    await tester.pumpAndSettle();
    expect(rows(tester), [...sixPads, 'kick'], reason: 'the first built-in sound no pad has, at the bottom');
    expect(k('pad-sound-dialog'), findsOneWidget, reason: 'so another sound can be picked');
    // seven pads: four on the left hand, three on the right
    expect(tester.widget<Text>(k('pad-sound-title')).data, 'Pad sound · L');
    await tester.tap(k('pad-sound-triangle'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    expect(rows(tester), [...sixPads, 'triangle']);
    expect(k('drum-pad-L-cowbell'), findsOneWidget);
    expect(k('drum-pad-R-triangle'), findsOneWidget);
    // a pad without notes goes at once
    await tester.tap(k('pad-sound-R-maracas'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-remove'));
    await tester.pumpAndSettle();
    expect(k('confirm-delete'), findsNothing);
    expect(rows(tester), ['clap', 'shaker', 'tambourine', 'cowbell', 'claves', 'triangle']);
    // a pad with notes asks first; its notes go with it
    await tester.tap(k('pad-sound-L-shaker'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-remove'));
    await tester.pumpAndSettle();
    expect(k('confirm-delete'), findsOneWidget);
    await tester.tap(k('confirm-delete-cancel'));
    await tester.pumpAndSettle();
    expect(rows(tester), contains('shaker'));
    await tester.tap(k('pad-sound-L-shaker'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-remove'));
    await tester.pumpAndSettle();
    await tester.tap(k('confirm-delete-ok'));
    await tester.pumpAndSettle();
    expect(rows(tester), ['clap', 'tambourine', 'cowbell', 'claves', 'triangle']);
    expect(notes(tester), ['clap@0']);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(rows(tester), contains('shaker'));
    expect(notes(tester), ['clap@0', 'shaker@4']);
    expect(errors, isEmpty);
  });

  editorTest('one pad: both hands have it, and it cannot be removed', (tester) async {
    await open(tester, kinds: ['clap']);
    expect(k('drum-pad-L-clap'), findsOneWidget);
    expect(k('drum-pad-R-clap'), findsOneWidget);
    expect(padKey(tester, 'L', 'clap'), 'A');
    expect(padKey(tester, 'R', 'clap'), 'J');
    await tester.tap(k('pad-sound-R-clap'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('pad-sound-title')).data, 'Pad sound · J');
    expect(tester.widget<TextButton>(k('pad-remove')).onPressed, isNull);
  });

  editorTest('an old song whose sections had different pads: a sound with notes elsewhere keeps a row', (tester) async {
    final second = Section(id: 'B', name: 'B', bars: 2, fillKinds: ['triangle', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'])
      ..tracks['beatDec'] = TrackData(drums: [DrumNote(kind: 'triangle', step: 0, velocity: 80)]);
    await open(tester, second: second);
    await tester.tap(k('pad-sound-L-clap'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-kick'));
    await tester.pumpAndSettle();
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    for (final s in sections(tester)) {
      expect(s.tracks['beatDec']!.drumKinds, ['kick', ...sixPads.sublist(1), 'triangle'], reason: s.name);
    }
    expect(sections(tester)[1].tracks['beatDec']!.drumNotes.single.kind, 'triangle');
  });

  editorTest('the drum track is as it was: "+ sound", beatbox, no "sound" buttons', (tester) async {
    await open(tester, track: 'drums');
    expect(k('drum-sounds'), findsOneWidget);
    expect(k('pad-add'), findsNothing);
    expect(k('desktop-hum'), findsOneWidget);
    expect(grid(tester).pads, isNull);
    expect(k('pad-sound-L-kick'), findsNothing);
    expect(padKey(tester, 'L', 'kick'), 'A', reason: 'the drum desk counts its left hand from the bottom');
  });

  editorTest('phone: the launchpad and the Pads | Grid switch as they were', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    final state = tester.state(find.byType(EditScreen)) as EditScreenDebug;
    expect(state.debugSections.single.tracks['beatDec']!.drumKinds, isNull);
    expect(k('drum-desk-grid'), findsNothing);
    expect(k('pad-add'), findsNothing);
  });
}
