// ui-027 A (docs/specs/ui/ui-027-phone-names.md, PWO-08): the old names
// that were left on the phone's screens. The chromatic scale ("크로매틱"),
// "강약" in the solo notice and the guitar stroke window, the chord
// window's "전위".
//
// The numbers in the test names are the spec's acceptance tests. (The song
// card's key chip is in song_card_test.dart; the words of the text files in
// test/l10n/names_test.dart.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/arp_sheet.dart';
import 'package:humming/looptap/widgets/sheets/chord_type_sheet.dart';
import 'package:humming/looptap/widgets/sheets/guitar_stroke_panel.dart';
import 'package:humming/looptap/widgets/sheets/key_sheet.dart';
import 'package:humming/looptap/widgets/sheets/phone_note_windows.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  @override
  bool get loaded => true;
}

void main() {
  Finder k(String key) => find.byKey(ValueKey(key));

  test('1. the chromatic scale has one name on every screen', () {
    final ko = lookupL10n(const Locale('ko')), en = lookupL10n(const Locale('en'));
    expect(ltScaleLabel(ko, 'chromatic'), '크로매틱');
    expect(ltScaleLabel(en, 'chromatic'), 'Chromatic');
    expect(ltScaleLabel(ko, 'minor'), '마이너');
    // (every scale the app has reads as a word of the language)
    for (final scale in kScales.keys) {
      expect(ltScaleLabel(ko, scale), isNot(scale), reason: scale);
    }
  });

  test('6, 7. the desktop words that were old: the count-in button, the hum window', () {
    final ko = lookupL10n(const Locale('ko')), en = lookupL10n(const Locale('en'));
    expect(ko.topCountInOn, '준비 박자 켜짐 · 눌러서 끄기');
    expect(ko.topCountInOff, '준비 박자 꺼짐 · 눌러서 켜기');
    expect(ko.humWindowTitle('멜로디'), '허밍 · 멜로디');
    expect(en.humWindowTitle('Melody'), 'Hum · Melody');
    expect(en.quantizeEndsToo, 'Fix ends too');
  });

  group('the phone editor', () {
    final h = PhoneEditorHarness();
    setUp(h.setUp);
    tearDown(h.tearDown);

    Song song({String scale = 'chromatic'}) =>
        Song.fromJson({...h.song(tracks: ['melody', 'bass', 'drums']).toJson(), 'key': 'C', 'scale': scale});

    for (final (locale, name, minor) in const [('ko', '크로매틱', '마이너'), ('en', 'Chromatic', 'Minor')]) {
      testWidgets('1. the key chip and the key window say "$name"', (tester) async {
        await h.open(tester, song(), locale: locale);
        // (the English top bar is wider: on an 844 px phone its key chip
        // shows the root alone)
        final chip = find.descendant(of: k('phone-key'), matching: find.textContaining(name));
        if (locale == 'ko') expect(chip, findsOneWidget);
        expect(find.textContaining('chromatic'), findsNothing);
        await tester.tap(k('phone-key'));
        await tester.pumpAndSettle();
        expect(find.text(name), findsWidgets);
        expect(find.text('chromatic'), findsNothing);
        // another scale, then back: the chip follows
        await tester.tap(find.text(minor).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.text(name).last)).pop();
        await tester.pumpAndSettle();
        if (locale == 'ko') expect(chip, findsOneWidget);
        expect(find.textContaining('chromatic'), findsNothing);
        expect(h.overflows, isEmpty);
      });
    }

    testWidgets('1. 667 x 375, the long texts: the key window fits', (tester) async {
      await h.open(tester, song(), size: kPhoneSmall, insets: kPhoneInsets, long: true);
      await tester.tap(k('phone-key'));
      await tester.pumpAndSettle();
      expect(h.overflows, isEmpty);
    });

    testWidgets('11. a song with notes that only sound sometimes: nothing is asked, and the chance is kept', (tester) async {
      final s = song(scale: 'minor');
      s.sections.first.tracks['melody'] = TrackData(
        notes: [
          PitchNote(midi: 69, freq: midiToFreq(69), step: 0, dur: 4, chance: .5),
          PitchNote(midi: 72, freq: midiToFreq(72), step: 8, dur: 4),
        ],
      );
      await h.open(tester, s);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      expect(k('phone-sheet'), findsNothing);
      await phoneEditTrack(tester, 'melody');
      expect(find.byType(Dialog), findsNothing);
      // no control for it on the phone
      expect(find.textContaining('확률'), findsNothing);
      final saved = await h.save(tester);
      expect([for (final n in saved.sections.first.tracks['melody']!.pitchNotes) n.chance], [.5, 1.0]);
      expect(h.overflows, isEmpty);
    });

    testWidgets('12. no groove or swing button on the phone: the mixer, a track window, the playback settings', (tester) async {
      await h.open(tester, song(scale: 'minor')..swing = .3);
      await showPhoneArrange(tester);
      Future<void> none() async {
        for (final word in ['그루브', '스윙', '확률']) {
          expect(find.textContaining(word), findsNothing, reason: word);
        }
      }

      await none();
      await tester.tap(k('phone-mixer'));
      await tester.pumpAndSettle();
      await none();
      await tester.tap(k('phone-mixer-close'));
      await tester.pumpAndSettle();
      await tester.longPress(k('track-name-melody'));
      await tester.pumpAndSettle();
      await none();
      await tester.tap(k('track-sheet-close'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-bpm'));
      await tester.pumpAndSettle();
      await none();
      Navigator.of(tester.element(k('playback-settings'))).pop();
      await tester.pumpAndSettle();
      // the value stays in the song
      expect((await h.save(tester)).swing, .3);
    });

    testWidgets('3. a soloed track whose notes are very soft: "노트 강약 …", not "세기"', (tester) async {
      final s = song(scale: 'minor');
      s.sections.first.tracks['melody'] = TrackData(
        notes: [
          for (final (i, v) in const [3, 6, 8].indexed)
            PitchNote(midi: 69, freq: midiToFreq(69), step: i * 4, dur: 2, velocity: v),
        ],
      );
      await h.open(tester, s);
      await showPhoneArrange(tester);
      await tester.tap(k('solo-melody'));
      await tester.pumpAndSettle();
      // (the track by its name in the track list, not "Melody")
      expect(find.textContaining('멜로디: 노트 강약 3–8/127'), findsOneWidget);
      expect(find.textContaining('Melody'), findsNothing);
      expect(find.textContaining('세기'), findsNothing);
      expect(h.overflows, isEmpty);
    });
  });

  group('the windows', () {
    final overflows = <String>[];
    final prefs = LoopPrefs.instance;
    setUp(overflows.clear);

    Future<BuildContext> host(WidgetTester tester, {Size size = kPhone, String locale = 'ko', bool long = false}) {
      collectOverflows(overflows);
      return pumpPhoneHost(tester, store: _Store(), size: size, insets: kPhoneInsets, locale: locale, long: long);
    }

    testWidgets('4. the guitar stroke window: "↓ 강약", "↑ 강약"', (tester) async {
      final context = await host(tester);
      showGuitarStrokePanel(context, canApply: true, canRevert: false);
      await tester.pumpAndSettle();
      expect(find.textContaining('↓ 강약'), findsOneWidget);
      expect(find.textContaining('↑ 강약'), findsOneWidget);
      expect(find.textContaining('세기'), findsNothing);
    });

    testWidgets('5. the phone chord window says "전위"; the desktop sheet keeps its words', (tester) async {
      var context = await host(tester);
      showPhoneChordTypeWindow(context, chromatic: false);
      await tester.pumpAndSettle();
      expect(find.text('전위'), findsOneWidget);
      expect(find.textContaining('클릭'), findsNothing);
      expect(overflows, isEmpty);

      context = await host(tester, size: const Size(1280, 720));
      showChordTypeSheet(context, chromatic: false);
      await tester.pumpAndSettle();
      expect(find.text('전위 (클릭 위치에 찍을 때)'), findsOneWidget);
      prefs.chordType.value = 'diatonic3';
    });

    testWidgets('8. the arpeggio window says "음 길이 90%" on the phone and the desktop: no "Gate"', (tester) async {
      prefs.arpGate.value = 90;
      var context = await host(tester);
      showPhoneArpWindow(context, canApply: true, selected: 2);
      await tester.pumpAndSettle();
      expect(find.text('음 길이 90%'), findsOneWidget);
      expect(find.textContaining('Gate'), findsNothing);
      // the slider does what it did
      await tester.drag(find.byKey(const ValueKey('arp-gate')), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(prefs.arpGate.value, greaterThan(90));
      expect(find.text('음 길이 ${prefs.arpGate.value}%'), findsOneWidget);
      expect(overflows, isEmpty);
      prefs.arpGate.value = 90;

      context = await host(tester, size: const Size(1280, 720));
      showArpSheet(context, canApply: true);
      await tester.pumpAndSettle();
      expect(find.text('음 길이 90%'), findsOneWidget);
      expect(find.textContaining('Gate'), findsNothing);

      context = await host(tester, size: kPhoneSmall, locale: 'en');
      showPhoneArpWindow(context, canApply: true, selected: 2);
      await tester.pumpAndSettle();
      expect(find.text('Note length 90%'), findsOneWidget);
      expect(overflows, isEmpty);
    });

    for (final (name, locale, long) in const [('en', 'en', false), ('long', 'ko', true)]) {
      testWidgets('13. 667 x 375, the chord window: nothing overflows ($name)', (tester) async {
        final context = await host(tester, size: kPhoneSmall, locale: locale, long: long);
        showPhoneChordTypeWindow(context, chromatic: false);
        await tester.pumpAndSettle();
        expect(overflows, isEmpty);
      });
    }
  });
}
