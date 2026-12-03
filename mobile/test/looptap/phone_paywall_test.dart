// ui-025 C (docs/specs/ui/ui-025-phone-sheets.md, PWO-06): the phone's
// subscription window in two columns. Left: why it opened, the benefits,
// the small links. Right: the two plans, what is billed, the auto-renewal
// words, and the button, which is in view from the start.
//
// The store is a stand-in (no purchase is started). The numbers in the
// test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';
import 'package:humming/screens/legal_doc_screen.dart';
import 'package:humming/services/iap_pricing.dart';
import 'package:humming/services/iap_service.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneLarge, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  bool storeOn = true, signedIn = true;
  DateTime? lapsed;
  final bought = <String>[];
  int restores = 0;

  /// The store's sheet is "open" until this completes.
  Completer<IapError?>? hold;

  @override
  bool get loaded => true;
  @override
  bool get proActive => false;
  @override
  bool get iapEnabled => storeOn;
  @override
  bool get isSignedIn => signedIn;
  @override
  DateTime? get proLapsedAt => lapsed;
  @override
  bool get proLapsedWasTrial => false;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<IapError?> buyYearly({void Function(String)? onAlreadyOwned}) async {
    bought.add('yearly');
    return hold?.future ?? Future.value(IapError.canceled);
  }

  @override
  Future<IapError?> buyMonthly({void Function(String)? onAlreadyOwned}) async {
    bought.add('monthly');
    return hold?.future ?? Future.value(IapError.canceled);
  }

  @override
  Future<RestoreOutcome> restorePurchases({Duration timeout = const Duration(seconds: 8)}) async {
    restores++;
    return RestoreOutcome.nothingFound;
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late _Store store;
  final overflows = <String>[];

  setUp(() {
    useOfflineTestFonts();
    LayoutMode.debugDesktopOverride = false;
    CloudAutoBackup.debugBuilt = true;
    store = _Store();
    overflows.clear();
  });
  tearDown(() {
    LayoutMode.debugDesktopOverride = null;
    CloudAutoBackup.debugBuilt = null;
  });

  Future<void> show(
    WidgetTester tester, {
    PaywallTrigger trigger = PaywallTrigger.upgrade,
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
  }) async {
    final framework = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        framework?.call(d);
      }
    };
    addTearDown(() => FlutterError.onError = framework);
    await openPhoneSheet(
      tester,
      store: store,
      size: size,
      insets: insets,
      locale: locale,
      long: long,
      open: (context) => showPaywallSheet(context, trigger: trigger),
    );
  }

  bool inside(WidgetTester tester, String key) {
    final sheet = phoneSheetRect(tester), r = tester.getRect(k(key));
    return sheet.contains(r.topLeft) && sheet.contains(r.bottomRight);
  }

  testWidgets('16. two columns: the benefits and the links on the left, the plans, the price, the words and the button on the right', (tester) async {
    await show(tester);
    expect(k('paywall-phone'), findsOneWidget);
    expect(find.text('HumTrack PRO'), findsOneWidget);
    final left = tester.getRect(k('phone-sheet-left')), right = tester.getRect(k('phone-sheet-right'));
    for (final key in ['paywall-benefit-songs', 'paywall-benefit-export', 'paywall-benefit-cloud']) {
      expect(left.contains(tester.getCenter(k(key))), isTrue, reason: key);
    }
    expect(find.text('곡을 마음껏'), findsOneWidget);
    expect(find.text('오디오 · MIDI · 스템'), findsOneWidget);
    expect(find.textContaining('MP3'), findsNothing, reason: 'the phone makes no MP3');
    expect(find.text('곡을 올려 두고 다른 컴퓨터나 폰에서 받아요'), findsOneWidget);
    for (final key in ['paywall-plan-$kProductYearly', 'paywall-plan-$kProductMonthly', 'paywall-billed', 'paywall-disclosure']) {
      expect(right.contains(tester.getCenter(k(key))), isTrue, reason: key);
    }
    expect(tester.getCenter(k('paywall-subscribe')).dx, greaterThan(right.left));
    // what is billed, and the auto-renewal words (never left out)
    expect(find.textContaining(IapPricing.yearlyLabel(), findRichText: true), findsWidgets);
    expect(tester.widget<Text>(k('paywall-disclosure')).data, contains('자동 갱신'));
    // the four links, in order, on the left
    final xs = [for (final key in ['restore-purchases', 'paywall-terms', 'paywall-privacy', 'paywall-refund']) tester.getRect(k(key))];
    for (final r in xs) {
      expect(r.height, greaterThanOrEqualTo(44));
      expect(r.center.dx, lessThan(right.left));
    }
    expect(find.text('구매 복원'), findsOneWidget);
    expect(find.text('서비스 약관'), findsOneWidget);
    expect(find.text('개인정보처리방침'), findsOneWidget);
    expect(find.text('환불 정책'), findsOneWidget);
    expect(overflows, isEmpty);
  });

  testWidgets('16. a build without the cloud: two benefits', (tester) async {
    CloudAutoBackup.debugBuilt = false;
    await show(tester);
    expect(k('paywall-benefit-songs'), findsOneWidget);
    expect(k('paywall-benefit-export'), findsOneWidget);
    expect(k('paywall-benefit-cloud'), findsNothing);
  });

  for (final (name, size, insets, locale, long) in const [
    ('844', kPhone, EdgeInsets.zero, 'ko', false),
    ('notch', kPhone, kPhoneInsets, 'ko', false),
    ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
    ('932', kPhoneLarge, EdgeInsets.zero, 'ko', false),
    ('en 844', kPhone, kPhoneInsets, 'en', false),
    ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
    ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('17. the subscribe button is in view from the start, and nothing overflows: $name', (tester) async {
      store.lapsed = DateTime(2026, 11, 20);
      await show(tester, trigger: PaywallTrigger.export, size: size, insets: insets, locale: locale, long: long);
      expect(inside(tester, 'paywall-subscribe'), isTrue);
      expect(tester.getSize(k('paywall-subscribe')).height, greaterThanOrEqualTo(44));
      expect(inside(tester, 'paywall-links'), isTrue);
      expect(k('paywall-lapsed'), findsOneWidget);
      expect(overflows, isEmpty);
    });
  }

  testWidgets('19. why it opened: one line under the title (export, the song limit), none otherwise', (tester) async {
    await show(tester, trigger: PaywallTrigger.export);
    expect(tester.widget<Text>(k('paywall-hint')).data, contains('내보내기'));
    expect(tester.getRect(k('paywall-hint')).top, greaterThanOrEqualTo(tester.getRect(k('phone-sheet-top')).bottom));
    expect(tester.getRect(k('paywall-hint')).bottom, lessThanOrEqualTo(tester.getRect(k('phone-sheet-left')).top));
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();
    await show(tester, trigger: PaywallTrigger.songQuota);
    expect(tester.widget<Text>(k('paywall-hint')).data, contains('곡 개수'));
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();
    await show(tester);
    expect(k('paywall-hint'), findsNothing);
  });

  testWidgets('20. the plan picked is the one billed and the one bought', (tester) async {
    await show(tester);
    String billed() => tester.widget<Text>(k('paywall-billed')).textSpan!.toPlainText();
    expect(billed(), startsWith(IapPricing.yearlyLabel()));
    final yearlyWords = tester.widget<Text>(k('paywall-disclosure')).data;
    await tester.tap(k('paywall-plan-$kProductMonthly'));
    await tester.pumpAndSettle();
    expect(billed(), startsWith(IapPricing.monthlyLabel()));
    expect(tester.widget<Text>(k('paywall-disclosure')).data, isNot(yearlyWords));
    await tester.tap(k('paywall-subscribe'));
    await tester.pumpAndSettle();
    expect(store.bought, ['monthly']);
    // (the store's sheet was put away: the window is as it was)
    expect(k('paywall-phone'), findsOneWidget);
    await tester.tap(k('paywall-plan-$kProductYearly'));
    await tester.pumpAndSettle();
    await tester.tap(k('paywall-subscribe'));
    await tester.pumpAndSettle();
    expect(store.bought, ['monthly', 'yearly']);
  });

  testWidgets('21. the links: restore asks the store; the three documents open', (tester) async {
    await show(tester);
    await tester.tap(k('restore-purchases'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.restores, 1);
    for (final key in ['paywall-terms', 'paywall-privacy', 'paywall-refund']) {
      await tester.tap(k(key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LegalDocScreen), findsOneWidget, reason: key);
      Navigator.of(tester.element(find.byType(LegalDocScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LegalDocScreen), findsNothing, reason: key);
    }
    // (the toast of the restore)
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('22. while the store is open the button waits and takes no second press; no store: it says so', (tester) async {
    store.hold = Completer<IapError?>();
    await show(tester);
    await tester.tap(k('paywall-subscribe'));
    await tester.pump();
    expect(find.descendant(of: k('paywall-subscribe'), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    await tester.tap(k('paywall-subscribe'));
    await tester.pump();
    expect(store.bought, ['yearly']);
    store.hold!.complete(IapError.canceled);
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('paywall-subscribe'), matching: find.byType(CircularProgressIndicator)), findsNothing);
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();

    store
      ..hold = null
      ..storeOn = false;
    await show(tester);
    expect(find.text('스토어를 사용할 수 없어요'), findsOneWidget);
    expect(inside(tester, 'paywall-store-unavailable'), isTrue);
    await tester.tap(k('paywall-subscribe'));
    await tester.pumpAndSettle();
    expect(store.bought, ['yearly'], reason: 'no purchase without a store');
    expect(overflows, isEmpty);
  });

  testWidgets('33. the desktop layout keeps its stacked window', (tester) async {
    LayoutMode.debugDesktopOverride = true;
    await show(tester, size: const Size(1280, 720));
    expect(k('paywall-phone'), findsNothing);
    expect(k('restore-purchases'), findsOneWidget);
    expect(find.text('HumTrack Pro'), findsOneWidget);
  });
}
