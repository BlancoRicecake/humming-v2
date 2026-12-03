// The fixes that came out of the phone sweep (docs/work-orders/phone-sweep.md,
// the list A–G; the tool is phone_sweep_test.dart):
//
//   A  the centred window ("new song") keeps clear of a notch
//   B  the announcements' list keeps clear of the notch
//   C  "could not save" is never cut to "…": short words where it has no room
//   D  the first-song card's button keeps the program's typeface
//   F  the mixer's Solo, the track window's two move buttons and the apply
//      button get smaller, they are not cut
//   G  the track window's pan row does not overflow with wide words
//
// (E, the subscription window, is in phone_paywall_test.dart; G's hum
// window row is in phone_hum_window_test.dart.)
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/announcements/announcement_widgets.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/first_song_card.dart';
import 'package:humming/looptap/widgets/new_song_dialog.dart';
import 'package:humming/looptap/widgets/sheets/phone_note_windows.dart';

import '../support/desktop_view.dart' show showPhoneArrange;
import '../support/phone_editor.dart';
import '../support/phone_sheets.dart';

void main() {
  final h = PhoneEditorHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  Finder k(String key) => find.byKey(ValueKey(key));

  /// The text under [key] as it is laid out.
  RenderParagraph paragraph(WidgetTester tester, String key) =>
      tester.renderObject<RenderParagraph>(find.descendant(of: k(key), matching: find.byType(RichText)).first);

  /// The words under [key] are whole (no "…") and inside [key]'s box.
  void expectWhole(WidgetTester tester, String key) {
    final text = find.descendant(of: k(key), matching: find.byType(RichText)).first;
    expect(paragraph(tester, key).didExceedMaxLines, isFalse, reason: '$key is cut');
    final box = tester.getRect(k(key)), words = tester.getRect(text);
    expect(words.left, greaterThanOrEqualTo(box.left - .5), reason: '$key: the words start outside');
    expect(words.right, lessThanOrEqualTo(box.right + .5), reason: '$key: the words end outside');
  }

  /// The words under [key] are drawn at their own size (not scaled down).
  void expectFullSize(WidgetTester tester, String key) {
    final text = find.descendant(of: k(key), matching: find.byType(RichText)).first;
    expect(tester.getRect(text).width, closeTo(tester.getSize(text).width, .01), reason: '$key is scaled');
  }

  group('A. the centred window and the notch', () {
    for (final (name, size, insets) in const [
      ('844, notch on the right', kPhone, EdgeInsets.only(right: 47, bottom: 21)),
      ('844, notch on the left', kPhone, EdgeInsets.only(left: 47, bottom: 21)),
      ('667, both sides', kPhoneSmall, kPhoneInsets),
    ]) {
      testWidgets('the "new song" window and its close button are inside the safe area: $name', (tester) async {
        final overflows = <String>[];
        collectOverflows(overflows);
        await openPhoneSheet(
          tester,
          store: h.store,
          size: size,
          insets: insets,
          open: (context) => showNewSongDialog(context, phone: true),
        );
        final safe = Rect.fromLTRB(insets.left, insets.top, size.width - insets.right, size.height - insets.bottom);
        for (final key in ['new-song-close', 'new-song-hum', 'new-song-midi', 'new-song-blank']) {
          final r = tester.getRect(k(key));
          expect(r.left, greaterThanOrEqualTo(safe.left), reason: key);
          expect(r.right, lessThanOrEqualTo(safe.right), reason: key);
          expect(r.bottom, lessThanOrEqualTo(safe.bottom), reason: key);
        }
        // 8 in from a notch, the screen's edge where there is none
        final window = tester.getRect(k('new-song-dialog')).inflate(24);
        expect(window.left, closeTo(insets.left > 0 ? insets.left + 8 : 0, .5));
        expect(window.right, closeTo(size.width - (insets.right > 0 ? insets.right + 8 : 0), .5));
        expect(overflows, isEmpty);
      });
    }

    testWidgets('a screen with no notch (the PC): the window is where it was', (tester) async {
      await openPhoneSheet(
        tester,
        store: h.store,
        size: const Size(1280, 800),
        open: (context) => showNewSongDialog(context),
      );
      final window = tester.getRect(k('new-song-dialog')).inflate(24);
      expect(window.left, closeTo((1280 - 860) / 2, .5));
      expect(window.width, closeTo(860, .5));
      expect(window.center.dy, closeTo(400, .5));
    });
  });

  group('B. the announcements and the notch', () {
    testWidgets('the list starts 16 in from the notch on both sides and ends above the home indicator', (tester) async {
      await openPhoneSheet(
        tester,
        store: h.store,
        insets: kPhoneInsets,
        open: (context) => AnnouncementCenterScreen.open(context),
      );
      final list = tester.widget<ListView>(find.byType(ListView));
      expect(list.padding, const EdgeInsets.fromLTRB(16 + 47, 16, 16 + 47, 16 + 21));
      // what the list shows first (the "nothing new" line, or the notice
      // of changed terms) is clear of the notch
      final first = find.descendant(of: find.byType(ListView), matching: find.byType(RichText)).first;
      expect(tester.getRect(first).left, greaterThanOrEqualTo(47 + 16));
      expect(tester.getRect(first).right, lessThanOrEqualTo(kPhone.width - 47 - 16));
    });

    testWidgets('no notch: 16 all round, as before', (tester) async {
      await openPhoneSheet(tester, store: h.store, open: (context) => AnnouncementCenterScreen.open(context));
      expect(tester.widget<ListView>(find.byType(ListView)).padding, const EdgeInsets.all(16));
    });
  });

  group('C. "could not save" in the top bar', () {
    Text saveLine(WidgetTester tester) =>
        tester.widget<Text>(find.descendant(of: k('phone-save-state'), matching: find.byType(Text)));

    Future<void> failSave(WidgetTester tester) async {
      h.editor(tester).debugAddNotesToActive([]);
      h.store.failing = true;
      addTearDown(() => h.store.failing = false);
      await tester.runAsync(() async => h.commands(tester).save());
      await tester.pump();
    }

    testWidgets('667: the short words, whole; a screen reader hears the sentence', (tester) async {
      await h.open(tester, h.song(), size: kPhoneSmall);
      await failSave(tester);
      expect(saveLine(tester).data, '저장 실패');
      expect(saveLine(tester).semanticsLabel, '저장하지 못했어요');
      expect(paragraph(tester, 'phone-save-state').didExceedMaxLines, isFalse);
      expect(k('phone-save-retry'), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    // (wide words, large text: the title keeps room for the short words at
    // least, the rest of the bar gives way)
    for (final (name, size, insets, locale, scale) in const [
      ('667 en', kPhoneSmall, EdgeInsets.zero, 'en', 1.0),
      ('667 en notch x1.3', kPhoneSmall, kPhoneInsets, 'en', 1.3),
      ('844 en notch x1.3', kPhone, kPhoneInsets, 'en', 1.3),
      ('667 ko notch x1.3', kPhoneSmall, kPhoneInsets, 'ko', 1.3),
    ]) {
      testWidgets('the words are never cut: $name', (tester) async {
        await h.open(tester, h.song(), size: size, insets: insets, locale: locale, textScale: scale);
        await failSave(tester);
        final (short, whole) = locale == 'en' ? ('Save failed', 'Could not save') : ('저장 실패', '저장하지 못했어요');
        expect([short, whole], contains(saveLine(tester).data));
        expect(saveLine(tester).semanticsLabel, whole);
        expect(paragraph(tester, 'phone-save-state').didExceedMaxLines, isFalse);
        expect(k('phone-save-retry'), findsOneWidget);
        expect(h.overflows, isEmpty);
      });
    }

    testWidgets('where the sentence has room it is the sentence (932)', (tester) async {
      await h.open(tester, h.song(), size: kPhoneLarge);
      await failSave(tester);
      expect(saveLine(tester).data, '저장하지 못했어요');
      expect(paragraph(tester, 'phone-save-state').didExceedMaxLines, isFalse);
    });

    testWidgets('the other states keep their words on 667', (tester) async {
      await h.open(tester, h.song(), size: kPhoneSmall);
      expect(saveLine(tester).data, '저장 안 됨');
      expect(saveLine(tester).semanticsLabel, '저장 안 됨');
      await h.save(tester);
      expect(saveLine(tester).data, '저장됨');
    });
  });

  group('D. the first-song card', () {
    for (final compact in [true, false]) {
      testWidgets('the button is in the typeface of the title (compact: $compact)', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: loopTapTheme(),
            locale: const Locale('ko'),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 220,
                  height: compact ? 150 : 240,
                  child: FirstSongCard(onStart: () {}, compact: compact),
                ),
              ),
            ),
          ),
        );
        String? family(Finder of) =>
            tester.widget<RichText>(find.descendant(of: of, matching: find.byType(RichText)).last).text.style?.fontFamily;
        final title = tester.widget<RichText>(find.byType(RichText).first).text.style?.fontFamily;
        expect(title, isNotNull);
        expect(family(k('first-song-start'))?.split('_').first, title!.split('_').first);
      });
    }
  });

  group('F. words that were cut on a small phone with large English text', () {
    const size = kPhoneSmall, insets = kPhoneInsets;

    testWidgets('the mixer: "Solo" is whole', (tester) async {
      await h.open(tester, h.song(), size: size, insets: insets, locale: 'en', textScale: 1.3);
      // (this narrow, the bar's right end is one menu)
      await tester.tap(k('phone-editor-more'));
      await tester.pumpAndSettle();
      await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuItem<String> && w.value == 'mixer'));
      await tester.pumpAndSettle();
      for (final track in ['melody', 'bass', 'drums']) {
        expect(find.descendant(of: k('mixer-solo-$track'), matching: find.text('Solo')), findsOneWidget);
        expectWhole(tester, 'mixer-solo-$track');
      }
      expect(h.overflows, isEmpty);
    });

    testWidgets('the mixer at the usual size: "솔로" is not scaled', (tester) async {
      await h.open(tester, h.song());
      await tester.tap(k('phone-mixer'));
      await tester.pumpAndSettle();
      expectFullSize(tester, 'mixer-solo-melody');
    });

    testWidgets('the track window: "Move up" and "Move down" are whole, and G: the pan row does not overflow', (
      tester,
    ) async {
      await h.open(tester, h.song(), size: size, insets: insets, locale: 'en', textScale: 1.3);
      await showPhoneArrange(tester);
      await tester.longPress(k('track-name-melody'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: k('track-sheet-up'), matching: find.text('Move up')), findsOneWidget);
      expect(find.descendant(of: k('track-sheet-down'), matching: find.text('Move down')), findsOneWidget);
      expectWhole(tester, 'track-sheet-up');
      expectWhole(tester, 'track-sheet-down');
      // the slider keeps its room between the name and the value
      expect(tester.getSize(k('track-sheet-pan')).width, greaterThan(48));
      expect(tester.getRect(k('track-sheet-pan-label')).right, lessThanOrEqualTo(size.width - insets.right - 8));
      expect(h.overflows, isEmpty);
    });

    testWidgets('the track window at the usual size: nothing is scaled, the slider is as wide as before', (tester) async {
      await h.open(tester, h.song());
      await showPhoneArrange(tester);
      await tester.longPress(k('track-name-melody'));
      await tester.pumpAndSettle();
      expectFullSize(tester, 'track-sheet-up');
      expectFullSize(tester, 'track-sheet-down');
      final label = k('track-sheet-pan-label');
      expect(tester.getRect(label).width, closeTo(tester.getSize(label).width, .01));
      // icon 18 + gap 10 + the name + the slider + the value (44 at least)
      final row = tester.getRect(k('track-sheet-pan-reset'));
      expect(row.width, greaterThan(200));
    });

    testWidgets('the apply button: "Apply to 2 notes" is whole in a narrow window', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: loopTapTheme(),
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  child: PhoneApplyRow(id: 'quantize-window', label: 'Apply to 2 notes', onApply: () {}),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Apply to 2 notes'), findsOneWidget);
      expectWhole(tester, 'quantize-window-apply');
      expectWhole(tester, 'quantize-window-cancel');
    });

    testWidgets('the apply button with room: not scaled', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: loopTapTheme(),
          locale: const Locale('ko'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: PhoneApplyRow(id: 'quantize-window', label: '2개에 적용', onApply: () {}),
              ),
            ),
          ),
        ),
      );
      expectFullSize(tester, 'quantize-window-apply');
    });
  });
}
