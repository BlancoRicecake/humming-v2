// ui-025 A (docs/specs/ui/ui-025-phone-sheets.md, PWO-06): the phone's
// window frame. 8 px in from the safe area's sides, a 44 px top row with
// "close", two columns that scroll on their own, a footer that stays.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/phone_sheet.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  @override
  bool get loaded => true;
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  setUp(useOfflineTestFonts);

  Widget rows(String id, int n) => Column(
    children: [for (var i = 0; i < n; i++) SizedBox(key: ValueKey('$id-$i'), height: 50, child: Text('$id $i'))],
  );

  Future<void> show(
    WidgetTester tester, {
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    int left = 3,
    int right = 3,
    bool pinned = false,
    VoidCallback? onBack,
  }) => openPhoneSheet(
    tester,
    store: _Store(),
    size: size,
    insets: insets,
    open:
        (context) => showPhoneSheet<void>(
          context,
          builder:
              (_) => PhoneSheet(
                title: '제목',
                sub: '작은 글자',
                onBack: onBack,
                left: rows('l', left),
                right: rows('r', right),
                rightFooter: pinned ? const SizedBox(key: ValueKey('footer'), height: 48) : null,
              ),
        ),
  );

  testWidgets('1. 8 px in from the screen, a 44 px top row, "close" takes a 44 px press', (tester) async {
    await show(tester);
    expect(phoneSheetRect(tester), const Rect.fromLTRB(8, 8, 844 - 8, 390 - 8));
    expect(tester.getSize(k('phone-sheet-top')).height, 44);
    final close = tester.getSize(k('phone-sheet-close'));
    expect(close.width, greaterThanOrEqualTo(44));
    expect(close.height, greaterThanOrEqualTo(44));
    expect(find.byTooltip('닫기'), findsOneWidget);
    expect(find.text('제목'), findsOneWidget);
    expect(find.text('작은 글자'), findsOneWidget);
    // two columns of the same width, side by side
    final l = tester.getRect(k('phone-sheet-left')), r = tester.getRect(k('phone-sheet-right'));
    expect(l.width, r.width);
    expect(r.left - l.right, 16);
    expect(tester.takeException(), isNull);
  });

  testWidgets('1. a notch and a home indicator: 8 px in from the notch, above the indicator', (tester) async {
    await show(tester, insets: kPhoneInsets);
    expect(phoneSheetRect(tester), const Rect.fromLTRB(47 + 8, 8, 844 - 47 - 8, 390 - 21));
  });

  testWidgets('2. a press outside closes it; "close" closes it; "back" closes it', (tester) async {
    await show(tester, insets: kPhoneInsets);
    await tester.tapAt(const Offset(20, 200));
    await tester.pumpAndSettle();
    expect(k('phone-sheet'), findsNothing);

    await show(tester);
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();
    expect(k('phone-sheet'), findsNothing);

    await show(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('phone-sheet'), findsNothing);
  });

  testWidgets('3. a long column scrolls alone; the other column, the top row and a footer stay', (tester) async {
    await show(tester, size: kPhoneSmall, right: 12, pinned: true);
    final top = tester.getRect(k('phone-sheet-top'));
    final left0 = tester.getRect(k('l-0'));
    final footer = tester.getRect(k('footer'));
    expect(footer.bottom, lessThanOrEqualTo(phoneSheetRect(tester).bottom));
    final before = tester.getRect(k('r-0')).top;
    await tester.drag(k('phone-sheet-right'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(tester.getRect(k('r-0')).top, lessThan(before));
    expect(tester.getRect(k('l-0')), left0);
    expect(tester.getRect(k('phone-sheet-top')), top);
    expect(tester.getRect(k('footer')), footer);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an inner page: a "back" arrow before the title', (tester) async {
    var back = 0;
    await show(tester, onBack: () => back++);
    expect(tester.getSize(k('phone-sheet-back')).width, greaterThanOrEqualTo(44));
    await tester.tap(k('phone-sheet-back'));
    expect(back, 1);
    expect(k('phone-sheet'), findsOneWidget);
  });

  group('ui-030: the small window', () {
    Future<void> small(
      WidgetTester tester, {
      Size size = kPhone,
      int left = 2,
      int right = 2,
      double? top,
      bool body = false,
      bool footer = false,
    }) => openPhoneSheet(
      tester,
      store: _Store(),
      size: size,
      open:
          (context) => showPhoneSheet<void>(
            context,
            dim: false,
            builder:
                (_) =>
                    body
                        ? PhoneSheet.small(title: '작은 창', top: top, body: rows('b', left))
                        : PhoneSheet.small(
                          title: '작은 창',
                          top: top,
                          left: rows('l', left),
                          right: rows('r', right),
                          rightFooter: footer ? const SizedBox(key: ValueKey('footer'), height: 48) : null,
                        ),
          ),
    );

    testWidgets('1. as high as what is in it, at most 720 wide, in the middle; a 44 px top row and "close"', (tester) async {
      await small(tester, left: 2, right: 3);
      final rect = phoneSheetRect(tester);
      // the top row, the taller column (3 x 50), the paddings (4 + 12)
      expect(rect.height, closeTo(44 + 150 + 16, 1));
      expect(rect.width, 720);
      expect(rect.center.dx, 422);
      expect(rect.center.dy, closeTo(195, 1));
      expect(tester.getSize(k('phone-sheet-top')).height, 44);
      expect(tester.getSize(k('phone-sheet-close')).height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    });

    testWidgets('1. placed under the editor\u2019s two rows when asked; one body instead of two columns', (tester) async {
      await small(tester, top: 88, body: true, left: 2);
      final rect = phoneSheetRect(tester);
      expect(rect.top, 88);
      expect(rect.height, closeTo(44 + 100 + 16, 1));
      expect(k('phone-sheet-body'), findsOneWidget);
      expect(k('phone-sheet-left'), findsNothing);
    });

    testWidgets('1. longer than the screen: it stops at the screen, its columns scroll, a footer stays', (tester) async {
      await small(tester, size: kPhoneSmall, top: 88, left: 2, right: 12, footer: true);
      final rect = phoneSheetRect(tester);
      expect(rect.top, 88);
      expect(rect.bottom, 375 - 8);
      final footer = tester.getRect(k('footer'));
      expect(footer.bottom, lessThanOrEqualTo(rect.bottom));
      final before = tester.getRect(k('r-0')).top;
      await tester.drag(k('phone-sheet-right'), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getRect(k('r-0')).top, lessThan(before));
      expect(tester.getRect(k('footer')), footer);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2. a press outside closes it; "back" closes it', (tester) async {
      await small(tester, top: 88);
      await tester.tapAt(const Offset(20, 360));
      await tester.pumpAndSettle();
      expect(k('phone-sheet'), findsNothing);
      await small(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(k('phone-sheet'), findsNothing);
    });
  });

  testWidgets('a tablet (the phone layout until PWO-09): not the whole screen, centred', (tester) async {
    await show(tester, size: const Size(1180, 820));
    final rect = phoneSheetRect(tester);
    expect(rect.size, PhoneSheet.maxSize);
    expect(rect.center, const Offset(590, 410));
  });
}
