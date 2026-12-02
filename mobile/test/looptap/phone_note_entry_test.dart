// ui-021 (docs/specs/ui/ui-021-phone-note-entry.md, PWO-02): the phone's
// note entry on a melody / bass track. The pads and their tool row, the grid
// and its tools, the row for the picked notes, the "more" menus.
//
// The real editor on a landscape phone screen. The sound plugin is a fake
// that writes down the notes it is told. The numbers in the test names are
// the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/surfaces/live_pads.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';

/// Every note the editor sounds (not the metronome's).
class _Midi implements MidiPro {
  final List<int> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    if (channel != SynthEngine.clickChannel) notes.add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  final h = PhoneEditorHarness();
  final prefs = LoopPrefs.instance;
  late _Midi midi;

  setUp(() async {
    await h.setUp();
    prefs.resetGridLayout();
    midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    prefs.resetGridLayout();
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A song in A minor with a melody and a bass track (and drums).
  Song song({String id = 'entry'}) {
    final s = h.song(id: id, tracks: ['melody', 'bass', 'drums']);
    return Song.fromJson({...s.toJson(), 'key': 'A', 'scale': 'minor'});
  }

  /// Opens [s] on [track]'s editing surface.
  Future<void> openOn(
    WidgetTester tester,
    Song s, {
    String track = 'melody',
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    await h.open(tester, s, size: size, locale: locale, long: long, insets: insets);
    await phoneEditTrack(tester, track);
    midi.notes.clear();
  }

  /// Press and release the first pad; the notes it sounded.
  Future<List<int>> pressFirstPad(WidgetTester tester) async {
    midi.notes.clear();
    final pads = tester.getRect(find.byType(NotePads));
    final count = tester.widget<NotePads>(find.byType(NotePads)).visibleCount;
    final g = await tester.startGesture(Offset(pads.left + pads.width / count / 2, pads.center.dy));
    await tester.pump(const Duration(milliseconds: 60));
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    return [...midi.notes];
  }

  /// The option [key] of a row of options is the chosen one.
  bool segmentOn(WidgetTester tester, String key) =>
      tester.widget<Semantics>(find.ancestor(of: k(key), matching: find.byType(Semantics)).first).properties.selected ?? false;

  group('A. the pads', () {
    testWidgets('1. single | chord | power: one of the three, and the pads play it', (tester) async {
      await openOn(tester, song());
      expect(find.byType(NotePads), findsOneWidget, reason: 'a new install opens on the pads');
      expect(find.text('한 음'), findsOneWidget);
      expect(find.text('코드'), findsOneWidget);
      expect(find.text('파워'), findsOneWidget);
      expect(find.text('허밍'), findsOneWidget);
      expect(find.text('허밍 to MIDI'), findsNothing);
      expect(segmentOn(tester, 'phone-pad-mode-single'), isTrue);
      expect(await pressFirstPad(tester), hasLength(1));

      await tester.tap(k('phone-pad-mode-chord'));
      await tester.pump();
      expect(segmentOn(tester, 'phone-pad-mode-chord'), isTrue);
      expect(segmentOn(tester, 'phone-pad-mode-single'), isFalse);
      final chord = await pressFirstPad(tester);
      expect(chord, hasLength(3), reason: 'the key\'s triad');

      await tester.tap(k('phone-pad-mode-power'));
      await tester.pump();
      expect(segmentOn(tester, 'phone-pad-mode-power'), isTrue);
      expect(segmentOn(tester, 'phone-pad-mode-chord'), isFalse, reason: 'one of the three');
      final power = await pressFirstPad(tester);
      expect(power, hasLength(3));
      expect(power, isNot(chord), reason: 'root, fifth, octave: no third');
      expect((power..sort()).last - power.first, 12);

      await tester.tap(k('phone-pad-mode-single'));
      await tester.pump();
      expect(await pressFirstPad(tester), hasLength(1));
      expect(h.overflows, isEmpty);
    });

    testWidgets('1. the bass has no single | chord | power: it plays one note', (tester) async {
      await openOn(tester, song(), track: 'bass');
      expect(find.byType(NotePads), findsOneWidget);
      expect(k('phone-pad-mode-single'), findsNothing);
      expect(k('phone-pad-mode-chord'), findsNothing);
      expect(k('phone-pad-octave-value'), findsOneWidget, reason: 'the octave is there');
      expect(await pressFirstPad(tester), hasLength(1));
    });

    testWidgets('2. the octave stops at -2 and +2; the pads follow it', (tester) async {
      await openOn(tester, song());
      String value() => tester.widget<Text>(k('phone-pad-octave-value')).data!;
      expect(find.text('옥타브'), findsOneWidget);
      expect(value(), '0');
      final at0 = (await pressFirstPad(tester)).single;
      for (final want in ['+1', '+2', '+2']) {
        await tester.tap(k('phone-pad-octave-up'));
        await tester.pump();
        expect(value(), want);
      }
      expect((await pressFirstPad(tester)).single, at0 + 24);
      for (final want in ['+1', '0', '-1', '-2', '-2']) {
        await tester.tap(k('phone-pad-octave-down'));
        await tester.pump();
        expect(value(), want);
      }
      expect((await pressFirstPad(tester)).single, at0 - 24);
    });

    testWidgets('3. "more": the pad range, the instrument, notes from a MIDI file', (tester) async {
      var picked = 0;
      final s = song();
      await tester.binding.setSurfaceSize(kPhone);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(
        tester,
        EditScreen(
          key: const ValueKey('editor-more'),
          song: s,
          midiFilePicker: () async {
            picked++;
            return null;
          },
        ),
      );
      await phoneEditTrack(tester, 'melody');
      // neither is in the row any more
      expect(find.text('Piano 1'), findsNothing, reason: 'the instrument button left the row');
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      expect(k('phone-more-menu'), findsOneWidget);
      expect(find.text('음역'), findsOneWidget);
      expect(find.text('악기 바꾸기'), findsOneWidget);
      expect(find.text('MIDI 파일에서 가져오기'), findsOneWidget);

      // the range: one pad at a time, the pads follow, the menu stays open
      String range() => tester.widget<Text>(k('phone-more-range-value')).data!;
      int offset() => tester.widget<NotePads>(find.byType(NotePads)).offset;
      final before = range(), at = offset();
      await tester.tap(k('phone-more-range-plus'));
      await tester.pump();
      expect(offset(), at + 1);
      expect(range(), isNot(before));
      expect(k('phone-more-menu'), findsOneWidget);
      await tester.tap(k('phone-more-range-minus'));
      await tester.pump();
      expect(offset(), at);
      expect(range(), before);

      // the instrument window
      await tester.tap(k('phone-more-instrument'));
      await tester.pumpAndSettle();
      expect(k('phone-more-menu'), findsNothing, reason: 'an action closes the menu');
      final sheet = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_InstrumentSheet');
      expect(sheet, findsOneWidget);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();

      // notes from a MIDI file: the file picker
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-more-midi'));
      await tester.pumpAndSettle();
      expect(picked, 1);
      expect(k('phone-more-menu'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('4. pads | grid is remembered for melody and bass, and kept when the app starts again', (tester) async {
      expect(prefs.editSurface.value, 'pads', reason: 'a new install');
      await openOn(tester, song(id: 'a'));
      expect(find.byType(NotePads), findsOneWidget);
      expect(segmentOn(tester, 'phone-surface-pads'), isTrue);
      await tester.tap(k('phone-surface-grid'));
      await tester.pumpAndSettle();
      expect(find.byType(StepGrid), findsOneWidget);
      expect(find.byType(NotePads), findsNothing);
      expect(prefs.editSurface.value, 'grid', reason: 'the saved value the desktop uses');
      expect(k('phone-pad-mode-single'), findsNothing, reason: 'the pads\' buttons go with the pads');
      expect(k('phone-pad-octave-value'), findsNothing);
      // the bass follows
      await phoneEditTrack(tester, 'bass');
      expect(find.byType(StepGrid), findsOneWidget);
      // another song, opened later
      await openOn(tester, song(id: 'b'));
      expect(find.byType(StepGrid), findsOneWidget);
      // and back to the pads
      await tester.tap(k('phone-surface-pads'));
      await tester.pumpAndSettle();
      expect(prefs.editSurface.value, 'pads');
      await openOn(tester, song(id: 'c'), track: 'bass');
      expect(find.byType(NotePads), findsOneWidget);
    });

    testWidgets('a drum track keeps its row: the kit, pads | grid, hum, no "more"', (tester) async {
      await openOn(tester, song(), track: 'drums');
      expect(k('phone-surface-pads'), findsOneWidget);
      expect(find.text('허밍'), findsOneWidget);
      expect(k('phone-tool-more'), findsNothing);
      expect(k('phone-pad-mode-single'), findsNothing);
      expect(k('phone-pad-octave-value'), findsNothing);
      // its own side: a pitched track's choice does not move it
      await phoneEditTrack(tester, 'melody');
      await tester.tap(k('phone-surface-grid'));
      await tester.pumpAndSettle();
      await phoneEditTrack(tester, 'drums');
      expect(segmentOn(tester, 'phone-surface-pads'), isTrue);
    });

    for (final (name, size, locale, long, insets) in const [
      ('844', kPhone, 'ko', false, EdgeInsets.zero),
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('22. the pads and their row fit: $name', (tester) async {
        await openOn(tester, song(id: 'fit-$name'), size: size, locale: locale, long: long, insets: insets);
        expect(find.byType(NotePads), findsOneWidget);
        expect(h.overflows, isEmpty);
        // "hum" and "more" stay on the screen whatever the row holds
        final width = size.width - insets.right;
        expect(tester.getRect(k('phone-hum')).right, lessThanOrEqualTo(width));
        expect(tester.getRect(k('phone-tool-more')).right, lessThanOrEqualTo(width));
        expect(tester.getSize(k('phone-tool-more')).width, greaterThanOrEqualTo(44));
        // the menu fits the screen too
        await tester.tap(k('phone-tool-more'));
        await tester.pumpAndSettle();
        final menu = tester.getRect(k('phone-more-menu'));
        expect(menu.top, greaterThanOrEqualTo(0));
        expect(menu.bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(menu.right, lessThanOrEqualTo(width));
        expect(h.overflows, isEmpty);
        Navigator.of(tester.element(k('phone-more-menu'))).pop();
        await tester.pumpAndSettle();
      });
    }
  });
}
