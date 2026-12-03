// ui-020 (docs/specs/ui/ui-020-phone-editor-skeleton.md): the phone editor's
// skeleton. The numbers in the test names are the spec's acceptance tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/groove.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/widgets/guided_hum_panel.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/phone_section_row.dart';
import 'package:humming/looptap/widgets/phone_top_bar.dart';
import 'package:humming/looptap/widgets/sheets/phone_mixer_panel.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/looptap/widgets/surfaces/live_pads.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/looptap/theme/atoms.dart';
import 'package:humming/looptap/widgets/transport_bar.dart';

import '../support/phone_editor.dart';

const _topBarButtons = [
  'phone-back',
  'phone-song-title',
  'phone-save-state',
  'phone-view-arrange',
  'phone-view-edit',
  'phone-stop',
  'phone-play',
  'phone-record',
  'phone-bpm',
  'phone-key',
  'phone-undo',
  'phone-redo',
  'phone-mixer',
  'phone-export',
];

void main() {
  final h = PhoneEditorHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  String saveText(WidgetTester tester) =>
      tester
          .widget<Text>(find.descendant(of: phoneKey('phone-save-state'), matching: find.byType(Text)))
          .data!;
  Color saveDot(WidgetTester tester) =>
      (tester.widget<Container>(phoneKey('phone-save-dot')).decoration! as BoxDecoration).color!;

  /// The press handler of a top bar button (null = it takes no press).
  VoidCallback? onTapOf(WidgetTester tester, String key) {
    final widget = tester.widget(phoneKey(key));
    if (widget is GestureDetector) return widget.onTap;
    return tester
        .widget<GestureDetector>(
          find.descendant(of: phoneKey(key), matching: find.byType(GestureDetector)).first,
        )
        .onTap;
  }

  /// In the open playback settings (ui-025 E): one step up of the tempo.
  Future<void> tempoUp(WidgetTester tester) async {
    await tester.tap(find.byTooltip('템포 높이기'));
    await tester.pumpAndSettle();
  }

  group('A. the top bar', () {
    testWidgets('one 44 px row with the transport; no bottom transport row', (tester) async {
      await h.open(tester, h.song());
      expect(tester.getSize(phoneKey('phone-top-bar')).height, PhoneTopBar.height);
      expect(tester.getTopLeft(phoneKey('phone-top-bar')), Offset.zero);
      for (final key in _topBarButtons) {
        expect(phoneKey(key), findsOneWidget, reason: key);
      }
      expect(find.byType(TransportBar), findsNothing);
      expect(phoneKey('transport-settings'), findsNothing);
      // the save button is gone (the 12 s autosave and the save on leaving stay)
      expect(find.byTooltip('저장'), findsNothing);
      expect(phoneKey('phone-editor-more'), findsNothing);
      // left to right: back, title, transport, BPM, key, then the right end
      double x(String key) => tester.getCenter(phoneKey(key)).dx;
      final order = [
        'phone-back', 'phone-song-title', 'phone-view-arrange', 'phone-view-edit',
        'phone-stop', 'phone-play', 'phone-record',
        'phone-bpm', 'phone-key', 'phone-undo', 'phone-redo', 'phone-mixer', 'phone-export',
      ];
      for (var i = 1; i < order.length; i++) {
        expect(x(order[i]), greaterThan(x(order[i - 1])), reason: order[i]);
      }
      expect(tester.getRect(phoneKey('phone-export')).right, greaterThan(844 - 60));
      expect(h.overflowsIn(['phone_top_bar.dart']), isEmpty);
    });

    testWidgets('every press area is 44 wide and as tall as the bar', (tester) async {
      await h.open(tester, h.song());
      for (final key in [
        'phone-back', 'phone-view-arrange', 'phone-view-edit',
        'phone-stop', 'phone-play', 'phone-record', 'phone-bpm', 'phone-key',
        'phone-undo', 'phone-redo', 'phone-mixer', 'phone-export',
      ]) {
        final size = tester.getSize(phoneKey(key));
        expect(size.width, greaterThanOrEqualTo(44), reason: key);
        expect(size.height, greaterThanOrEqualTo(43), reason: key);
      }
      // icon-only buttons say their name on a long press
      for (final tip in ['뒤로', '정지', '이 섹션 재생', '녹음 시작', '실행 취소', '다시 실행', '믹서', '내보내기']) {
        expect(find.byTooltip(tip), findsOneWidget, reason: tip);
      }
    });

    testWidgets('13. 667 x 375: nothing is hidden; the key and BPM chips get shorter', (tester) async {
      await h.open(tester, h.song(title: 'A long song title that will not fit'), size: kPhoneSmall);
      for (final key in _topBarButtons) {
        expect(phoneKey(key), findsOneWidget, reason: key);
        expect(tester.getRect(phoneKey(key)).right, lessThanOrEqualTo(667), reason: key);
      }
      expect(phoneKey('phone-editor-more'), findsNothing);
      expect(tester.getSize(phoneKey('phone-song-title')).width, greaterThanOrEqualTo(71));
      expect(h.overflowsIn(['phone_top_bar.dart']), isEmpty);
    });

    testWidgets('13. 667 x 375 in English: nothing is hidden (the view switch shows icons)', (tester) async {
      await h.open(tester, h.song(), size: kPhoneSmall, locale: 'en');
      for (final key in _topBarButtons) {
        expect(phoneKey(key), findsOneWidget, reason: key);
        expect(tester.getRect(phoneKey(key)).right, lessThanOrEqualTo(667), reason: key);
      }
      expect(phoneKey('phone-editor-more'), findsNothing);
      expect(h.overflowsIn(['phone_top_bar.dart']), isEmpty);
    });

    testWidgets('narrower than the smallest phone: the right end folds into one button', (tester) async {
      await h.open(tester, h.song(), size: const Size(560, 360));
      expect(phoneKey('phone-editor-more'), findsOneWidget);
      expect(phoneKey('phone-undo'), findsNothing);
      for (final key in ['phone-back', 'phone-stop', 'phone-play', 'phone-record', 'phone-bpm', 'phone-key']) {
        expect(phoneKey(key), findsOneWidget, reason: key);
      }
      await tester.tap(phoneKey('phone-editor-more'));
      await tester.pumpAndSettle();
      for (final text in ['실행 취소', '다시 실행', '믹서', '내보내기']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(h.overflowsIn(['phone_top_bar.dart']), isEmpty);
    });

    testWidgets('large text: the bar grows, the text keeps its size, nothing overflows', (tester) async {
      for (final locale in ['ko', 'en']) {
        for (final scale in [1.5, 2.0]) {
          await h.open(tester, h.song(), locale: locale, textScale: scale);
          expect(tester.getSize(phoneKey('phone-top-bar')).height, greaterThan(PhoneTopBar.height));
          expect(
            MediaQuery.textScalerOf(tester.element(phoneKey('phone-song-title'))).scale(14),
            14 * scale,
          );
          expect(h.overflowsIn(['phone_top_bar.dart']), isEmpty, reason: '$locale $scale');
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    });

    testWidgets('H. the BPM chip opens the playback settings', (tester) async {
      await h.open(tester, h.song());
      expect(find.text('92'), findsNothing); // "92 BPM" is one text
      await tester.tap(phoneKey('phone-bpm'));
      await tester.pumpAndSettle();
      // ui-025 E: a small window under the chip (phone_playback_settings_test)
      expect(phoneKey('playback-settings'), findsOneWidget);
      for (final text in ['메트로놈', '준비 박자', '구간 반복', '탭해서 맞추기']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      for (final text in ['카운트인', '마디 수', '트랙 비우기']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      await tempoUp(tester);
      expect(find.descendant(of: phoneKey('playback-settings'), matching: find.text('93 BPM')), findsOneWidget);
    });

    testWidgets('the key chip opens the key window', (tester) async {
      await h.open(tester, h.song());
      await tester.tap(phoneKey('phone-key'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-top-bar').hitTestable(), findsNothing);
    });

    testWidgets('5. the save line: not saved after an edit, saved after a save, red on a failure', (tester) async {
      final song = h.song();
      h.store.library.add(song);
      await h.open(tester, song);
      expect(saveText(tester), '저장됨');
      expect(saveDot(tester), const Color(0xFFA3E635));
      h.editor(tester).debugAddNotesToActive([]);
      h.commands(tester).undo(); // nothing to undo: still saved
      await tester.pump();
      expect(saveText(tester), '저장됨');
      // an edit (the tempo goes through the editor's undo)
      await tester.tap(phoneKey('phone-bpm'));
      await tester.pumpAndSettle();
      await tempoUp(tester);
      Navigator.of(tester.element(phoneKey('playback-settings'))).pop();
      await tester.pumpAndSettle();
      expect(saveText(tester), '저장 안 됨');
      await h.save(tester);
      expect(saveText(tester), '저장됨');
      // a failed save: red, and a press on the line tries again
      h.editor(tester).debugAddNotesToActive([]);
      h.store.failing = true;
      await tester.runAsync(() async => h.commands(tester).save());
      await tester.pump();
      expect(saveText(tester), '저장하지 못했어요');
      expect(saveDot(tester), const Color(0xFFEF4444));
      h.store.failing = false;
      final before = h.store.saves;
      await tester.runAsync(() async {
        await tester.tap(phoneKey('phone-save-retry'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(h.store.saves, before + 1);
      expect(saveText(tester), '저장됨');
    });

    testWidgets('a press on the title renames the song; undo brings the name back', (tester) async {
      await h.open(tester, h.song(title: 'First'));
      await tester.tap(phoneKey('phone-song-title'));
      await tester.pumpAndSettle();
      await tester.enterText(phoneKey('phone-title-field'), 'Second');
      await tester.tap(phoneKey('phone-title-ok'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phoneKey('phone-song-title')).data, 'Second');
      expect((await h.save(tester)).title, 'Second');
      h.commands(tester).undo();
      await tester.pump();
      expect(tester.widget<Text>(phoneKey('phone-song-title')).data, 'First');
    });

    // (ui-023: it was dimmed; now it is the vocal screen's own record)
    testWidgets('a vocal track: the record button is on (the vocal screen records with it)', (tester) async {
      await h.open(tester, h.song(tracks: ['vocal']));
      expect(onTapOf(tester, 'phone-record'), isNotNull);
      await h.open(tester, h.song(id: 'drums', tracks: ['drums']));
      expect(onTapOf(tester, 'phone-record'), isNotNull);
    });

    testWidgets('undo and redo are off until there is something to take back', (tester) async {
      await h.open(tester, h.song());
      expect(onTapOf(tester, 'phone-undo'), isNull);
      expect(onTapOf(tester, 'phone-redo'), isNull);
      await tester.tap(phoneKey('phone-song-title'));
      await tester.pumpAndSettle();
      await tester.enterText(phoneKey('phone-title-field'), 'Renamed');
      await tester.tap(phoneKey('phone-title-ok'));
      await tester.pumpAndSettle();
      await tester.tap(phoneKey('phone-undo'));
      await tester.pump();
      expect(tester.widget<Text>(phoneKey('phone-song-title')).data, 'Phone song');
      await tester.tap(phoneKey('phone-redo'));
      await tester.pump();
      expect(tester.widget<Text>(phoneKey('phone-song-title')).data, 'Renamed');
    });
  });

  group('B. the edit view', () {
    testWidgets('1. tool row + the surface only; three drum pads are at least 85 px tall', (tester) async {
      await h.open(tester, h.song(tracks: ['drums']));
      expect(phoneKey('phone-tool-row'), findsOneWidget);
      expect(tester.getSize(phoneKey('phone-tool-row')).height, 40);
      expect(tester.getTopLeft(phoneKey('phone-tool-row')).dy, PhoneTopBar.height);
      // no section row, no track list, no split handle, no transport row
      expect(find.byType(Arrangement), findsNothing);
      expect(phoneKey('phone-section-row'), findsNothing);
      expect(phoneKey('phone-split-handle'), findsNothing);
      expect(find.byType(TransportBar), findsNothing);
      expect(find.byType(DrumSurface), findsOneWidget);
      for (final pad in ['Lkick', 'Lsnare', 'Lhihat', 'Rkick']) {
        expect(tester.getSize(phoneKey(pad)).height, greaterThanOrEqualTo(85), reason: pad);
      }
      // the surface takes the rest of the screen
      expect(tester.getRect(find.byType(DrumSurface)).bottom, greaterThan(390 - 12));
    });

    testWidgets('the same on a phone with a notch and a home bar', (tester) async {
      await h.open(tester, h.song(tracks: ['drums']), insets: kPhoneInsets);
      expect(tester.getTopLeft(phoneKey('phone-top-bar')).dx, 47);
      expect(tester.getRect(phoneKey('phone-export')).right, lessThanOrEqualTo(844 - 47));
      expect(tester.getRect(find.byType(DrumSurface)).bottom, lessThanOrEqualTo(390 - 21));
      expect(tester.getSize(phoneKey('Lkick')).height, greaterThanOrEqualTo(80));
      expect(h.overflows, isEmpty);
    });

    testWidgets('3. the track chip lists every track; a pick shows that track and playback goes on', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'bass', 'drums', 'vocal']));
      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      // the chip shows the selected track with the desktop's names
      expect(tester.widget<Text>(phoneKey('phone-track-chip-name')).data, '드럼');
      expect(find.byType(DrumSurface), findsOneWidget);
      await tester.tap(phoneKey('phone-play'));
      await tester.pump();
      expect(find.byTooltip('일시정지'), findsOneWidget);

      // (the song is playing: the clock never settles)
      await tester.tap(phoneKey('phone-track-chip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final id in ['melody', 'bass', 'drums', 'vocal']) {
        expect(phoneKey('phone-track-item-$id'), findsOneWidget, reason: id);
        expect(tester.getSize(phoneKey('phone-track-item-$id')).height, greaterThanOrEqualTo(44));
      }
      Finder inItem(String id, Finder what) =>
          find.descendant(of: phoneKey('phone-track-item-$id'), matching: what);
      expect(inItem('melody', find.text('멜로디')), findsOneWidget);
      expect(inItem('bass', find.text('베이스')), findsOneWidget);
      expect(inItem('vocal', find.text('보컬')), findsOneWidget);
      // the current track has the check
      expect(inItem('drums', find.byIcon(LtIcons.check)), findsOneWidget);
      expect(inItem('melody', find.byIcon(LtIcons.check)), findsNothing);
      expect(phoneKey('phone-track-add'), findsOneWidget);

      await tester.tap(phoneKey('phone-track-item-melody'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<Text>(phoneKey('phone-track-chip-name')).data, '멜로디');
      expect(find.byType(DrumSurface), findsNothing);
      expect(find.byType(NotePads), findsOneWidget);
      expect(find.byTooltip('일시정지'), findsOneWidget, reason: 'still playing');
      await tester.tap(phoneKey('phone-stop'));
      await tester.pump();
      expect(find.byTooltip('이 섹션 재생'), findsOneWidget);
    });

    testWidgets('3. "Add track" at the end of the list opens the add-track window', (tester) async {
      await h.open(tester, h.song(tracks: ['drums']));
      await tester.tap(phoneKey('phone-track-chip'));
      await tester.pumpAndSettle();
      await tester.tap(phoneKey('phone-track-add'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('트랙 추가'), findsOneWidget);
    });

    testWidgets('the section name sits by the chip; with two sections a press lists them', (tester) async {
      await h.open(tester, h.song(tracks: ['drums']));
      expect(tester.widget<Text>(phoneKey('phone-section-name')).data, 'A');
      expect(phoneKey('phone-section-pick'), findsNothing, reason: 'one section: nothing to pick');

      final two = h.song(
        id: 'two',
        tracks: ['drums'],
        sections: [
          Section(id: 'a', name: 'A', bars: 2),
          Section(id: 'b', name: 'B', bars: 4),
        ],
      );
      await h.open(tester, two);
      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      await tester.tap(phoneKey('phone-section-pick'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: phoneKey('phone-section-item-1'), matching: find.text('4마디')),
        findsOneWidget,
      );
      await tester.tap(phoneKey('phone-section-item-1'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phoneKey('phone-section-name')).data, 'B');
    });

    testWidgets('4. play in the edit view plays this section', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'drums']));
      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      expect(find.byTooltip('이 섹션 재생'), findsOneWidget);
      await tester.tap(phoneKey('phone-play'));
      await tester.pump();
      expect(find.byTooltip('일시정지'), findsOneWidget);
      // not the whole-song preview: the surface still edits
      expect(find.byType(DrumSurface), findsOneWidget);
      await tester.tap(phoneKey('phone-play'));
      await tester.pump();
      expect(find.byTooltip('이 섹션 재생'), findsOneWidget);
    });

    for (final (track, mode) in [('drums', '패드'), ('drums', '그리드'), ('melody', '패드'), ('melody', '그리드')]) {
      testWidgets('12. $track $mode: nothing overflows at 844 x 390, 667 x 375, 932 x 430', (tester) async {
        for (final size in [kPhone, kPhoneSmall, kPhoneLarge]) {
          await h.open(tester, h.song(id: '$track-$mode', tracks: [track]), size: size);
          await tester.tap(find.text(mode).first);
          await tester.pumpAndSettle();
          if (mode == '그리드') {
            expect(find.byType(DrumSurface), findsNothing);
            expect(find.byType(NotePads), findsNothing);
          } else {
            expect(find.byType(StepGrid), findsNothing);
          }
          expect(h.overflows, isEmpty, reason: '$size');
        }
      });
    }
  });

  group('B. the edit view in other languages', () {
    testWidgets('12. English, the long stand-in texts, a notch and the small phone: no overflow in the phone rows', (tester) async {
      const files = ['phone_top_bar.dart', 'phone_track_chip.dart', 'edit_screen.dart'];
      for (final (name, locale, long) in [('en', 'en', false), ('long', 'ko', true)]) {
        for (final track in ['melody', 'drums', 'vocal']) {
          await h.open(
            tester,
            h.song(id: '$name-$track', tracks: [track]),
            locale: locale,
            long: long,
            size: kPhoneSmall,
            insets: kPhoneInsets,
          );
          expect(phoneKey('phone-tool-row'), findsOneWidget);
          expect(h.overflowsIn(files), isEmpty, reason: '$name $track');
          // the tool row scrolls sideways when its buttons do not fit
          await tester.drag(phoneKey('phone-tool-row'), const Offset(-200, 0));
          await tester.pumpAndSettle();
          expect(h.overflowsIn(files), isEmpty, reason: '$name $track');
        }
      }
    });

    testWidgets('large text (1.5x, 2x): the rows grow, nothing overflows in them', (tester) async {
      const files = ['phone_top_bar.dart', 'phone_track_chip.dart', 'phone_section_row.dart', 'edit_screen.dart'];
      for (final scale in [1.5, 2.0]) {
        await h.open(tester, h.song(id: 'big-$scale', tracks: ['melody', 'drums']), textScale: scale);
        expect(h.overflowsIn(files), isEmpty, reason: 'edit $scale');
        await tester.tap(phoneKey('phone-view-arrange'));
        await tester.pump();
        await tester.pump();
        await tester.tap(phoneKey('phone-section-chip-0'));
        await tester.pumpAndSettle();
        expect(h.overflowsIn(files), isEmpty, reason: 'arrange $scale');
      }
    });
  });

  group('the view switch', () {
    testWidgets('Arrange shows the track rows, Edit the surface; locked while counting in', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'drums']));
      await tester.tap(phoneKey('phone-view-arrange'));
      await tester.pump();
      expect(find.byType(Arrangement), findsOneWidget);
      expect(phoneKey('phone-tool-row'), findsNothing);
      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      expect(find.byType(Arrangement), findsNothing);
      expect(phoneKey('phone-tool-row'), findsOneWidget);
      // record: the count-in locks the switch
      await tester.tap(phoneKey('phone-record'));
      await tester.pump();
      expect(onTapOf(tester, 'phone-view-arrange'), isNull);
      await tester.tap(phoneKey('phone-stop'));
      await tester.pump(const Duration(seconds: 1));
      expect(onTapOf(tester, 'phone-view-arrange'), isNotNull);
    });
  });

  group('C. the arrange view', () {
    const six = ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal'];

    Future<void> arrange(WidgetTester tester) async {
      if (find.byType(Arrangement).evaluate().isNotEmpty) return;
      await tester.tap(phoneKey('phone-view-arrange'));
      await tester.pump();
      await tester.pump();
    }

    List<Section> twoSections() => [
      Section(id: 'a', name: 'A', bars: 2),
      Section(id: 'b', name: 'B', bars: 4),
    ];

    testWidgets('2. six track rows and "+ Track" show without scrolling at 844 x 390', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      expect(tester.getSize(phoneKey('phone-section-row')).height, PhoneSectionRow.height);
      expect(tester.getTopLeft(phoneKey('phone-section-row')).dy, PhoneTopBar.height);
      final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
      expect(lanes.rowHeight, 40);
      expect(lanes.labelWidth, 170);
      expect(lanes.showHeader, isFalse);
      for (final id in six) {
        final row = tester.getRect(phoneKey('track-label-$id'));
        expect(row.height, 40, reason: id);
        expect(row.width, 170, reason: id);
        expect(row.bottom, lessThanOrEqualTo(390), reason: id);
        expect(phoneKey('track-label-$id').hitTestable(), findsOneWidget, reason: id);
      }
      final add = tester.getRect(phoneKey('arrangement-add-track'));
      expect(add.bottom, lessThanOrEqualTo(390));
      expect(add.height, 40);
      // no tool row, no surface, no ruler row
      expect(phoneKey('phone-tool-row'), findsNothing);
      expect(find.byType(DrumSurface), findsNothing);
      expect(h.overflows, isEmpty);
      // "+ Track" under the names opens the add-track window
      await tester.tapAt(add.centerLeft + const Offset(85, 0));
      await tester.pumpAndSettle();
      expect(find.text('트랙 추가'), findsOneWidget);
    });

    testWidgets('the Solo and mute buttons of a row are 36 wide and as tall as the row', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      for (final key in ['solo-bass', 'mute-bass']) {
        final size = tester.getSize(phoneKey(key));
        expect(size.width, 36, reason: key);
        expect(size.height, greaterThanOrEqualTo(38), reason: key);
      }
      await tester.tap(phoneKey('mute-bass'));
      await tester.pump();
      expect((await h.save(tester)).mutes['bass'], isTrue);
      await tester.tap(phoneKey('solo-bass'));
      await tester.pump();
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).solos, {'bass'});
    });

    testWidgets('7. a press selects a track; a press on the selected track opens its edit view', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).activeId, 'drums');
      await tester.tap(phoneKey('track-name-bass'));
      await tester.pump();
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).activeId, 'bass');
      expect(phoneKey('phone-tool-row'), findsNothing, reason: 'one press only selects');
      await tester.tap(phoneKey('track-name-bass'));
      await tester.pump();
      expect(find.byType(Arrangement), findsNothing);
      expect(phoneKey('phone-tool-row'), findsOneWidget);
      expect(find.byType(NotePads), findsOneWidget);
    });

    testWidgets('the section chips say the name and the bar count; no repeat or delete inside them', (tester) async {
      final song = h.song(tracks: six, sections: twoSections());
      song.sections[1].repeats = 3;
      await h.open(tester, song);
      await arrange(tester);
      Finder inChip(int i, String text) =>
          find.descendant(of: phoneKey('phone-section-chip-$i'), matching: find.text(text));
      expect(inChip(0, 'A'), findsOneWidget);
      expect(inChip(0, '2마디'), findsOneWidget);
      expect(inChip(1, 'B'), findsOneWidget);
      expect(inChip(1, '4마디 ×3'), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no rename field in a chip');
      expect(phoneKey('phone-section-add'), findsOneWidget);
      // nothing picked yet: the hint, no tools
      expect(phoneKey('phone-section-tools'), findsNothing);
      expect(find.text('섹션을 누르면 길이 · 반복 · 복제가 나와요'), findsOneWidget);
      for (final key in ['phone-section-chip-0', 'phone-section-chip-1', 'phone-section-add']) {
        final size = tester.getSize(phoneKey(key));
        expect(size.width, greaterThanOrEqualTo(44), reason: key);
        expect(size.height, 38, reason: key);
      }
    });

    testWidgets('6. a press on a section shows its tools: bars, repeat, duplicate, delete; undo takes each back', (tester) async {
      await h.open(tester, h.song(tracks: six, sections: twoSections()));
      await arrange(tester);
      List<Section> sections() => h.editor(tester).debugSections;

      await tester.tap(phoneKey('phone-section-chip-1'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-section-tools'), findsOneWidget);
      expect(phoneKey('phone-section-hint'), findsNothing);
      expect(tester.widget<PhoneSectionRow>(find.byType(PhoneSectionRow)).activeIdx, 1);

      // bars
      await tester.tap(phoneKey('phone-section-bars-8'));
      await tester.pumpAndSettle();
      expect(sections()[1].bars, 8);
      h.commands(tester).undo();
      await tester.pumpAndSettle();
      expect(sections()[1].bars, 4);

      // repeat
      expect(tester.widget<Text>(phoneKey('phone-section-repeats')).data, anyOf('1', '×1'));
      await tester.ensureVisible(phoneKey('phone-section-repeat-more'));
      await tester.tap(phoneKey('phone-section-repeat-more'));
      await tester.pumpAndSettle();
      await tester.tap(phoneKey('phone-section-repeat-more'));
      await tester.pumpAndSettle();
      expect(sections()[1].repeats, 3);
      await tester.tap(phoneKey('phone-section-repeat-less'));
      await tester.pumpAndSettle();
      expect(sections()[1].repeats, 2);

      // duplicate: the copy comes right after and is selected
      await tester.ensureVisible(phoneKey('phone-section-duplicate'));
      await tester.tap(phoneKey('phone-section-duplicate'));
      await tester.pumpAndSettle();
      expect(sections(), hasLength(3));
      expect(tester.widget<PhoneSectionRow>(find.byType(PhoneSectionRow)).activeIdx, 2);
      h.commands(tester).undo();
      await tester.pumpAndSettle();
      expect(sections(), hasLength(2));

      // delete (an empty section goes at once)
      await tester.ensureVisible(phoneKey('phone-section-delete'));
      await tester.tap(phoneKey('phone-section-delete'));
      await tester.pumpAndSettle();
      expect(sections(), hasLength(1));
      h.commands(tester).undo();
      await tester.pumpAndSettle();
      expect(sections(), hasLength(2));
    });

    testWidgets('6. the tools go away on the same chip again and on a track; one section cannot be deleted', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-section-tools'), findsOneWidget);
      expect(onTapOf(tester, 'phone-section-delete'), isNull, reason: 'the only section');
      expect(find.byTooltip('섹션이 하나뿐이라 지울 수 없어요'), findsOneWidget);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-section-tools'), findsNothing);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-section-tools'), findsOneWidget);
      await tester.tap(phoneKey('track-name-bass'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-section-tools'), findsNothing);
    });

    testWidgets('6. the tools\' "Name" renames the section', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      await tester.tap(phoneKey('phone-section-rename'));
      await tester.pumpAndSettle();
      await tester.enterText(phoneKey('phone-section-name-field'), 'Verse');
      await tester.tap(phoneKey('phone-section-name-ok'));
      await tester.pumpAndSettle();
      expect(h.editor(tester).debugSections.single.name, 'Verse');
      h.commands(tester).undo();
      await tester.pumpAndSettle();
      expect(h.editor(tester).debugSections.single.name, 'A');
    });

    testWidgets('"+" adds a section; a section with notes asks before it is deleted', (tester) async {
      final song = h.song(tracks: six);
      song.sections.single.tracks['melody']!.pitchNotes.add(PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4));
      await h.open(tester, song);
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-add'));
      await tester.pumpAndSettle();
      expect(h.editor(tester).debugSections, hasLength(2));
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(phoneKey('phone-section-delete'));
      await tester.tap(phoneKey('phone-section-delete'));
      await tester.pumpAndSettle();
      expect(phoneKey('confirm-delete'), findsOneWidget);
      await tester.tap(phoneKey('confirm-delete-cancel'));
      await tester.pumpAndSettle();
      expect(h.editor(tester).debugSections, hasLength(2));
    });

    testWidgets('4. play in the arrange view plays the whole song; the tools are off meanwhile', (tester) async {
      await h.open(tester, h.song(tracks: six, sections: twoSections()));
      await arrange(tester);
      expect(find.byTooltip('곡 재생'), findsOneWidget);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(phoneKey('phone-play'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.byTooltip('일시정지'), findsOneWidget);
      // the whole song: 2 + 4 bars in the lanes, read-only
      final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
      expect(lanes.steps, 96);
      expect(lanes.onAddTrack, isNull);
      expect(phoneKey('phone-section-tools'), findsNothing);
      await tester.tap(phoneKey('phone-play'));
      await tester.pump();
      expect(find.byTooltip('곡 재생'), findsOneWidget);
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).steps, 32);
    });

    testWidgets('11. record in the arrange view goes to the selected track\'s edit view and counts in', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      await tester.tap(phoneKey('phone-record'));
      await tester.pump();
      expect(find.byType(Arrangement), findsNothing);
      expect(find.byType(DrumSurface), findsOneWidget);
      expect(find.text('4'), findsOneWidget, reason: 'the count-in');
      // the count leaves the top bar free
      expect(phoneKey('phone-stop').hitTestable(), findsOneWidget);
      await tester.tap(phoneKey('phone-stop'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('4'), findsNothing);
    });

    testWidgets('11. a vocal track selected: record only shows its screen', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'vocal']));
      await arrange(tester);
      await tester.tap(phoneKey('track-name-vocal'));
      await tester.pump();
      await tester.tap(phoneKey('phone-record'));
      await tester.pump();
      expect(find.byType(Arrangement), findsNothing);
      expect(find.text('4'), findsNothing, reason: 'no count-in: the first press only shows the vocal screen');
      // (ui-023: the next press records there: phone_vocal_test.dart)
      expect(onTapOf(tester, 'phone-record'), isNotNull);
    });

    testWidgets('12. no overflow at 667 x 375, 932 x 430 and with a notch; seven tracks scroll', (tester) async {
      for (final size in [kPhoneSmall, kPhoneLarge]) {
        await h.open(tester, h.song(id: 'size-${size.width}', tracks: six, sections: twoSections()), size: size);
        await arrange(tester);
        await tester.tap(phoneKey('phone-section-chip-0'));
        await tester.pumpAndSettle();
        expect(h.overflows, isEmpty, reason: '$size');
      }
      await h.open(tester, h.song(id: 'notch', tracks: six, sections: twoSections()), insets: kPhoneInsets);
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(tester.getRect(phoneKey('phone-section-row')).left, 47);
      expect(h.overflows, isEmpty, reason: 'notch');
      // the track rows scroll under the fixed section row
      final rowTop = tester.getTopLeft(phoneKey('phone-section-row')).dy;
      await tester.drag(find.byType(Arrangement), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(phoneKey('phone-section-row')).dy, rowTop);
    });

    testWidgets('12. English and the long stand-in texts: no overflow in the section row', (tester) async {
      await h.open(tester, h.song(id: 'en', tracks: six, sections: twoSections()), locale: 'en');
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(h.overflowsIn(['phone_section_row.dart', 'phone_top_bar.dart', 'arrangement.dart']), isEmpty);
      await h.open(tester, h.song(id: 'long', tracks: six, sections: twoSections()), long: true);
      await arrange(tester);
      await tester.tap(phoneKey('phone-section-chip-0'));
      await tester.pumpAndSettle();
      expect(h.overflowsIn(['phone_section_row.dart', 'phone_top_bar.dart', 'arrangement.dart']), isEmpty);
    });
  });

  group('F. the track window', () {
    const six = ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal'];

    /// The arrange view, then a long press on [id]'s name.
    Future<void> openWindow(WidgetTester tester, String id) async {
      if (find.byType(Arrangement).evaluate().isEmpty) {
        await tester.tap(phoneKey('phone-view-arrange'));
        await tester.pump();
        await tester.pump();
      }
      await tester.longPress(phoneKey('track-name-$id'));
      await tester.pumpAndSettle();
    }

    List<String> rows(WidgetTester tester) => [
      for (final m in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) m.id,
    ];

    testWidgets('7. a long press on a track name opens it: the name, what is in the track, every entry', (tester) async {
      final song = h.song(tracks: six);
      song.sections.single.tracks['melody']!.pitchNotes.addAll([
        PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4),
        PitchNote(midi: 62, freq: 293.66, step: 4, dur: 4),
      ]);
      await h.open(tester, song);
      await openWindow(tester, 'melody');
      expect(phoneKey('phone-track-sheet'), findsOneWidget);
      expect(tester.widget<Text>(phoneKey('track-sheet-name')).data, '멜로디');
      expect(tester.widget<Text>(phoneKey('track-sheet-summary')).data, '노트 2개 · 2마디');
      for (final key in [
        'track-sheet-rename', 'track-sheet-instrument', 'track-sheet-pan', 'track-sheet-up',
        'track-sheet-down', 'track-sheet-duplicate', 'track-sheet-clear', 'track-sheet-delete',
      ]) {
        expect(phoneKey(key), findsOneWidget, reason: key);
      }
      for (final text in ['이름 바꾸기', '악기 바꾸기', '좌우', '위로', '아래로', '트랙 복제', '노트 모두 지우기', '트랙 삭제']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // no groove on this track: no "turn groove off"
      expect(phoneKey('track-sheet-groove-off'), findsNothing);
      // every row is finger-sized
      for (final key in ['track-sheet-rename', 'track-sheet-duplicate', 'track-sheet-delete', 'track-sheet-up']) {
        expect(tester.getSize(phoneKey(key)).height, greaterThanOrEqualTo(48), reason: key);
      }
      // the long press did not start a reorder drag
      expect(rows(tester).first, 'melody');
      await tester.tap(phoneKey('track-sheet-close'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-track-sheet'), findsNothing);
    });

    testWidgets('a vocal track has no instrument entry', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'vocal']));
      await openWindow(tester, 'vocal');
      expect(tester.widget<Text>(phoneKey('track-sheet-name')).data, '보컬');
      expect(phoneKey('track-sheet-instrument'), findsNothing);
      expect(phoneKey('track-sheet-rename'), findsOneWidget);
    });

    testWidgets('8. rename: the new name shows on the row; a blank name gives the kind\'s name back', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await openWindow(tester, 'bass');
      await tester.tap(phoneKey('track-sheet-rename'));
      await tester.pumpAndSettle();
      expect(phoneKey('phone-track-sheet'), findsNothing);
      await tester.enterText(phoneKey('phone-track-name-field'), 'Low end');
      await tester.tap(phoneKey('phone-track-name-ok'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phoneKey('track-name-bass')).data, 'Low end');
      expect((await h.save(tester)).trackNames['bass'], 'Low end');
      h.commands(tester).undo();
      await tester.pump();
      expect(tester.widget<Text>(phoneKey('track-name-bass')).data, '베이스');
      h.commands(tester).redo();
      await tester.pump();
      await openWindow(tester, 'bass');
      await tester.tap(phoneKey('track-sheet-rename'));
      await tester.pumpAndSettle();
      await tester.enterText(phoneKey('phone-track-name-field'), '');
      await tester.tap(phoneKey('phone-track-name-ok'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phoneKey('track-name-bass')).data, '베이스');
    });

    testWidgets('8. duplicate, clear and delete are the desktop menu\'s', (tester) async {
      final song = h.song(tracks: ['melody', 'bass']);
      song.sections.single.tracks['melody']!.pitchNotes.add(PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4));
      await h.open(tester, song);
      // duplicate: a copy right under it, with its notes
      await openWindow(tester, 'melody');
      await tester.tap(phoneKey('track-sheet-duplicate'));
      await tester.pumpAndSettle();
      expect(rows(tester), hasLength(3));
      expect(rows(tester)[1], startsWith('melody_x'));
      final copy = rows(tester)[1];
      expect(tester.widget<Text>(phoneKey('track-name-$copy')).data, '멜로디 2');
      expect(h.editor(tester).debugSections.single.tracks[copy]!.pitchNotes, hasLength(1));
      // clear: the notes go (one undo brings them back)
      await openWindow(tester, copy);
      await tester.tap(phoneKey('track-sheet-clear'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.editor(tester).debugSections.single.tracks[copy]!.pitchNotes, isEmpty);
      h.commands(tester).undo();
      await tester.pump();
      expect(h.editor(tester).debugSections.single.tracks[copy]!.pitchNotes, hasLength(1));
      await tester.pump(const Duration(seconds: 6)); // the "cleared" notice goes
      // delete: a track with notes asks first
      await openWindow(tester, copy);
      await tester.tap(phoneKey('track-sheet-delete'));
      await tester.pumpAndSettle();
      expect(phoneKey('confirm-delete'), findsOneWidget);
      await tester.tap(phoneKey('confirm-delete-ok'));
      await tester.pumpAndSettle();
      expect(rows(tester), ['melody', 'bass']);
      h.commands(tester).undo();
      await tester.pump();
      expect(rows(tester), hasLength(3));
    });

    testWidgets('8. up / down move the track one row and the window stays; off at the ends', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'bass', 'drums']));
      await openWindow(tester, 'melody');
      expect(onTapOf(tester, 'track-sheet-up'), isNull, reason: 'the first row');
      await tester.tap(phoneKey('track-sheet-down'));
      await tester.pump();
      expect(rows(tester), ['bass', 'melody', 'drums']);
      expect(phoneKey('phone-track-sheet'), findsOneWidget);
      expect(onTapOf(tester, 'track-sheet-up'), isNotNull);
      await tester.tap(phoneKey('track-sheet-down'));
      await tester.pump();
      expect(rows(tester), ['bass', 'drums', 'melody']);
      expect(onTapOf(tester, 'track-sheet-down'), isNull, reason: 'the last row');
      await tester.tap(phoneKey('track-sheet-up'));
      await tester.pump();
      expect(rows(tester), ['bass', 'melody', 'drums']);
      // the order is the song's
      expect((await h.save(tester)).sections.single.order, ['bass', 'melody', 'drums']);
    });

    testWidgets('8. Pan: a drag is one undo step; a double tap is the centre', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'bass'], pan: {'bass': -0.5}));
      expect((await h.save(tester)).pan, {'bass': -0.5});
      await openWindow(tester, 'bass');
      expect(tester.widget<Text>(phoneKey('track-sheet-pan-label')).data, '왼쪽 50');
      await tester.tap(phoneKey('track-sheet-close'));
      await tester.pumpAndSettle();

      await openWindow(tester, 'melody');
      expect(tester.widget<Text>(phoneKey('track-sheet-pan-label')).data, '가운데');
      final slider = phoneKey('track-sheet-pan');
      final gesture = await tester.startGesture(tester.getCenter(slider));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(8, 0));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();
      final dragged = (await h.save(tester)).pan['melody'];
      expect(dragged, isNotNull);
      expect(dragged!, greaterThan(0));
      expect(tester.widget<Text>(phoneKey('track-sheet-pan-label')).data, '오른쪽 ${(dragged * 100).round()}');
      h.commands(tester).undo(); // the whole drag
      await tester.pump();
      expect((await h.save(tester)).pan, {'bass': -0.5});
      h.commands(tester).redo();
      await tester.pump();
      expect((await h.save(tester)).pan['melody'], dragged);
      // a double tap on the slider: back to the centre
      await tester.tap(slider);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(slider);
      await tester.pumpAndSettle();
      expect((await h.save(tester)).pan.containsKey('melody'), isFalse);
    });

    testWidgets('8. "turn groove off" shows only on a track with a groove and takes it off', (tester) async {
      final song = Song(
        id: 'groove',
        title: 'Groove',
        sections: h.song(tracks: ['melody', 'bass']).sections,
        trackGrooves: {'melody': const GrooveAssign(grooveId: 'builtin:swing8')},
      );
      await h.open(tester, song);
      await openWindow(tester, 'bass');
      expect(phoneKey('track-sheet-groove-off'), findsNothing);
      await tester.tap(phoneKey('track-sheet-close'));
      await tester.pumpAndSettle();
      await openWindow(tester, 'melody');
      expect(find.text('그루브 끄기'), findsOneWidget);
      await tester.tap(phoneKey('track-sheet-groove-off'));
      await tester.pump();
      expect(phoneKey('track-sheet-groove-off'), findsNothing, reason: 'nothing left to turn off');
      expect((await h.save(tester)).trackGrooves, isEmpty);
      h.commands(tester).undo();
      await tester.pump();
      expect((await h.save(tester)).trackGrooves.keys, ['melody']);
    });

    testWidgets('12. no overflow at 667 x 375, 932 x 430, with a notch, in English and with long texts', (tester) async {
      Song grooved(String id) => Song(
        id: id,
        title: 'Groove',
        sections: h.song(tracks: six).sections,
        trackGrooves: {'melody': const GrooveAssign(grooveId: 'builtin:swing8')},
      );
      const files = ['phone_track_sheet.dart'];
      for (final size in [kPhoneSmall, kPhone, kPhoneLarge]) {
        await h.open(tester, grooved('size-${size.width}'), size: size);
        await openWindow(tester, 'melody');
        final sheet = tester.getRect(phoneKey('phone-track-sheet'));
        expect(sheet.bottom, lessThanOrEqualTo(size.height), reason: '$size');
        expect(phoneKey('track-sheet-delete').hitTestable(), findsOneWidget, reason: '$size');
        expect(h.overflowsIn(files), isEmpty, reason: '$size');
        Navigator.of(tester.element(phoneKey('phone-track-sheet'))).pop();
        await tester.pumpAndSettle();
      }
      await h.open(tester, grooved('notch'), insets: kPhoneInsets);
      await openWindow(tester, 'melody');
      final sheet = tester.getRect(phoneKey('phone-track-sheet'));
      expect(sheet.left, greaterThanOrEqualTo(47));
      expect(sheet.right, lessThanOrEqualTo(844 - 47));
      expect(sheet.bottom, lessThanOrEqualTo(390 - 21));
      expect(h.overflowsIn(files), isEmpty);
      Navigator.of(tester.element(phoneKey('phone-track-sheet'))).pop();
      await tester.pumpAndSettle();
      await h.open(tester, grooved('en'), locale: 'en', size: kPhoneSmall);
      await openWindow(tester, 'melody');
      expect(h.overflowsIn(files), isEmpty, reason: 'en');
      Navigator.of(tester.element(phoneKey('phone-track-sheet'))).pop();
      await tester.pumpAndSettle();
      await h.open(tester, grooved('long'), long: true, size: kPhoneSmall);
      await openWindow(tester, 'melody');
      expect(h.overflowsIn(files), isEmpty, reason: 'long');
    });
  });

  group('G. track names', () {
    const six = ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal'];
    const old = ['Melody', 'Melody Fill', 'Bass', 'Drums', 'Beat Fill', 'Vocal', 'Audio'];

    testWidgets('14. the desktop\'s names in the rows, the chip, the list and the window; never the stored kind', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await tester.tap(phoneKey('phone-view-arrange'));
      await tester.pump();
      await tester.pump();
      String rowName(String id) => tester.widget<Text>(phoneKey('track-name-$id')).data!;
      expect(
        [for (final id in six) rowName(id)],
        ['멜로디', '멜로디 2', '베이스', '드럼', '샘플 패드', '보컬'],
      );
      for (final name in old) {
        expect(find.text(name), findsNothing, reason: 'arrange view: $name');
      }
      // the instrument stays under the name ("Piano 1", a drum kit's name)
      List<String?> texts(String id) => [
        for (final t in tester.widgetList<Text>(
          find.descendant(of: phoneKey('track-label-$id'), matching: find.byType(Text)),
        ))
          t.data,
      ];
      expect(texts('melody'), ['멜로디', 'Piano 1', 'S']);
      expect(texts('vocal'), ['보컬', 'S'], reason: 'a vocal lane has no instrument');

      await tester.longPress(phoneKey('track-name-beatDec'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(phoneKey('track-sheet-name')).data, '샘플 패드');
      for (final name in old) {
        expect(find.text(name), findsNothing, reason: 'track window: $name');
      }
      await tester.tap(phoneKey('track-sheet-close'));
      await tester.pumpAndSettle();

      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      await tester.pump();
      for (final name in old) {
        expect(find.text(name), findsNothing, reason: 'edit view: $name');
      }
      await tester.tap(phoneKey('phone-track-chip'));
      await tester.pumpAndSettle();
      for (final name in ['멜로디', '멜로디 2', '베이스', '샘플 패드', '보컬']) {
        expect(find.text(name), findsWidgets, reason: name);
      }
      for (final name in old) {
        expect(find.text(name), findsNothing, reason: 'track list: $name');
      }
    });

    testWidgets('14. the same in English: Melody, Melody 2, Bass, Drums, Sample Pad, Vocal', (tester) async {
      await h.open(tester, h.song(tracks: six), locale: 'en');
      await tester.tap(phoneKey('phone-view-arrange'));
      await tester.pump();
      await tester.pump();
      expect(
        [for (final id in six) tester.widget<Text>(phoneKey('track-name-$id')).data],
        ['Melody', 'Melody 2', 'Bass', 'Drums', 'Sample Pad', 'Vocal'],
      );
      for (final name in ['Melody Fill', 'Beat Fill', 'Audio']) {
        expect(find.text(name), findsNothing, reason: name);
      }
    });
  });

  group('D. the view a song opens in', () {
    const six = ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal'];

    Song withNotes(String id, List<String> tracks) {
      final song = h.song(id: id, tracks: tracks);
      song.sections.single.tracks[tracks.first]!.pitchNotes.add(
        PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4),
      );
      return song;
    }

    bool arrangeShown() => find.byType(Arrangement).evaluate().isNotEmpty;
    bool editShown() => phoneKey('phone-tool-row').evaluate().isNotEmpty;

    testWidgets('9. one track: the edit view; two or more with something in them: the arrange view', (tester) async {
      await h.open(tester, withNotes('one', ['melody']));
      expect(editShown(), isTrue);
      expect(arrangeShown(), isFalse);
      await h.open(tester, withNotes('two', ['melody', 'bass']));
      expect(arrangeShown(), isTrue);
      expect(editShown(), isFalse);
      await h.open(tester, withNotes('six', six));
      expect(arrangeShown(), isTrue);
    });

    testWidgets('9. a new song (nothing in it yet) opens in the edit view, whatever its tracks', (tester) async {
      await h.open(tester, h.store.createNew());
      expect(editShown(), isTrue);
      expect(arrangeShown(), isFalse);
      // the phone's new song still starts on the drum pads
      expect(find.byType(DrumSurface), findsOneWidget);
    });

    testWidgets('9. opened again, a song shows the view it was last in (until the app restarts)', (tester) async {
      await h.open(tester, withNotes('memo', six));
      expect(arrangeShown(), isTrue);
      await tester.tap(phoneKey('phone-view-edit'));
      await tester.pump();
      await tester.pump();
      expect(editShown(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());

      await h.open(tester, withNotes('memo', six));
      expect(editShown(), isTrue, reason: 'the view it was last in');
      // another song is not touched by that
      await h.open(tester, withNotes('other', six));
      expect(arrangeShown(), isTrue);
      // a press on the selected track is remembered as well
      await tester.tap(phoneKey('track-name-drums'));
      await tester.pump();
      expect(editShown(), isTrue);
      await h.open(tester, withNotes('other', six));
      expect(editShown(), isTrue);

      // an app restart forgets
      EditScreen.debugForgetPhoneViews();
      await h.open(tester, withNotes('memo', six));
      expect(arrangeShown(), isTrue);
    });

    // (ui-024 D: it was the plain "add a track" screen; now the phone's own
    // editor with the track cards: test/looptap/phone_new_song_test.dart)
    testWidgets('15. a song with no tracks: the editor with the track cards', (tester) async {
      final blank = Song(
        id: 'blank',
        title: 'Blank',
        sections: [
          Section(id: 'A', name: 'A', removedBaseTracks: {for (final t in kTracks) t.id}),
        ],
      );
      await h.open(tester, blank);
      expect(phoneKey('phone-top-bar'), findsOneWidget);
      expect(phoneKey('phone-no-tracks'), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
    });

    testWidgets('15. the first-song guide is as it was; leaving it for the editor shows the new skeleton', (tester) async {
      await tester.binding.setSurfaceSize(kPhone);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(tester, EditScreen(song: h.store.createNew(), guidedStart: true));
      expect(find.byType(GuidedHumPanel), findsOneWidget);
      expect(phoneKey('phone-top-bar'), findsNothing);
      tester.widget<GuidedHumPanel>(find.byType(GuidedHumPanel)).onEdit();
      await tester.pumpAndSettle();
      expect(find.byType(GuidedHumPanel), findsNothing);
      expect(phoneKey('phone-top-bar'), findsOneWidget);
      expect(editShown(), isTrue);
      expect(tester.widget<Text>(phoneKey('phone-track-chip-name')).data, '멜로디');
    });
  });

  group('E. the mixer', () {
    const six = ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal'];

    Future<void> openMixer(WidgetTester tester) async {
      await tester.tap(phoneKey('phone-mixer'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('10. a panel under the top bar: six columns without scrolling, no groove, no Pan', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await openMixer(tester);
      expect(find.byType(PhoneMixerPanel), findsOneWidget);
      final panel = tester.getRect(phoneKey('phone-mixer-panel'));
      expect(panel.top, greaterThanOrEqualTo(PhoneTopBar.height), reason: 'the top bar is not covered');
      expect(panel.bottom, lessThanOrEqualTo(390));
      for (final id in six) {
        final strip = tester.getRect(phoneKey('mixer-strip-$id'));
        expect(strip.left, greaterThanOrEqualTo(panel.left), reason: id);
        expect(strip.right, lessThanOrEqualTo(panel.right + .5), reason: id);
        expect(phoneKey('mixer-vol-$id'), findsOneWidget);
        expect(phoneKey('mixer-solo-$id'), findsOneWidget);
        expect(phoneKey('mixer-mute-$id'), findsOneWidget);
        for (final key in ['mixer-solo-$id', 'mixer-mute-$id']) {
          final size = tester.getSize(phoneKey(key));
          expect(size.width, greaterThanOrEqualTo(44), reason: key);
          expect(size.height, greaterThanOrEqualTo(44), reason: key);
        }
      }
      // the fader stands upright, 150 px
      final fader = tester.getSize(find.ancestor(of: phoneKey('mixer-vol-melody'), matching: find.byType(RotatedBox)));
      expect(fader.height, PhoneMixerPanel.faderHeight);
      // the desktop's names; no groove, no Pan
      expect(
        [for (final id in six) tester.widget<Text>(phoneKey('mixer-name-$id')).data],
        ['멜로디', '멜로디 2', '베이스', '드럼', '샘플 패드', '보컬'],
      );
      expect(find.text('그루브'), findsNothing);
      expect(phoneKey('mixer-groove-melody'), findsNothing);
      expect(phoneKey('mixer-pan-melody'), findsNothing);
      expect(find.text('C'), findsNothing, reason: 'no pan readout');
      expect(h.overflows, isEmpty);
    });

    testWidgets('10. play and stop work while it is open; the button, x and back close it', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await openMixer(tester);
      expect(phoneKey('phone-play').hitTestable(), findsOneWidget);
      await tester.tap(phoneKey('phone-play'));
      await tester.pump();
      expect(find.byTooltip('일시정지'), findsOneWidget);
      expect(find.byType(PhoneMixerPanel), findsOneWidget, reason: 'still open while playing');
      await tester.tap(phoneKey('phone-stop'));
      await tester.pump();
      expect(find.byTooltip('이 섹션 재생'), findsOneWidget);

      await tester.tap(phoneKey('phone-mixer')); // the button again
      await tester.pump();
      expect(find.byType(PhoneMixerPanel), findsNothing);
      await openMixer(tester);
      await tester.tap(phoneKey('phone-mixer-close'));
      await tester.pump();
      expect(find.byType(PhoneMixerPanel), findsNothing);
      // back: the mixer goes first, the editor stays
      await openMixer(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(PhoneMixerPanel), findsNothing);
      expect(phoneKey('phone-top-bar'), findsOneWidget);
      expect(h.store.saves, 0, reason: 'the editor was not left');
    });

    testWidgets('10. volume, Solo and mute are the editor\'s; a volume drag is one undo step', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'bass']));
      await openMixer(tester);
      expect(tester.widget<Text>(phoneKey('mixer-vol-label-melody')).data, '85');
      // up = louder (the fader stands upright)
      final gesture = await tester.startGesture(tester.getCenter(phoneKey('mixer-vol-melody')));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, 12));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();
      final lower = (await h.save(tester)).vol['melody']!;
      expect(lower, lessThan(.85), reason: 'dragged down = quieter');
      expect(tester.widget<Text>(phoneKey('mixer-vol-label-melody')).data, '${(lower * 100).round()}');
      h.commands(tester).undo();
      await tester.pump();
      expect((await h.save(tester)).vol['melody'] ?? .85, .85);

      await tester.tap(phoneKey('mixer-mute-bass'));
      await tester.pump();
      expect((await h.save(tester)).mutes['bass'], isTrue);
      // no volume drag while muted (the mixer's rule)
      expect(tester.widget<Slider>(phoneKey('mixer-vol-bass')).onChanged, isNull);
      await tester.tap(phoneKey('mixer-solo-melody'));
      await tester.pump();
      await tester.tap(phoneKey('phone-mixer-close'));
      await tester.pump();
      await tester.tap(phoneKey('phone-view-arrange'));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<Arrangement>(find.byType(Arrangement)).solos, {'melody'});
    });

    testWidgets('10. a song panned before opens with its pan untouched (it is in the track window now)', (tester) async {
      await h.open(tester, h.song(tracks: ['melody', 'bass'], pan: {'bass': -0.5, 'melody': 0.25}));
      await openMixer(tester);
      await tester.tap(phoneKey('mixer-solo-bass'));
      await tester.pump();
      expect((await h.save(tester)).pan, {'bass': -0.5, 'melody': 0.25});
    });

    testWidgets('seven tracks scroll sideways; record puts the mixer away', (tester) async {
      final song = h.song(tracks: six);
      song.sections.single
        ..extras.add(TrackRef('melody_x1', 'melody'))
        ..tracks['melody_x1'] = TrackData();
      await h.open(tester, song);
      await openMixer(tester);
      final panel = tester.getRect(phoneKey('phone-mixer-panel'));
      expect(tester.getRect(phoneKey('mixer-strip-melody_x1')).right, greaterThan(panel.right));
      await tester.drag(phoneKey('mixer-strips'), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(phoneKey('mixer-strip-melody_x1')).right, lessThanOrEqualTo(panel.right + .5));
      expect(h.overflows, isEmpty);

      await tester.tap(phoneKey('phone-record'));
      await tester.pump();
      expect(find.byType(PhoneMixerPanel), findsNothing, reason: 'the pads have to show');
      await tester.tap(phoneKey('phone-stop'));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('12. no overflow at 667 x 375, 932 x 430, with a notch, in English, with long texts and large text', (tester) async {
      const files = ['phone_mixer_panel.dart', 'phone_top_bar.dart'];
      for (final size in [kPhoneSmall, kPhoneLarge]) {
        await h.open(tester, h.song(id: 'size-${size.width}', tracks: six), size: size);
        await openMixer(tester);
        expect(h.overflows, isEmpty, reason: '$size');
        // six columns still show without scrolling on the small phone
        final panel = tester.getRect(phoneKey('phone-mixer-panel'));
        expect(tester.getRect(phoneKey('mixer-strip-vocal')).right, lessThanOrEqualTo(panel.right + .5), reason: '$size');
      }
      await h.open(tester, h.song(id: 'notch', tracks: six), insets: kPhoneInsets);
      await openMixer(tester);
      final panel = tester.getRect(phoneKey('phone-mixer-panel'));
      expect(panel.left, greaterThanOrEqualTo(47));
      expect(panel.bottom, lessThanOrEqualTo(390 - 21));
      expect(h.overflows, isEmpty, reason: 'notch');
      await h.open(tester, h.song(id: 'en', tracks: six), locale: 'en', size: kPhoneSmall);
      await openMixer(tester);
      expect(h.overflowsIn(files), isEmpty, reason: 'en');
      await h.open(tester, h.song(id: 'long', tracks: six), long: true, size: kPhoneSmall);
      await openMixer(tester);
      expect(h.overflowsIn(files), isEmpty, reason: 'long');
      await h.open(tester, h.song(id: 'big', tracks: six), textScale: 2);
      await openMixer(tester);
      expect(h.overflowsIn(files), isEmpty, reason: 'large text');
    });
  });
}
