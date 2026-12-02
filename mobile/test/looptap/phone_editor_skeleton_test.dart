// ui-020 (docs/specs/ui/ui-020-phone-editor-skeleton.md): the phone editor's
// skeleton. The numbers in the test names are the spec's acceptance tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/widgets/phone_top_bar.dart';
import 'package:humming/looptap/widgets/transport_bar.dart';

import '../support/phone_editor.dart';

const _topBarButtons = [
  'phone-back',
  'phone-song-title',
  'phone-save-state',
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
        'phone-back', 'phone-song-title', 'phone-stop', 'phone-play', 'phone-record',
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
        'phone-back', 'phone-stop', 'phone-play', 'phone-record', 'phone-bpm', 'phone-key',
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

    testWidgets('narrower than the smallest phone: the right end folds into one button', (tester) async {
      await h.open(tester, h.song(), size: const Size(480, 360));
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
}
