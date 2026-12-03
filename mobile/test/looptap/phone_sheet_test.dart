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

  testWidgets('a tablet (the phone layout until PWO-09): not the whole screen, centred', (tester) async {
    await show(tester, size: const Size(1180, 820));
    final rect = phoneSheetRect(tester);
    expect(rect.size, PhoneSheet.maxSize);
    expect(rect.center, const Offset(590, 410));
  });
}
