// ui-030 D (docs/specs/ui/ui-030-phone-small-sheets.md, PWO-10): the
// phone's windows for the picked notes, in the small frame under the
// editor's two rows: quantize, humanize, arpeggio, the chord kind, split,
// "more"; and "convert to MIDI" in the middle of the screen.
//
// First the windows by themselves on a bare phone screen (their columns,
// what the apply button says, every size); then in the real editor (what
// they do to the notes). The numbers in the test names are the spec's
// acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/vocal_midi.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/phone_note_windows.dart';
import 'package:humming/looptap/widgets/sheets/phone_sheet.dart';
import 'package:humming/looptap/widgets/sheets/vocal_midi_sheet.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';
import '../support/phone_sheets.dart';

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

class _Store extends LoopStore {
  @override
  bool get loaded => true;
}

class _Service extends VocalMidiService {
  final pending = Completer<VocalMidiAnalysis>();
  int calls = 0;
  @override
  Future<VocalMidiAnalysis> convert(
    VocalClip clip, {
    required int bpm,
    required int bars,
    required String keyRoot,
    required String scale,
    required double swing,
  }) {
    calls++;
    return pending.future;
  }
}

class _Analysis extends VocalMidiAnalysis {
  _Analysis()
    : super(
        [PitchNote(midi: 64, freq: 329, step: 3, dur: 2, sourceMidi: 63)],
        File('unused-test-preview.wav'),
        VocalMidiAudio(Uint8List(0), .5, .375),
      );
  @override
  Future<void> dispose() async {}
}

const _sizes = [
  ('844', kPhone, EdgeInsets.zero, 'ko', false),
  ('notch', kPhone, kPhoneInsets, 'ko', false),
  ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
  ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
  ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
];

void main() {
  final prefs = LoopPrefs.instance;
  Finder k(String key) => find.byKey(ValueKey(key));
  Finder inside(String column, Finder what) => find.descendant(of: k(column), matching: what);

  void resetTools() {
    prefs.quantizeGrid.value = 'sixteenth';
    prefs.quantizeStrength.value = 100;
    prefs.quantizeEnds.value = false;
    prefs.chordType.value = 'diatonic3';
    prefs.chordInversion.value = 0;
    prefs.arpStyle.value = 'up';
    prefs.arpGrid.value = 'sixteenth';
    prefs.arpGate.value = 100;
    prefs.arpOctaves.value = 1;
    prefs.arpKeepOriginal.value = false;
  }

  // ── the windows by themselves ─────────────────────────────────────
  group('the windows', () {
    final overflows = <String>[];
    Object? result;
    var closed = false;

    setUp(() {
      resetTools();
      overflows.clear();
    });
    tearDown(resetTools);

    /// [open]'s window on a bare phone screen.
    Future<void> show(
      WidgetTester tester,
      Future<Object?> Function(BuildContext) open, {
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
      bool long = false,
    }) async {
      collectOverflows(overflows);
      result = null;
      closed = false;
      final host = await pumpPhoneHost(tester, store: _Store(), size: size, insets: insets, locale: locale, long: long);
      unawaited(
        open(host).then((value) {
          result = value;
          closed = true;
        }),
      );
      await tester.pumpAndSettle();
    }

    /// The frame is the small one, under the editor's two rows, on the
    /// screen.
    void expectPlaced(WidgetTester tester, Size size, EdgeInsets insets) {
      final rect = phoneSheetRect(tester);
      expect(rect.top, kPhoneNoteWindowTop);
      expect(rect.width, lessThanOrEqualTo(720));
      expect(rect.left, greaterThanOrEqualTo(insets.left + 8));
      expect(rect.right, lessThanOrEqualTo(size.width - insets.right - 8));
      expect(rect.bottom, lessThanOrEqualTo(size.height - 8));
    }

    testWidgets('15. quantize: the grid on the left; the strength, "ends too" and the buttons on the right', (tester) async {
      await show(tester, (c) => showPhoneQuantizeWindow(c, canApply: true, selected: 2));
      expectPlaced(tester, kPhone, EdgeInsets.zero);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '박자 맞추기');
      expect(inside('phone-sheet-left', find.byType(ChoiceChip)), findsNWidgets(6));
      expect(inside('phone-sheet-right', k('quantize-strength')), findsOneWidget);
      expect(inside('phone-sheet-right', k('quantize-ends')), findsOneWidget);
      expect(inside('phone-sheet-left', k('quantize-strength')), findsNothing);
      expect(find.text('음 2개에 적용'), findsOneWidget);
      expect(find.text('취소'), findsOneWidget);
      expect(tester.getSize(k('quantize-apply')).height, 44);
      expect(tester.getSize(k('quantize-cancel')).height, 44);
      expect(tester.getSize(k('phone-sheet-close')).height, greaterThanOrEqualTo(44));
      // as high as what is in it
      expect(phoneSheetRect(tester).height, lessThan(260));

      await tester.tap(k('quantize-grid-eighth'));
      await tester.pumpAndSettle();
      expect(prefs.quantizeGrid.value, 'eighth');
      await tester.tap(k('quantize-ends'));
      await tester.pumpAndSettle();
      expect(prefs.quantizeEnds.value, isTrue);
      await tester.tap(k('quantize-apply'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, isTrue);
      expect(overflows, isEmpty);
    });

    testWidgets('16. nothing picked: "apply to the whole track"; "cancel", "close" and a press outside apply nothing', (tester) async {
      await show(tester, (c) => showPhoneQuantizeWindow(c, canApply: true, showEnds: false));
      expect(find.text('트랙 전체에 적용'), findsOneWidget);
      expect(k('quantize-ends'), findsNothing, reason: 'a drum grid has no ends');
      await tester.tap(k('quantize-cancel'));
      await tester.pumpAndSettle();
      expect((closed, result), (true, false));

      await show(tester, (c) => showPhoneQuantizeWindow(c, canApply: true));
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect((closed, result), (true, false));

      await show(tester, (c) => showPhoneQuantizeWindow(c, canApply: true));
      await tester.tapAt(const Offset(20, 370));
      await tester.pumpAndSettle();
      expect((closed, result), (true, false));

      // nothing to apply it to: the button does nothing
      await show(tester, (c) => showPhoneQuantizeWindow(c, canApply: false, selected: 1));
      expect(find.text('음 1개에 적용'), findsOneWidget);
      await tester.tap(k('quantize-apply'));
      await tester.pumpAndSettle();
      expect(closed, isFalse);
    });

    testWidgets('17. arpeggio: the direction and the rate on the left; the sliders, the switch and the buttons on the right', (tester) async {
      await show(tester, (c) => showPhoneArpWindow(c, canApply: true, selected: 3));
      expectPlaced(tester, kPhone, EdgeInsets.zero);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '아르페지오');
      expect(inside('phone-sheet-left', find.byType(ChoiceChip)), findsNWidgets(11), reason: 'five directions, six rates');
      for (final key in ['arp-gate', 'arp-octaves', 'arp-keep-original']) {
        expect(inside('phone-sheet-right', k(key)), findsOneWidget, reason: key);
      }
      expect(find.text('음 3개에 적용'), findsOneWidget);
      await tester.tap(k('arp-style-down'));
      await tester.pumpAndSettle();
      expect(prefs.arpStyle.value, 'down');
      await tester.tap(k('arp-rate-eighth'));
      await tester.pumpAndSettle();
      expect(prefs.arpGrid.value, 'eighth');
      await tester.tap(k('arp-apply'));
      await tester.pumpAndSettle();
      expect((closed, result), (true, true));
      expect(overflows, isEmpty);
    });

    testWidgets('17. the chord kind: thirteen kinds on the left, the inversion on the right; a press sets it at once', (tester) async {
      await show(tester, (c) => showPhoneChordTypeWindow(c, chromatic: false));
      expectPlaced(tester, kPhone, EdgeInsets.zero);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '코드 종류');
      expect(inside('phone-sheet-left', find.byType(ChoiceChip)), findsNWidgets(ChordType.values.length));
      expect(ChordType.values, hasLength(13));
      expect(inside('phone-sheet-right', k('chord-inversion')), findsOneWidget);
      expect(k('chord-apply'), findsNothing, reason: 'no apply button, as before');
      await tester.tap(k('chord-type-major'));
      await tester.pumpAndSettle();
      expect(prefs.chordType.value, 'major');
      await tester.tap(inside('chord-inversion', find.text('2')));
      await tester.pumpAndSettle();
      expect(prefs.chordInversion.value, 2);
      expect(closed, isFalse);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(overflows, isEmpty);
    });

    testWidgets('17. the chord kind in a song without a seven-note scale: the kinds that follow the scale are off', (tester) async {
      await show(tester, (c) => showPhoneChordTypeWindow(c, chromatic: true));
      expect(tester.widget<ChoiceChip>(k('chord-type-diatonic3')).onSelected, isNull);
      expect(tester.widget<ChoiceChip>(k('chord-type-major')).onSelected, isNotNull);
    });

    testWidgets('17. humanize: the two ranges and the buttons', (tester) async {
      await show(tester, (c) => showPhoneHumanizeWindow(c, canApply: true, selected: 4));
      expectPlaced(tester, kPhone, EdgeInsets.zero);
      expect(phoneSheetRect(tester).width, lessThanOrEqualTo(480));
      for (final key in ['humanize-timing', 'humanize-velocity', 'humanize-cancel', 'humanize-apply']) {
        expect(k(key), findsOneWidget, reason: key);
      }
      expect(find.text('음 4개에 적용'), findsOneWidget);
      await tester.tap(k('humanize-apply'));
      await tester.pumpAndSettle();
      expect((closed, result), (true, true));
      expect(overflows, isEmpty);
    });

    testWidgets('17, 18. split: the playhead, the middle and n parts on the left; a grid on the right', (tester) async {
      await show(tester, showPhoneSplitWindow);
      expectPlaced(tester, kPhone, EdgeInsets.zero);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '자르기');
      for (final key in ['split-playhead', 'split-middle', 'chop-parts', 'chop-parts-apply']) {
        expect(inside('phone-sheet-left', k(key)), findsOneWidget, reason: key);
      }
      for (final grid in ['quarter', 'eighth', 'sixteenth', 'thirtySecond']) {
        expect(inside('phone-sheet-right', k('chop-grid-$grid')), findsOneWidget, reason: grid);
        expect(tester.getSize(k('chop-grid-$grid')).height, greaterThanOrEqualTo(44));
      }
      expect(overflows, isEmpty, reason: '18. it overflowed 844 x 390 as a sheet from the bottom');
      await tester.tap(k('chop-grid-eighth'));
      await tester.pumpAndSettle();
      final split = result! as PhoneSplit;
      expect(split.kind, PhoneSplitKind.grid);
      expect(split.grid!.name, 'eighth');

      await show(tester, showPhoneSplitWindow);
      await tester.drag(k('chop-parts'), const Offset(40, 0));
      await tester.pumpAndSettle();
      await tester.tap(k('chop-parts-apply'));
      await tester.pumpAndSettle();
      final parts = result! as PhoneSplit;
      expect(parts.kind, PhoneSplitKind.parts);
      expect(parts.parts, greaterThan(2));

      await show(tester, showPhoneSplitWindow);
      await tester.tap(k('split-middle'));
      await tester.pumpAndSettle();
      expect((result! as PhoneSplit).kind, PhoneSplitKind.middle);
    });

    for (final (name, size, insets, locale, long) in _sizes) {
      testWidgets('every window fits and nothing overflows: $name', (tester) async {
        for (final (id, open) in <(String, Future<Object?> Function(BuildContext))>[
          ('quantize', (c) => showPhoneQuantizeWindow(c, canApply: true, selected: 12)),
          ('humanize', (c) => showPhoneHumanizeWindow(c, canApply: true, selected: 12)),
          ('arp', (c) => showPhoneArpWindow(c, canApply: true, selected: 12)),
          ('chord', (c) => showPhoneChordTypeWindow(c, chromatic: false)),
          ('split', showPhoneSplitWindow),
        ]) {
          await show(tester, open, size: size, insets: insets, locale: locale, long: long);
          expect(k('$id-window'), findsOneWidget);
          expectPlaced(tester, size, insets);
          expect(overflows, isEmpty, reason: id);
          await tester.tap(k('phone-sheet-close'));
          await tester.pumpAndSettle();
          expect(closed, isTrue, reason: id);
        }
      });
    }
  });

  // ── in the editor ─────────────────────────────────────────────────
  group('in the editor', () {
    final h = PhoneEditorHarness();
    late _Midi midi;

    setUp(() async {
      await h.setUp();
      prefs.resetGridLayout();
      resetTools();
      midi = _Midi();
      SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
    });
    tearDown(() async {
      SynthEngine().debugUseMidiPro(null);
      prefs.resetGridLayout();
      resetTools();
      await h.tearDown();
    });

    PitchNote note(int midi, int step, {int dur = 2}) =>
        PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 100);

    /// A song in A minor with [notes] on its melody track, open on the
    /// melody's grid.
    Future<void> openGrid(WidgetTester tester, List<PitchNote> notes, {Size size = kPhone, String locale = 'ko'}) async {
      final s = h.song(id: 'windows', tracks: ['melody', 'bass', 'drums']);
      final song = Song.fromJson({...s.toJson(), 'key': 'A', 'scale': 'minor'});
      song.sections.first.tracks['melody'] = TrackData(notes: notes);
      prefs.editSurface.value = 'grid';
      await h.open(tester, song, size: size, locale: locale);
      await phoneEditTrack(tester, 'melody');
      expect(find.byType(StepGrid), findsOneWidget);
    }

    PitchGridSurface roll(WidgetTester tester) => tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));

    List<(int, int, int)> melody(WidgetTester tester) {
      final notes = [...h.editor(tester).debugSections.first.tracks['melody']!.pitchNotes]
        ..sort((a, b) => a.step != b.step ? a.step.compareTo(b.step) : a.midi.compareTo(b.midi));
      return [for (final n in notes) (n.midi, n.step, n.dur)];
    }

    /// The point of [step] on [midi]'s row.
    Offset at(WidgetTester tester, double step, int midi) {
      final lane = tester.getRect(k('pitch-grid-lane'));
      final highToLow = [for (final r in roll(tester).ladder) r.midi].reversed.toList();
      final row = highToLow.indexOf(midi);
      expect(row, isNot(-1), reason: 'the row of $midi is in the roll');
      return Offset(lane.left + step * lane.width / roll(tester).steps, lane.top + (row + .5) * roll(tester).look!.rowHeight);
    }

    /// The pick tool, then a tap on each of [notes] (step, midi).
    Future<void> pick(WidgetTester tester, List<(double, int)> notes) async {
      await tester.tap(k('phone-tool-pick'));
      await tester.pump();
      for (final (step, midi) in notes) {
        await tester.tapAt(at(tester, step, midi));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(roll(tester).selected, hasLength(notes.length));
    }

    Future<void> undo(WidgetTester tester) async {
      await tester.tap(k('phone-undo'));
      await tester.pump();
    }

    testWidgets('15. quantize from the row of picked notes: the small window, "apply to 2 notes", one undo', (tester) async {
      await openGrid(tester, [note(69, 1), note(72, 9), note(76, 17)]);
      await pick(tester, [(2, 69), (10, 72)]);
      await tester.longPress(k('phone-sel-quantize'));
      await tester.pumpAndSettle();
      expect(k('quantize-window'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing, reason: 'no sheet from the bottom');
      expect(phoneSheetRect(tester).top, kPhoneNoteWindowTop);
      expect(find.text('박자 맞추기'), findsWidgets);
      expect(find.text('퀀타이즈'), findsNothing);
      expect(find.text('음 2개에 적용'), findsOneWidget);
      await tester.tap(k('quantize-grid-quarter'));
      await tester.pumpAndSettle();
      await tester.tap(k('quantize-apply'));
      await tester.pumpAndSettle();
      expect(k('quantize-window'), findsNothing);
      expect(melody(tester), [(69, 0, 2), (72, 8, 2), (76, 17, 2)], reason: 'the two picked notes, not the third');
      await undo(tester);
      expect(melody(tester), [(69, 1, 2), (72, 9, 2), (76, 17, 2)], reason: 'one undo');
      expect(h.overflows, isEmpty);
    });

    testWidgets('17. arpeggio from the row: "apply to 3 notes" makes the chord an arpeggio (one undo)', (tester) async {
      final chord = [note(69, 0, dur: 8), note(72, 0, dur: 8), note(76, 0, dur: 8)];
      await openGrid(tester, chord);
      await pick(tester, [(1, 69), (1, 72), (1, 76)]);
      final before = melody(tester);
      await tester.longPress(k('phone-sel-arp'));
      await tester.pumpAndSettle();
      expect(k('arp-window'), findsOneWidget);
      expect(find.text('음 3개에 적용'), findsOneWidget);
      await tester.tap(k('arp-apply'));
      await tester.pumpAndSettle();
      expect(k('arp-window'), findsNothing);
      final after = melody(tester);
      expect(after, isNot(before));
      expect(after.length, greaterThan(3));
      expect({for (final n in after) n.$2}.length, greaterThan(1), reason: 'one after another');
      await undo(tester);
      expect(melody(tester), before);
      expect(h.overflows, isEmpty);
    });

    testWidgets('17. the chord kind from "add a chord" (a long press) and from the row: the small window', (tester) async {
      await openGrid(tester, [note(69, 0, dur: 4), note(72, 8, dur: 4)]);
      await tester.longPress(k('phone-add-chord'));
      await tester.pumpAndSettle();
      expect(k('chord-window'), findsOneWidget);
      expect(find.text('코드 종류'), findsOneWidget);
      await tester.tap(k('chord-type-m7'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect(prefs.chordType.value, 'm7');

      await pick(tester, [(9, 72)]);
      await tester.longPress(k('phone-sel-chord'));
      await tester.pumpAndSettle();
      expect(k('chord-window'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(k('chord-type-m7')).selected, isTrue);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect(h.overflows, isEmpty);
    });

    testWidgets('17. "more": the small window in two columns with the buttons there were; split and humanize open over it', (tester) async {
      await openGrid(tester, [note(69, 0, dur: 4), note(72, 8, dur: 4), note(76, 16, dur: 2)]);
      await pick(tester, [(9, 72)]);
      await tester.tap(k('phone-sel-more'));
      await tester.pumpAndSettle();
      expect(k('phone-more-sheet'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(phoneSheetRect(tester).top, kPhoneNoteWindowTop);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '음 1개');
      for (final key in [
        'phone-duplicate',
        'phone-octave-down',
        'phone-octave-up',
        'phone-pitch-down',
        'phone-pitch-up',
        'phone-length-down',
        'phone-length-up',
      ]) {
        expect(inside('phone-sheet-left', k(key)), findsOneWidget, reason: key);
      }
      for (final key in [
        'note-fit-scale',
        'note-quantize',
        'note-quantize-settings',
        'note-split',
        'note-glue',
        'note-humanize',
        'note-humanize-settings',
        'note-chord-stamp',
        'note-arpeggiate',
        'note-arpeggiate-settings',
        'note-legato',
        'note-velocity-deviation',
        'note-duplicate',
        'note-delete',
        'note-mute',
        'note-lock',
      ]) {
        expect(inside('phone-sheet-right', k(key)), findsOneWidget, reason: key);
      }
      expect(find.textContaining('확률'), findsNothing, reason: 'the phone has no play chance');
      expect(h.overflows, isEmpty);

      // a button does what it did, and the window follows the grid
      await tester.tap(k('phone-octave-down'));
      await tester.pumpAndSettle();
      expect(melody(tester), contains((60, 8, 4)));

      // split, over the window
      await tester.ensureVisible(k('note-split'));
      await tester.pumpAndSettle();
      await tester.tap(k('note-split'));
      await tester.pumpAndSettle();
      expect(k('split-window'), findsOneWidget);
      await tester.tap(k('split-middle'));
      await tester.pumpAndSettle();
      expect(k('split-window'), findsNothing);
      expect(melody(tester), containsAll([(60, 8, 2), (60, 10, 2)]));
      expect(k('phone-more-sheet'), findsOneWidget, reason: 'the window under it stays');

      // humanize's settings, over the window
      await tester.ensureVisible(k('note-humanize-settings'));
      await tester.pumpAndSettle();
      await tester.tap(k('note-humanize-settings'));
      await tester.pumpAndSettle();
      expect(k('humanize-window'), findsOneWidget);
      await tester.tap(k('humanize-cancel'));
      await tester.pumpAndSettle();
      expect(k('humanize-window'), findsNothing);
      expect(k('phone-more-sheet'), findsOneWidget);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect(k('phone-more-sheet'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    for (final (name, size, locale) in const [('667', kPhoneSmall, 'ko'), ('en 667', kPhoneSmall, 'en')]) {
      testWidgets('17. "more" fits and every button is reached: $name', (tester) async {
        await openGrid(tester, [note(69, 0, dur: 4), note(72, 8, dur: 4)], size: size, locale: locale);
        await pick(tester, [(9, 72)]);
        await tester.tap(k('phone-sel-more'));
        await tester.pumpAndSettle();
        final rect = phoneSheetRect(tester);
        expect(rect.bottom, lessThanOrEqualTo(size.height - 8));
        for (final key in ['phone-length-up', 'note-lock']) {
          await tester.ensureVisible(k(key));
          await tester.pumpAndSettle();
          expect(rect.contains(tester.getCenter(k(key))), isTrue, reason: key);
        }
        expect(h.overflows, isEmpty);
      });
    }

    testWidgets('20. the section keeps playing while a window is open', (tester) async {
      await openGrid(tester, [for (var i = 0; i < 8; i++) note(69, i * 4)]);
      await pick(tester, [(0.5, 69)]);
      await tester.tap(k('phone-play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.longPress(k('phone-sel-quantize'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(k('quantize-window'), findsOneWidget);
      midi.notes.clear();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(midi.notes, isNotEmpty, reason: 'still playing');
      await tester.tap(k('quantize-cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(k('quantize-window'), findsNothing);
      await tester.tap(k('phone-play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  // ── convert to MIDI ───────────────────────────────────────────────
  group('convert to MIDI', () {
    final overflows = <String>[];

    setUp(() {
      LayoutMode.debugDesktopOverride = false;
      overflows.clear();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final channel in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers.global/events']) {
        messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
      }
      messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'), (call) async {
        if (call.method == 'create') {
          final id = (call.arguments as Map)['playerId'];
          messenger.setMockMethodCallHandler(MethodChannel('xyz.luan/audioplayers/events/$id'), (_) async => null);
        }
        return null;
      });
    });
    tearDown(() => LayoutMode.debugDesktopOverride = null);

    Future<({_Service service, VocalMidiResult? Function() result})> open(
      WidgetTester tester, {
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
      bool long = false,
    }) async {
      collectOverflows(overflows);
      final service = _Service();
      VocalMidiResult? applied;
      final host = await pumpPhoneHost(tester, store: _Store(), size: size, insets: insets, locale: locale, long: long);
      unawaited(
        showPhoneSheet<VocalMidiResult>(
          host,
          builder:
              (_) => VocalMidiSheet(
                clip: VocalClip(path: 'original.wav'),
                bpm: 120,
                bars: 2,
                keyRoot: 'C',
                scale: 'minor',
                swing: 0,
                service: service,
              ),
        ).then((value) => applied = value),
      );
      await tester.pumpAndSettle();
      return (service: service, result: () => applied);
    }

    testWidgets('21. the small window: the words on the left; three sounds, "cancel" and "convert" on the right', (tester) async {
      final w = await open(tester);
      expect(k('midi-window'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      final rect = phoneSheetRect(tester);
      expect(rect.width, lessThanOrEqualTo(720));
      expect((rect.center.dy - 195).abs(), lessThan(1), reason: 'in the middle');
      expect(inside('phone-sheet-right', find.byType(ChoiceChip)), findsNWidgets(3));
      expect(inside('phone-sheet-left', find.byType(ChoiceChip)), findsNothing);
      expect(tester.getSize(k('midi-convert')).height, 44);
      expect(tester.getSize(k('midi-cancel')).height, 44);

      await tester.tap(k('midi-sound-24'));
      await tester.pump();
      await tester.tap(k('midi-convert'));
      await tester.pump();
      expect(w.service.calls, 1);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      w.service.pending.complete(_Analysis());
      await tester.pumpAndSettle();
      expect(k('midi-convert'), findsNothing);
      expect(k('midi-add'), findsOneWidget);
      expect(k('midi-raw'), findsOneWidget);
      expect(w.result(), isNull, reason: 'it waits for "add"');
      expect(overflows, isEmpty);
      await tester.tap(k('midi-add'));
      await tester.pumpAndSettle();
      expect(k('midi-window'), findsNothing);
      expect(w.result()!.program, 24);
      expect(w.result()!.notes.single.midi, 64);
    });

    testWidgets('21. a conversion that fails says so and can be tried again; "cancel" adds nothing', (tester) async {
      final w = await open(tester);
      await tester.tap(k('midi-convert'));
      await tester.pump();
      w.service.pending.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(k('midi-error'), findsOneWidget);
      expect(find.text('다시 시도'), findsOneWidget);
      await tester.tap(k('midi-cancel'));
      await tester.pumpAndSettle();
      expect(k('midi-window'), findsNothing);
      expect(w.result(), isNull);
      expect(overflows, isEmpty);
    });

    for (final (name, size, insets, locale, long) in _sizes) {
      testWidgets('the window fits before and after the conversion: $name', (tester) async {
        final w = await open(tester, size: size, insets: insets, locale: locale, long: long);
        var rect = phoneSheetRect(tester);
        expect(rect.left, greaterThanOrEqualTo(insets.left + 8));
        expect(rect.bottom, lessThanOrEqualTo(size.height - 8));
        await tester.tap(k('midi-convert'));
        await tester.pump();
        w.service.pending.complete(_Analysis());
        await tester.pumpAndSettle();
        rect = phoneSheetRect(tester);
        expect(rect.top, greaterThanOrEqualTo(8));
        expect(rect.bottom, lessThanOrEqualTo(size.height - 8));
        expect(overflows, isEmpty);
        await tester.tap(k('midi-cancel'));
        await tester.pumpAndSettle();
      });
    }
  });
}
