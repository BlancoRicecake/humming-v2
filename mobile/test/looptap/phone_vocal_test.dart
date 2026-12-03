// ui-023 (docs/specs/ui/ui-023-phone-vocal.md, PWO-04): the phone's vocal
// track. It records in place (the desktop's take, a phone's layout): the
// record button and the waveform box, a row under them for what is
// recorded, "record again" replaces.
//
// The real editor on a landscape phone screen and the real take, with a
// recorder that writes a WAV made in code. The numbers in the test names
// are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/vocal_fx.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/beat_flash.dart';
import 'package:humming/looptap/widgets/sheets/sample_workbench.dart';
import 'package:humming/looptap/widgets/sheets/vocal_editor.dart';
import 'package:humming/looptap/widgets/surfaces/phone_vocal_sound_surface.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_record_surface.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_sound_surface.dart';
import 'package:humming/looptap/widgets/surfaces/vocal_surface.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';
import '../support/vocal_take.dart';

void main() {
  final h = PhoneEditorHarness();
  final rig = VocalTakeRig();

  setUp(() async {
    await h.setUp();
    await rig.setUp(h.root);
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    LoopPrefs.instance.vocalReplaceTold.value = false;
  });
  tearDown(() async {
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    LoopPrefs.instance.vocalReplaceTold.value = false;
    await rig.tearDown();
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A song at 120 BPM with a melody and a vocal track; section A is one
  /// bar (a take is two seconds), [two]: a section B of two bars as well.
  Song vocalSong({String id = 'vocal', bool two = false, TrackData? vocal, List<TrackRef> extras = const []}) {
    Section section(String name, int bars) => Section(
      id: 'sec-$name',
      name: name,
      bars: bars,
      extras: extras,
      removedBaseTracks: {
        for (final t in Section(id: 'x', name: 'x').trackMetas)
          if (t.id != 'melody' && t.id != 'vocal') t.id,
      },
    );
    final a = section('A', 1);
    if (vocal != null) a.tracks['vocal'] = vocal;
    return Song(
      id: id,
      title: 'Song',
      bpm: 120,
      bars: 1,
      key: 'C',
      scale: 'major',
      sections: [a, if (two) section('B', 2)],
    );
  }

  Future<void> disposeUi(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await rig.settleIo(tester);
  }

  Future<void> openVocal(
    WidgetTester tester,
    Song s, {
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
    String track = 'vocal',
  }) async {
    addTearDown(() => disposeUi(tester));
    await h.open(tester, s, size: size, locale: locale, long: long, insets: insets);
    await phoneEditTrack(tester, track);
    await rig.settleIo(tester); // the headset route
  }

  List<VocalClip> clips(WidgetTester tester, [int section = 0]) =>
      h.editor(tester).debugSections[section].tracks['vocal']!.effectiveClips;
  String label(WidgetTester tester) => tester.widget<Text>(k('vocal-rec-label')).data!;
  bool on(WidgetTester tester, String key) => tester.widget<GestureDetector>(k(key)).onTap != null;

  Future<void> waitFor(WidgetTester tester, String key) async {
    for (var i = 0; i < 150 && k(key).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(k(key), findsOneWidget);
  }

  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(k(key));
    await tester.pump();
    await rig.settleIo(tester);
  }

  /// Press record, sit through the four count-in beats (120 BPM).
  Future<void> startTake(WidgetTester tester, {String button = 'vocal-rec'}) async {
    await press(tester, button);
    expect(k('vocal-countin'), findsOneWidget);
    for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      await rig.settleIo(tester);
    }
    expect(k('vocal-live'), findsOneWidget);
  }

  /// A whole take: record, stop, wait until it is drawn.
  Future<void> record(WidgetTester tester) async {
    await startTake(tester);
    await tester.tap(k('vocal-rec'));
    await tester.pump();
    await waitFor(tester, 'vocal-take');
  }

  group('A. the record screen', () {
    testWidgets('1, 2. the row and the button: this section | whole song, a round button of 84 with one line under it', (tester) async {
      await openVocal(tester, vocalSong());
      expect(find.byType(VocalRecordSurface), findsOneWidget);
      expect(find.byType(VocalSurface), findsNothing, reason: 'the old screen is gone from a vocal track');
      expect(find.descendant(of: k('phone-tool-row'), matching: find.text('보컬')), findsOneWidget);
      expect(k('phone-vocal-range-section'), findsOneWidget);
      expect(find.text('이 섹션'), findsOneWidget);
      expect(find.text('곡 전체'), findsOneWidget);
      expect(on(tester, 'phone-vocal-range-song'), isFalse, reason: '6. one section: no whole-song take');
      expect(find.textContaining('Audio'), findsNothing);
      expect(find.textContaining('Vocal'), findsNothing);
      expect(k('phone-hum'), findsNothing);
      // the button and its one line
      expect(tester.getSize(k('vocal-rec')), const Size(84, 84));
      expect(label(tester), '녹음');
      expect(k('vocal-rec-time'), findsNothing);
      // nothing recorded: an empty box with no sentence in it, no row under it
      expect(k('vocal-empty'), findsOneWidget);
      expect(find.text('녹음 버튼을 누르면 준비 박자 뒤에 시작해요'), findsNothing);
      expect(find.text('반주와 박자 소리 없이 녹음돼요'), findsNothing);
      expect(k('phone-vocal-actions'), findsNothing);
      // the box has what the button leaves
      final box = tester.getRect(k('vocal-wave'));
      expect(box.right, 844 - 16);
      expect(box.width, greaterThan(600));
      expect(box.height, greaterThan(200));
      expect(h.overflows, isEmpty);
    });

    testWidgets('3. record: no window; the count-in in the box; a press during it gives the take up', (tester) async {
      await openVocal(tester, vocalSong());
      await press(tester, 'vocal-rec');
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(VocalRecordSurface), findsOneWidget);
      expect(k('vocal-countin'), findsOneWidget);
      expect(tester.widget<Text>(k('vocal-countin-number')).data, isIn(['4', '3']));
      expect(label(tester), '취소');
      // the row is off while the take runs
      expect(on(tester, 'phone-vocal-range-section'), isFalse);
      await press(tester, 'vocal-rec');
      expect(k('vocal-countin'), findsNothing);
      expect(k('vocal-empty'), findsOneWidget);
      expect(rig.recorder.starts, 0);
      expect(clips(tester), isEmpty);
      expect(label(tester), '녹음');
      expect(h.overflows, isEmpty);
    });

    testWidgets('4, 15. a take: drawn in the box, the row under it; delete and undo', (tester) async {
      await openVocal(tester, vocalSong());
      await startTake(tester);
      expect(label(tester), '그만');
      expect(k('vocal-rec-time'), findsOneWidget);
      expect(rig.recorder.starts, 1);
      await tester.tap(k('vocal-rec'));
      await tester.pump();
      await waitFor(tester, 'vocal-take');
      expect(label(tester), '다시 녹음');
      expect(clips(tester), hasLength(1));
      expect(clips(tester).single.durSteps, 16, reason: 'one bar, aligned');
      // the row: record again, trim, to MIDI, delete
      expect(k('phone-vocal-actions'), findsOneWidget);
      expect(tester.getSize(k('phone-vocal-actions')).height, 44);
      for (final (key, text) in [('phone-vocal-again', '다시 녹음'), ('phone-vocal-cut', '자르기'), ('phone-vocal-convert', 'MIDI로 변환')]) {
        expect(find.descendant(of: k(key), matching: find.text(text)), findsOneWidget);
        expect(on(tester, key), isTrue, reason: key);
        expect(tester.getSize(k(key)).height, 44, reason: 'a 44 px press');
      }
      expect(find.byTooltip('지우기'), findsOneWidget);
      expect(tester.getRect(k('phone-vocal-delete')).right, 844 - 16);
      expect(tester.getRect(k('vocal-wave')).bottom, lessThan(tester.getRect(k('phone-vocal-actions')).top));
      expect(h.overflows, isEmpty);

      await tester.tap(k('phone-vocal-delete'));
      await tester.pumpAndSettle();
      expect(clips(tester), isEmpty);
      expect(k('vocal-empty'), findsOneWidget);
      expect(k('phone-vocal-actions'), findsNothing);
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(clips(tester), hasLength(1));
      expect(k('phone-vocal-actions'), findsOneWidget);
    });

    testWidgets('5. the top bar: record starts the same take, stop ends it', (tester) async {
      await openVocal(tester, vocalSong());
      await startTake(tester, button: 'phone-record');
      expect(find.byType(Dialog), findsNothing);
      // play does nothing during a take
      await tester.tap(k('phone-play'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(k('vocal-live'), findsOneWidget);
      await tester.tap(k('phone-stop'));
      await tester.pump();
      await waitFor(tester, 'vocal-take');
      expect(clips(tester), hasLength(1));
      // the button again during a count-in gives it up
      await press(tester, 'phone-record');
      expect(k('vocal-countin'), findsOneWidget);
      await press(tester, 'phone-record');
      expect(k('vocal-countin'), findsNothing);
      expect(clips(tester), hasLength(1));
    });

    testWidgets('5. from the arrange view the button only shows the vocal screen; the next press records', (tester) async {
      await openVocal(tester, vocalSong());
      await showPhoneArrange(tester);
      await press(tester, 'phone-record');
      expect(find.byType(VocalRecordSurface), findsOneWidget);
      expect(k('vocal-countin'), findsNothing);
      await press(tester, 'phone-record');
      expect(k('vocal-countin'), findsOneWidget);
      await press(tester, 'phone-record');
      expect(k('vocal-countin'), findsNothing);
    });

    testWidgets('6. the whole song: its own take, the sections on the ruler; only "again" and delete in the row', (tester) async {
      await openVocal(tester, vocalSong(two: true));
      expect(on(tester, 'phone-vocal-range-song'), isTrue);
      await tester.tap(k('phone-vocal-range-song'));
      await tester.pumpAndSettle();
      expect(k('vocal-empty'), findsOneWidget);
      await record(tester);
      expect(clips(tester, 0), isEmpty, reason: 'the section has no take of its own');
      expect(on(tester, 'phone-vocal-again'), isTrue);
      expect(on(tester, 'phone-vocal-delete'), isTrue);
      expect(on(tester, 'phone-vocal-cut'), isFalse);
      expect(on(tester, 'phone-vocal-convert'), isFalse);
      // the section's side has nothing
      await tester.tap(k('phone-vocal-range-section'));
      await tester.pumpAndSettle();
      expect(k('vocal-empty'), findsOneWidget);
      expect(k('phone-vocal-actions'), findsNothing);
      await tester.tap(k('phone-vocal-range-song'));
      await tester.pumpAndSettle();
      expect(k('vocal-take'), findsOneWidget);
      await tester.tap(k('phone-vocal-delete'));
      await tester.pumpAndSettle();
      expect(k('vocal-empty'), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    testWidgets('16. "trim" opens the take\'s editor; "to MIDI" opens it converting', (tester) async {
      await openVocal(tester, vocalSong());
      await record(tester);
      for (final (key, convert) in [('phone-vocal-cut', false), ('phone-vocal-convert', true)]) {
        await tester.tap(k(key));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final editor = find.byType(VocalEditorScreen);
        expect(editor, findsOneWidget, reason: key);
        expect(tester.widget<VocalEditorScreen>(editor).convertImmediately, convert, reason: key);
        await rig.settleIo(tester);
        // (converting puts its own window over the editor: both are closed)
        for (var n = 0; n < 3 && editor.evaluate().isNotEmpty; n++) {
          Navigator.of(tester.element(editor)).pop();
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          await rig.settleIo(tester);
        }
        expect(find.byType(VocalEditorScreen), findsNothing);
      }
      expect(clips(tester), hasLength(1));
    });

    testWidgets('no microphone permission: said in the box; close goes back', (tester) async {
      rig.recorder.permission = false;
      await openVocal(tester, vocalSong());
      await press(tester, 'vocal-rec');
      expect(k('vocal-error'), findsOneWidget);
      expect(tester.widget<Text>(k('vocal-error-text')).data, '마이크 권한이 필요해요');
      expect(k('vocal-error-settings'), findsOneWidget);
      expect(h.overflows, isEmpty);
      await press(tester, 'vocal-error-close');
      expect(k('vocal-error'), findsNothing);
      expect(label(tester), '녹음');
    });

    testWidgets('ui-024 H: "more" on the record side has "my sound sample" (the old guide was the only way to it)', (tester) async {
      await openVocal(tester, vocalSong());
      expect(k('phone-tool-more'), findsOneWidget);
      // the chip is left of "more" now
      expect(tester.getRect(k('phone-listen')).right, lessThanOrEqualTo(tester.getRect(k('phone-tool-more')).left));
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      expect(find.text('내 소리 샘플'), findsOneWidget);
      expect(h.overflows, isEmpty);
      await tester.tap(k('phone-more-sample'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final bench = find.byType(SampleWorkbench);
      expect(bench, findsOneWidget);
      Navigator.of(tester.element(bench)).pop();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await rig.settleIo(tester);
      expect(find.byType(SampleWorkbench), findsNothing);
      // none on the sound side
      await tester.tap(k('phone-vocal-view-sound'));
      await tester.pumpAndSettle();
      expect(k('phone-tool-more'), findsNothing);
    });

    testWidgets('25. the instrument recording track keeps its old screen on a phone', (tester) async {
      final id = '${kGuitarInputTrack.id}_x1';
      await openVocal(tester, vocalSong(extras: [TrackRef(id, 'audio')]), track: id);
      // (on Windows, where the tests run, that track shows its board; on a
      // phone the old vocal surface. Neither is the new vocal screen.)
      expect(find.byType(VocalRecordSurface), findsNothing);
      expect(k('phone-vocal-range-section'), findsNothing);
      expect(k('phone-vocal-actions'), findsNothing);
    });
  });

  group('C. record again', () {
    testWidgets('12, 13. a new take replaces the old one once it is in; a take given up keeps it; one undo', (tester) async {
      await openVocal(tester, vocalSong());
      await record(tester);
      final first = clips(tester).single.path;
      // again from the row, given up during the count-in
      await press(tester, 'phone-vocal-again');
      expect(k('vocal-countin'), findsOneWidget);
      expect(on(tester, 'phone-vocal-again'), isFalse, reason: 'the row is off during a take');
      await press(tester, 'vocal-rec');
      expect(k('vocal-take'), findsOneWidget);
      expect(clips(tester).single.path, first);
      // again, to the end of the section: it stops by itself
      await startTake(tester, button: 'phone-vocal-again');
      await tester.pump(const Duration(milliseconds: 2600));
      await waitFor(tester, 'vocal-take');
      expect(clips(tester), hasLength(1), reason: 'replaced, not stacked');
      expect(clips(tester).single.path, isNot(first));
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(clips(tester).single.path, first);
      expect(h.overflows, isEmpty);
    });

    testWidgets('12. an old song with three takes side by side: one take after recording again', (tester) async {
      final lane = [
        for (var i = 0; i < 3; i++)
          VocalClip(path: 'old_$i.wav', startStep: i * 4, durSteps: 4, peaks: List.filled(64, .4)),
      ];
      await openVocal(
        tester,
        vocalSong(vocal: TrackData(clips: lane, clip: lane.first.peaks, vocalPath: lane.first.path)),
      );
      expect(clips(tester), hasLength(3));
      expect(label(tester), '다시 녹음');
      await record(tester);
      expect(clips(tester), hasLength(1));
      expect(clips(tester).single.path, isNot(startsWith('old_')));
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect([for (final c in clips(tester)) c.path], ['old_0.wav', 'old_1.wav', 'old_2.wav']);
    });

    testWidgets('14. the first replaced take says how to layer voices; the second says nothing', (tester) async {
      await openVocal(tester, vocalSong());
      await record(tester);
      expect(k('vocal-replace-notice'), findsNothing, reason: 'nothing was replaced');
      await record(tester);
      expect(k('vocal-replace-notice'), findsOneWidget);
      expect(find.text('겹쳐 부르려면 보컬 트랙을 하나 더 만들어요'), findsOneWidget);
      expect(LoopPrefs.instance.vocalReplaceTold.value, isTrue);
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(k('vocal-replace-notice'), findsNothing);
      await record(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('vocal-replace-notice'), findsNothing);
    });
  });

  group('26. nothing overflows', () {
    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('the record screen: nothing recorded, the count-in, the take, recorded: $name', (tester) async {
        await openVocal(tester, vocalSong(id: 'fit-$name', two: true), size: size, locale: locale, long: long, insets: insets);
        expect(tester.getSize(k('vocal-rec')), const Size(84, 84), reason: 'never squeezed');
        expect(h.overflows, isEmpty, reason: 'nothing recorded');
        await press(tester, 'vocal-rec');
        expect(k('vocal-countin'), findsOneWidget);
        expect(h.overflows, isEmpty, reason: 'the count-in');
        for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          await rig.settleIo(tester);
        }
        expect(k('vocal-live'), findsOneWidget);
        expect(h.overflows, isEmpty, reason: 'the take');
        await tester.tap(k('vocal-rec'));
        await tester.pump();
        await waitFor(tester, 'vocal-take');
        expect(tester.getSize(k('vocal-rec')), const Size(84, 84));
        expect(tester.getRect(k('phone-vocal-actions')).bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(tester.getRect(k('phone-vocal-delete')).right, lessThanOrEqualTo(size.width - insets.right));
        expect(h.overflows, isEmpty, reason: 'recorded');
      });
    }
  });

  group('B. how the singer listens', () {
    String? chipText(WidgetTester tester) {
      final text = find.descendant(of: k('phone-listen'), matching: find.byType(Text));
      return text.evaluate().isEmpty ? null : tester.widget<Text>(text).data;
    }

    for (final route in const ['wired', 'bluetooth']) {
      testWidgets('7. $route earphones: the chip says so and takes no press; a take has the click and the backing; no question', (tester) async {
        rig.headset = route;
        await openVocal(tester, vocalSong());
        expect(k('phone-listen-earphones'), findsOneWidget);
        expect(chipText(tester), '이어폰으로 듣는 중');
        expect(on(tester, 'phone-listen'), isFalse);
        // at the right end of the row, before "more"
        expect(tester.getRect(k('phone-listen-earphones')).right, lessThan(844 - 12));
        expect(tester.getRect(k('phone-listen-earphones')).right, greaterThan(844 - 80));
        rig.midi.clicks = 0;
        await startTake(tester);
        expect(k('vocal-ask'), findsNothing);
        expect(rig.midi.clicks, greaterThanOrEqualTo(3), reason: 'the count-in is heard');
        expect(k('vocal-beat-flash'), findsNothing, reason: 'heard: nothing flashes');
        expect(k('beat-count'), findsNothing);
        await tester.tap(k('vocal-rec'));
        await tester.pump();
        await waitFor(tester, 'vocal-take');
        expect(h.overflows, isEmpty);
      });
    }

    testWidgets('8. the speaker: the chip says so and takes no press; a take is silent; no question, whatever a desktop saved', (tester) async {
      // (what the desktop's question saved does not count where the phone knows)
      LoopPrefs.instance.vocalBackingOn.value = true;
      await openVocal(tester, vocalSong());
      expect(k('phone-listen-speaker'), findsOneWidget);
      expect(chipText(tester), '스피커 · 소리 없이 녹음');
      expect(on(tester, 'phone-listen'), isFalse);
      rig.midi.clicks = 0;
      rig.midi.notes.clear();
      await startTake(tester);
      expect(k('vocal-ask'), findsNothing);
      expect(rig.midi.clicks, 0, reason: 'no click');
      expect(rig.midi.notes, isEmpty, reason: 'no backing');
      expect(LoopPrefs.instance.vocalBackingAsked.value, isFalse);
      await tester.tap(k('vocal-rec'));
      await tester.pump();
      await waitFor(tester, 'vocal-take');
    });

    testWidgets('9. a silent take shows the beat: the box flashes and the number goes 1, 2, 3', (tester) async {
      await openVocal(tester, vocalSong());
      await press(tester, 'vocal-rec');
      // the count-in: the big number, and the border lit on the beat
      expect(k('vocal-countin'), findsOneWidget);
      expect(k('vocal-beat-flash'), findsOneWidget);
      expect(k('beat-count'), findsNothing, reason: 'the count-in has its own number');
      for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        await rig.settleIo(tester);
      }
      expect(k('vocal-live'), findsOneWidget);
      // the take: the beat's number in the corner of the box
      String number() => tester.widget<Text>(k('beat-count-number')).data!;
      expect(k('beat-count'), findsOneWidget);
      final box = tester.getRect(k('vocal-wave'));
      expect(box.contains(tester.getRect(k('beat-count')).center), isTrue);
      final seen = <String>{number()};
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        seen.add(number());
      }
      expect(seen.length, greaterThanOrEqualTo(2), reason: 'the number moves with the beat');
      expect(seen.difference({'1', '2', '3', '4'}), isEmpty);
      // lit right on a beat
      final flash = tester.state<BeatFlashState>(k('vocal-beat-flash'));
      var lit = false;
      for (var i = 0; i < 12 && !lit; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        lit = flash.level > 0;
      }
      expect(lit, isTrue);
      expect(rig.midi.clicks, 0);
      expect(h.overflows, isEmpty);
      await tester.tap(k('vocal-rec'));
      await tester.pump();
      await waitFor(tester, 'vocal-take');
      expect(k('vocal-beat-flash'), findsNothing, reason: 'over with the take');
    });

    testWidgets('10. a headset put on while the screen is up: the chip follows within two seconds', (tester) async {
      await openVocal(tester, vocalSong());
      expect(k('phone-listen-speaker'), findsOneWidget);
      rig.headset = 'bluetooth';
      await tester.pump(const Duration(milliseconds: 2100));
      await rig.settleIo(tester);
      expect(k('phone-listen-earphones'), findsOneWidget);
      rig.headset = null;
      await tester.pump(const Duration(milliseconds: 2100));
      await rig.settleIo(tester);
      expect(k('phone-listen-speaker'), findsOneWidget);
      // not asked while another view is up
      await showPhoneArrange(tester);
      await tester.pump(const Duration(milliseconds: 2100));
      final asked = rig.headsetAsked;
      await tester.pump(const Duration(milliseconds: 4100));
      expect(rig.headsetAsked, asked);
    });

    testWidgets('11. the device cannot say: the first take asks; "earphones" records with the click and is remembered', (tester) async {
      rig.headsetFails = true;
      await openVocal(tester, vocalSong());
      expect(k('phone-listen-speaker'), findsOneWidget);
      expect(on(tester, 'phone-listen'), isTrue, reason: 'a press asks');
      await press(tester, 'vocal-rec');
      expect(tester.widget<Text>(k('vocal-ask-title')).data, '어떻게 듣고 있나요?');
      expect(k('vocal-countin'), findsNothing);
      expect(h.overflows, isEmpty);
      // closed without an answer: nothing is recorded, and it asks again
      await press(tester, 'vocal-ask-close');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsNothing);
      expect(rig.recorder.starts, 0);
      await press(tester, 'vocal-rec');
      expect(k('vocal-ask'), findsOneWidget);
      rig.midi.clicks = 0;
      await press(tester, 'vocal-ask-earphones');
      expect(k('vocal-countin'), findsOneWidget, reason: 'the take goes on by itself');
      expect(LoopPrefs.instance.vocalBackingAsked.value, isTrue);
      expect(LoopPrefs.instance.vocalBackingOn.value, isTrue);
      expect(rig.midi.clicks, greaterThanOrEqualTo(1));
      await press(tester, 'vocal-rec'); // (give the take up)
      expect(k('phone-listen-earphones'), findsOneWidget);
      // not asked again
      await press(tester, 'vocal-rec');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsOneWidget);
      await press(tester, 'vocal-rec');
    });

    testWidgets('11. the device cannot say: a press on the chip asks; "speaker" is remembered too', (tester) async {
      rig.headsetFails = true;
      LoopPrefs.instance.vocalBackingAsked.value = true;
      LoopPrefs.instance.vocalBackingOn.value = true;
      await openVocal(tester, vocalSong());
      expect(k('phone-listen-earphones'), findsOneWidget, reason: 'the saved answer');
      await press(tester, 'phone-listen');
      expect(k('vocal-ask'), findsOneWidget);
      await press(tester, 'vocal-ask-speakers');
      expect(k('vocal-ask'), findsNothing);
      expect(k('vocal-countin'), findsNothing, reason: 'the chip only asks');
      expect(k('phone-listen-speaker'), findsOneWidget);
      expect(LoopPrefs.instance.vocalBackingOn.value, isFalse);
      rig.midi.clicks = 0;
      await startTake(tester);
      expect(rig.midi.clicks, 0);
      expect(k('vocal-beat-flash'), findsOneWidget);
      await tester.tap(k('vocal-rec'));
      await tester.pump();
      await waitFor(tester, 'vocal-take');
    });

    for (final (name, size, locale, long, insets) in const [
      ('844', kPhone, 'ko', false, EdgeInsets.zero),
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('en 844', kPhone, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('26. the chip, the question and the beat fit: $name', (tester) async {
        rig.headsetFails = true;
        await openVocal(tester, vocalSong(id: 'listen-$name', two: true), size: size, locale: locale, long: long, insets: insets);
        final chip = tester.getRect(k('phone-listen'));
        expect(chip.right, lessThanOrEqualTo(size.width - insets.right));
        expect(chip.height, greaterThanOrEqualTo(40), reason: 'a finger\'s press');
        if (size.width - insets.horizontal < 700) {
          // a narrow phone: the icon, its words as the tooltip
          expect(find.descendant(of: k('phone-listen'), matching: find.byType(Text)), findsNothing);
          expect(find.byType(Tooltip), findsWidgets);
        }
        expect(h.overflows, isEmpty, reason: 'the row');
        await press(tester, 'vocal-rec');
        final ask = tester.getRect(k('vocal-ask'));
        expect(ask.top, greaterThanOrEqualTo(0));
        expect(ask.bottom, lessThanOrEqualTo(size.height));
        expect(h.overflows, isEmpty, reason: 'the question');
        await press(tester, 'vocal-ask-speakers');
        for (var i = 0; i < 4 && k('vocal-live').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          await rig.settleIo(tester);
        }
        expect(k('beat-count'), findsOneWidget);
        expect(h.overflows, isEmpty, reason: 'the beat');
        await tester.tap(k('vocal-rec'));
        await tester.pump();
        await waitFor(tester, 'vocal-take');
      });
    }
  });

  group('D. the sound side', () {
    // what the renderer was asked to put on, one list a render
    final rendered = <List<String>>[];
    var failRender = false;

    setUp(() {
      rendered.clear();
      failRender = false;
      EditScreen.debugVocalFxRenderer =
          (songId, sectionId) => VocalFxRenderer(
            read: (path) => File(LoopStorage.resolveVocal(path)).readAsBytes(),
            process: (audio, fx) async {
              if (failRender) throw const FormatException('offline');
              rendered.last.add(fx.type);
              return audio;
            },
            persist: (bytes) async => (await LoopStorage.saveVocalBytes(bytes, songId, sectionId, suffix: '_fx'))!,
          );
    });
    tearDown(() => EditScreen.debugVocalFxRenderer = null);

    VocalSoundSurface sound(WidgetTester tester) =>
        tester.widget<PhoneVocalSoundSurface>(find.byType(PhoneVocalSoundSurface)).data;
    List<String> fx(WidgetTester tester) => [for (final f in clips(tester).single.fx) f.type];

    Future<void> toSound(WidgetTester tester) async {
      await tester.tap(k('phone-vocal-view-sound'));
      await tester.pumpAndSettle();
      expect(find.byType(PhoneVocalSoundSurface), findsOneWidget);
    }

    Future<void> wait(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 150 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(done(), isTrue);
    }

    /// A change on the sound side, and the render it starts.
    Future<void> change(WidgetTester tester, Future<void> Function() act) async {
      rendered.add([]);
      await act();
      await tester.pump();
      await wait(tester, () => !sound(tester).busy);
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> take(WidgetTester tester) async {
      rendered.add([]);
      await record(tester);
    }

    String chipLabel(WidgetTester tester) =>
        tester.widget<Text>(find.descendant(of: k('phone-vocal-sound'), matching: find.byType(Text))).data!;

    testWidgets('17. sound | record; eight presets four to a row (52 high), autotune, the effects, the bottom row', (tester) async {
      await openVocal(tester, vocalSong());
      expect(find.text('소리'), findsOneWidget);
      expect(tester.getRect(k('phone-vocal-view-sound')).left, lessThan(tester.getRect(k('phone-vocal-range-section')).left));
      await toSound(tester);
      expect(find.byType(VocalSoundSurface), findsNothing, reason: 'the phone\'s own layout');
      // the row: no range, no listening chip on this side
      expect(k('phone-vocal-range-section'), findsNothing);
      expect(k('phone-listen'), findsNothing);
      const ids = ['clean', 'warm', 'double', 'choral', 'phone', 'cassette', 'robot', 'underwater'];
      final cards = [for (final id in ids) tester.getRect(k('vocal-preset-$id'))];
      expect({for (final r in cards) r.left.round()}.length, 4, reason: 'four columns');
      expect({for (final r in cards) r.top.round()}.length, 2, reason: 'two rows');
      for (final r in cards) {
        expect(r.height, 52);
      }
      expect(cards.first.left, 16);
      expect(cards[3].right, 844 - 16);
      for (final name in ['깔끔한 보컬', '따뜻한 보컬', '두꺼운 더블링', '풍성한 코러스', '전화 속 목소리', '낡은 테이프', '로봇 보컬', '물속 목소리']) {
        expect(find.text(name), findsOneWidget);
      }
      for (final (key, text) in [('vocal-autotune-off', '끔'), ('vocal-autotune-natural', '자연스럽게'), ('vocal-autotune-strong', '강하게')]) {
        expect(find.descendant(of: k(key), matching: find.text(text)), findsOneWidget);
      }
      expect(find.textContaining('인터넷'), findsNothing, reason: 'no sentence beside autotune');
      expect(k('vocal-fx-add'), findsOneWidget);
      expect(k('vocal-fx-amount'), findsOneWidget);
      expect(tester.widget<Text>(k('vocal-fx-amount-value')).data, '70%');
      // the bottom row is at the bottom, whole
      final bottom = tester.getRect(k('vocal-sound-bottom'));
      expect(bottom.height, 44);
      expect(bottom.bottom, lessThanOrEqualTo(390));
      expect(tester.getRect(k('vocal-go-record')).right, 844 - 16);
      for (final key in ['vocal-preview', 'vocal-preview-fx', 'vocal-preview-dry', 'vocal-go-record']) {
        expect(k(key), findsOneWidget, reason: key);
      }
      // nothing scrolls on 844 x 390
      expect(tester.state<ScrollableState>(find.descendant(of: k('vocal-sound'), matching: find.byType(Scrollable)).first).position.maxScrollExtent, 0);
      expect(h.overflows, isEmpty);
      // back
      await tester.tap(k('vocal-go-record'));
      await tester.pumpAndSettle();
      expect(find.byType(VocalRecordSurface), findsOneWidget);
    });

    testWidgets('18. nothing recorded: no listening, "the next take gets this sound"; the preset picked goes on the take', (tester) async {
      await openVocal(tester, vocalSong());
      await toSound(tester);
      expect(tester.widget<GestureDetector>(k('vocal-preview')).onTap, isNull);
      expect(tester.widget<Text>(k('vocal-presets-hint')).data, '녹음하면 이 소리가 걸려요');
      await tester.tap(k('vocal-preset-warm'));
      await tester.pump();
      expect(sound(tester).presetId, 'warm');
      expect(rendered, isEmpty, reason: 'nothing to render yet');
      expect(clips(tester), isEmpty);
      await tester.tap(k('vocal-go-record'));
      await tester.pumpAndSettle();
      await take(tester);
      expect(fx(tester), ['tone', 'saturation', 'deess', 'compressor']);
      expect(rendered.last, ['tone', 'saturation', 'deess', 'compressor']);
      expect(clips(tester).single.origPath, isNotNull, reason: 'the take as it was recorded is kept');
      // 19. the record side's row names the sound
      expect(chipLabel(tester), '따뜻한 보컬');
      // recorded again: the sound stays
      await take(tester);
      expect(fx(tester), ['tone', 'saturation', 'deess', 'compressor']);
      expect(h.overflows, isEmpty);
    });

    testWidgets('19, 21, 22. with a take: a preset, autotune, an effect in and out, back to the original; one undo each', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      expect(fx(tester), isEmpty);
      expect(chipLabel(tester), '효과 없음');
      // the row's chip goes to the sound side
      await tester.tap(k('phone-vocal-sound'));
      await tester.pumpAndSettle();
      expect(find.byType(PhoneVocalSoundSurface), findsOneWidget);
      expect(k('vocal-presets-hint'), findsNothing);
      expect(tester.widget<GestureDetector>(k('vocal-preview')).onTap, isNotNull);
      expect(k('vocal-original'), findsNothing);
      final dry = clips(tester).single.path;
      await change(tester, () => tester.tap(k('vocal-preset-clean')));
      expect(fx(tester), ['gate', 'tone', 'deess', 'compressor']);
      expect(sound(tester).presetId, 'clean');
      expect(clips(tester).single.origPath, dry);
      expect(clips(tester).single.path, isNot(dry));
      for (final name in ['노이즈 게이트', '톤 보정', '치찰음 완화', '컴프레서']) {
        expect(find.descendant(of: k('vocal-fx-row'), matching: find.text(name)), findsOneWidget);
      }
      // "add" is right after the chips (they scroll when they need more
      // than there is: the test font is wide), the amount at the end
      expect(tester.getRect(k('vocal-fx-add')).left, closeTo(tester.getRect(k('vocal-fx-row')).right, 1));
      expect(tester.getRect(k('vocal-fx-add')).right, lessThan(tester.getRect(k('vocal-fx-amount')).left));
      expect(tester.getRect(k('vocal-fx-amount-value')).right, 844 - 16);
      // autotune goes in front; a preset change keeps it
      await change(tester, () => tester.tap(k('vocal-autotune-strong')));
      expect(fx(tester), ['autotune', 'gate', 'tone', 'deess', 'compressor']);
      expect(sound(tester).autotune, 'strong');
      await change(tester, () => tester.tap(k('vocal-preset-phone')));
      expect(fx(tester), ['autotune', 'telephone', 'saturation', 'compressor']);
      await change(tester, () => tester.tap(k('vocal-autotune-off')));
      expect(fx(tester), ['telephone', 'saturation', 'compressor']);
      // 21. add an effect: a window with the twelve, four to a row
      await tester.tap(k('vocal-fx-add'));
      await tester.pumpAndSettle();
      expect(k('vocal-fx-add-list'), findsOneWidget);
      const twelve = ['gate', 'deess', 'tone', 'compressor', 'saturation', 'chorus', 'doubler', 'flanger', 'telephone', 'lofi', 'tremolo', 'robot'];
      final tiles = [for (final t in twelve) tester.getRect(k('vocal-fx-add-$t'))];
      expect({for (final r in tiles) r.left.round()}.length, 4);
      expect({for (final r in tiles) r.top.round()}.length, 3);
      expect(tiles.first.height, 44);
      expect(tester.widget<GestureDetector>(k('vocal-fx-add-telephone')).onTap, isNull, reason: 'already on');
      final list = tester.getRect(k('vocal-fx-add-list'));
      expect(list.top, greaterThanOrEqualTo(0));
      expect(list.bottom, lessThanOrEqualTo(390));
      expect(h.overflows, isEmpty);
      await change(tester, () => tester.tap(k('vocal-fx-add-chorus')));
      expect(k('vocal-fx-add-list'), findsNothing, reason: 'the window closes');
      expect(fx(tester), ['telephone', 'saturation', 'compressor', 'chorus']);
      expect(clips(tester).single.fx.last.params['mix'], closeTo(.7, .001));
      expect(sound(tester).presetId, isNull, reason: 'not a preset any more');
      await change(tester, () => tester.tap(k('vocal-fx-remove-0')));
      expect(fx(tester), ['saturation', 'compressor', 'chorus']);
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(fx(tester), ['telephone', 'saturation', 'compressor', 'chorus'], reason: 'one step a change');
      // 22. back to the original take
      await tester.tap(k('vocal-original'));
      await tester.pump();
      await wait(tester, () => clips(tester).single.fx.isEmpty);
      expect(clips(tester).single.path, dry);
      expect(clips(tester).single.origPath, isNull);
      await tester.pumpAndSettle();
      expect(h.overflows, isEmpty);
    });

    testWidgets('20. listen plays the processed take; "original" plays the take as it was recorded', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      await toSound(tester);
      await change(tester, () => tester.tap(k('vocal-preset-warm')));
      final clip = clips(tester).single;
      expect(clip.origPath, isNotNull);
      final played = <String>[];
      LoopAudio.instance.debugOnPlayVocal = played.add;
      addTearDown(() => LoopAudio.instance.debugOnPlayVocal = null);
      await tester.tap(k('vocal-preview'));
      await tester.pump();
      expect(played.single, endsWith(clip.path));
      expect(sound(tester).previewing, isTrue);
      // the original (the preview goes on with it)
      await tester.tap(k('vocal-preview-dry'));
      await tester.pump();
      expect(sound(tester).previewDry, isTrue);
      expect(played.last, endsWith(clip.origPath!));
      expect(played.last, isNot(endsWith(clip.path)));
      // listen again stops it
      await tester.tap(k('vocal-preview'));
      await tester.pump();
      expect(sound(tester).previewing, isFalse);
    });

    testWidgets('24. an effect this version does not know: "unknown effect" on its chip; the next change leaves it out', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      await toSound(tester);
      await tester.tap(k('vocal-fx-add'));
      await tester.pumpAndSettle();
      await change(tester, () => tester.tap(k('vocal-fx-add-gate')));
      expect(fx(tester), ['gate']);
      // a later version put "shimmer" on the take (the song as it is opened)
      clips(tester).single.fx.add(FxNode(type: 'shimmer', params: {'size': 2.0}));
      await tester.tap(k('vocal-go-record'));
      await tester.pumpAndSettle();
      expect(chipLabel(tester), '효과 2개');
      await toSound(tester);
      expect(find.descendant(of: k('vocal-fx-1'), matching: find.text('알 수 없는 효과')), findsOneWidget);
      expect(find.text('shimmer'), findsNothing, reason: 'never the code');
      expect(h.overflows, isEmpty);
      // another effect: rendered without it, and it is gone from the take
      await tester.tap(k('vocal-fx-add'));
      await tester.pumpAndSettle();
      await change(tester, () => tester.tap(k('vocal-fx-add-chorus')));
      expect(rendered.last, ['gate', 'chorus'], reason: 'nobody is asked for "shimmer"');
      expect(fx(tester), ['gate', 'chorus']);
      expect(find.text('알 수 없는 효과'), findsNothing);
      expect(find.text('소리를 바꾸지 못했어요'), findsNothing);
    });

    testWidgets('24. the server\'s effects have their names (an old take from the take editor)', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      await toSound(tester);
      await tester.tap(k('vocal-fx-add'));
      await tester.pumpAndSettle();
      await change(tester, () => tester.tap(k('vocal-fx-add-gate')));
      clips(tester).single.fx.add(FxNode(type: 'reverb', params: {'wet': .3, 'decay': 1.4}));
      await tester.tap(k('vocal-go-record'));
      await tester.pumpAndSettle();
      await toSound(tester);
      expect(find.descendant(of: k('vocal-fx-1'), matching: find.text('리버브')), findsOneWidget);
      // it stays through the next change (this version can render it)
      await tester.tap(k('vocal-fx-add'));
      await tester.pumpAndSettle();
      await change(tester, () => tester.tap(k('vocal-fx-add-chorus')));
      expect(rendered.last, ['gate', 'reverb', 'chorus']);
      expect(fx(tester), ['gate', 'reverb', 'chorus']);
    });

    testWidgets('a sound that cannot be made: it says so and nothing changes', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      await toSound(tester);
      failRender = true;
      final before = clips(tester).single.path;
      await change(tester, () => tester.tap(k('vocal-preset-robot')));
      expect(fx(tester), isEmpty);
      expect(clips(tester).single.path, before);
      expect(find.text('소리를 바꾸지 못했어요'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
    });

    testWidgets('23. the preset a phone put on is the preset the desktop shows', (tester) async {
      await openVocal(tester, vocalSong());
      await take(tester);
      await toSound(tester);
      await change(tester, () => tester.tap(k('vocal-preset-cassette')));
      final saved = await h.save(tester);
      // the same song on the desktop's screen
      await disposeUi(tester);
      EditScreen.debugDesktopOverride = true;
      await h.open(tester, saved, size: const Size(1280, 720));
      await editTrack(tester, 'vocal');
      await tester.pumpAndSettle();
      await tester.tap(k('vocal-view-sound'));
      await tester.pumpAndSettle();
      expect(tester.widget<VocalSoundSurface>(find.byType(VocalSoundSurface)).presetId, 'cassette');
      EditScreen.debugDesktopOverride = false;
    });

    testWidgets('the top bar\'s record on the sound side goes over to the record side and records', (tester) async {
      await openVocal(tester, vocalSong());
      await toSound(tester);
      await press(tester, 'phone-record');
      expect(find.byType(VocalRecordSurface), findsOneWidget);
      expect(k('vocal-countin'), findsOneWidget);
      await press(tester, 'phone-record');
      expect(k('vocal-countin'), findsNothing);
    });

    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('26. the sound side fits (nothing recorded, four effects), and the effects window: $name', (tester) async {
        await openVocal(tester, vocalSong(id: 'sound-$name'), size: size, locale: locale, long: long, insets: insets);
        await toSound(tester);
        expect(h.overflows, isEmpty, reason: 'nothing recorded');
        final bottom = tester.getRect(k('vocal-sound-bottom'));
        expect(bottom.bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(tester.getRect(k('vocal-go-record')).right, lessThanOrEqualTo(size.width - insets.right));
        // (the upper part is whole above the bottom row: nothing to scroll)
        if (!long) {
          expect(
            tester.state<ScrollableState>(find.descendant(of: k('vocal-sound'), matching: find.byType(Scrollable)).first).position.maxScrollExtent,
            0,
            reason: 'no scrolling',
          );
        }
        await tester.tap(k('vocal-preset-clean'));
        await tester.pump();
        expect(sound(tester).effects.length, 4);
        expect(h.overflows, isEmpty, reason: 'four effects');
        // "add effect" and the amount stay in view whatever the chips need
        final row = tester.getRect(k('vocal-sound'));
        expect(tester.getRect(k('vocal-fx-add')).right, lessThan(tester.getRect(k('vocal-fx-amount')).left));
        expect(tester.getRect(k('vocal-fx-amount-value')).right, lessThanOrEqualTo(row.right));
        await tester.tap(k('vocal-fx-add'));
        await tester.pumpAndSettle();
        final list = tester.getRect(k('vocal-fx-add-list'));
        expect(list.top, greaterThanOrEqualTo(0));
        expect(list.bottom, lessThanOrEqualTo(size.height));
        expect(h.overflows, isEmpty, reason: 'the effects window');
        await tester.tap(k('vocal-fx-add-close'));
        await tester.pumpAndSettle();
      });
    }
  });
}

