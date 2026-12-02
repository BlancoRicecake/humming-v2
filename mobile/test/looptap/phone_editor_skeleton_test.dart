// ui-020 (docs/specs/ui/ui-020-phone-editor-skeleton.md): the phone editor's
// skeleton. The numbers in the test names are the spec's acceptance tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/phone_section_row.dart';
import 'package:humming/looptap/widgets/phone_top_bar.dart';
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

  /// In the open playback settings: the bar count chip.
  Future<void> pickBars(WidgetTester tester, int bars) async {
    final chip = find.widgetWithText(ChoiceChip, '$bars');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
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
      expect(tester.getSize(phoneKey('phone-song-title')).width, greaterThanOrEqualTo(63));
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
      expect(find.text('재생 설정'), findsOneWidget);
      for (final text in ['메트로놈', '카운트인', '반복 · 구간 듣기', '마디 수', '트랙 비우기']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // the bar count is set there, as before
      await pickBars(tester, 4);
      expect(h.editor(tester).debugSections.single.bars, 4);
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
      // an edit (the bar count goes through the editor's undo)
      await tester.tap(phoneKey('phone-bpm'));
      await tester.pumpAndSettle();
      await pickBars(tester, 4);
      Navigator.of(tester.element(find.text('재생 설정'))).pop();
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

    testWidgets('a vocal track: the record button is dimmed and takes no press', (tester) async {
      await h.open(tester, h.song(tracks: ['vocal']));
      expect(onTapOf(tester, 'phone-record'), isNull);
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

    testWidgets('the Solo and mute buttons of a row are 40 x 40', (tester) async {
      await h.open(tester, h.song(tracks: six));
      await arrange(tester);
      for (final key in ['solo-bass', 'mute-bass']) {
        final size = tester.getSize(phoneKey(key));
        expect(size.width, 40, reason: key);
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
      expect(find.text('4'), findsNothing, reason: 'no count-in: the vocal screen records itself');
      expect(onTapOf(tester, 'phone-record'), isNull);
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
}
