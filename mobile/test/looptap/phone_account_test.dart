// ui-026 A (docs/specs/ui/ui-026-phone-account-cloud.md, PWO-07): the
// phone's account window in the landscape frame. Left: who is signed in and
// the plan. Right: the cloud rows, restore, sign out. Signed out: why on
// the left, the ways to sign in on the right.
//
// The store, the cloud's count and the automatic backup's states are
// stand-ins. The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/social_sign_in_buttons.dart';
import 'package:humming/services/iap_types.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneLarge, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  bool signedIn = true, pro = true, storeOn = true;
  String? product = kProductYearly;
  DateTime? renews = DateTime(2027, 12, 1);
  DateTime? lapsed;
  int restores = 0, signOuts = 0;
  final signIns = <String>[];

  @override
  bool get loaded => true;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'Heo', 'email': 'me@example.com', 'provider': 'Google'} : null;
  @override
  bool get proActive => pro;
  @override
  String? get proStatus => pro ? 'active' : null;
  @override
  String? get proProductId => pro ? product : null;
  @override
  DateTime? get proRenewsAt => pro ? renews : null;
  @override
  DateTime? get proLapsedAt => pro ? null : lapsed;
  @override
  bool get iapEnabled => storeOn;
  @override
  bool get authEnabled => true;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<RestoreOutcome> restorePurchases({Duration timeout = const Duration(seconds: 8)}) async {
    restores++;
    return RestoreOutcome.alreadyActive;
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    signedIn = false;
    notifyListeners();
  }

  @override
  Future<bool> signInWith(String provider) async {
    signIns.add(provider);
    signedIn = true;
    notifyListeners();
    return true;
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late Directory root;
  late _Store store;
  final auto = CloudAutoBackup.instance;
  final overflows = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_phone_account_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LayoutMode.debugDesktopOverride = false;
    CloudAutoBackup.debugBuilt = true;
    LoopPrefs.instance.cloudAutoBackup.value = false;
    LoopPrefs.instance.cloudWifiOnly.value = true;
    // (asked once already, except in the test of the question itself)
    LoopPrefs.instance.cloudAutoAsked = true;
    AccountHost.cloudCount = () async => 3;
    store = _Store();
    overflows.clear();
  });
  tearDown(() async {
    LayoutMode.debugDesktopOverride = null;
    CloudAutoBackup.debugBuilt = null;
    auto.debugReset();
    LoopPrefs.instance.cloudAutoBackup.value = false;
    LoopPrefs.instance.cloudWifiOnly.value = true;
    LoopPrefs.instance.cloudAutoAsked = false;
    AccountHost.reset();
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> show(
    WidgetTester tester, {
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
    bool forFreeExport = false,
    bool forSubscribe = false,
  }) async {
    collectOverflows(overflows);
    await openPhoneSheet(
      tester,
      store: store,
      size: size,
      insets: insets,
      locale: locale,
      long: long,
      open:
          (context) => showAccountSheet(context, forFreeExport: forFreeExport, forSubscribe: forSubscribe),
    );
  }

  double scrollOf(WidgetTester tester, String side) =>
      tester.state<ScrollableState>(find.descendant(of: k('phone-sheet-$side'), matching: find.byType(Scrollable))).position.maxScrollExtent;

  testWidgets('1, 2. signed in on PRO: who and the plan on the left; the cloud rows, restore, sign out on the right, in order', (tester) async {
    auto.debugShow(states: {'a': CloudAutoState.done, 'b': CloudAutoState.done});
    LoopPrefs.instance.cloudAutoBackup.value = true;
    await show(tester);
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '계정');
    final left = tester.getRect(k('phone-sheet-left')), right = tester.getRect(k('phone-sheet-right'));
    for (final key in ['account-name', 'account-email', 'account-plan']) {
      expect(left.contains(tester.getCenter(k(key))), isTrue, reason: key);
    }
    expect(tester.widget<Text>(k('account-name')).data, 'Heo');
    expect(find.text('로그인됨 · Google'), findsOneWidget);
    expect(tester.widget<Text>(k('account-plan-title')).data, 'PRO · 연간 구독');
    expect(tester.widget<Text>(k('account-plan-sub')).data, startsWith('다음 결제일'));
    expect(k('account-learn-pro'), findsNothing);
    var last = double.negativeInfinity;
    for (final key in ['account-cloud', 'account-cloud-songs', 'account-restore', 'account-sign-out']) {
      final r = tester.getRect(k(key));
      expect(right.contains(r.center), isTrue, reason: key);
      expect(r.top, greaterThan(last), reason: key);
      expect(r.height, greaterThanOrEqualTo(46), reason: key);
      last = r.top;
    }
    expect(find.text('클라우드 자동 백업'), findsOneWidget);
    expect(find.text('곡 2개가 모두 올라가 있어요'), findsOneWidget);
    expect(find.text('클라우드에서 곡 받기'), findsOneWidget);
    expect(find.text('올려 둔 곡 3개'), findsOneWidget);
    expect(find.text('구매 복원'), findsOneWidget);
    expect(find.text('로그아웃'), findsOneWidget);
    expect(overflows, isEmpty);
  });

  testWidgets('2. a monthly plan says so; a free account reads its limit and "see PRO" opens the subscription window', (tester) async {
    store.product = kProductMonthly;
    await show(tester);
    expect(tester.widget<Text>(k('account-plan-title')).data, 'PRO · 월간 구독');
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();

    store.pro = false;
    await show(tester);
    expect(tester.widget<Text>(k('account-plan-title')).data, '무료 · 곡 4개까지');
    expect(k('account-plan-sub'), findsNothing);
    expect(tester.getSize(k('account-learn-pro')).height, greaterThanOrEqualTo(44));
    await tester.tap(k('account-learn-pro'));
    await tester.pumpAndSettle();
    expect(k('paywall-phone'), findsOneWidget);
  });

  testWidgets('3. the automatic backup row is there only when it can run; its row switches it', (tester) async {
    await show(tester);
    expect(k('account-cloud'), findsNothing, reason: 'not offered on this device');
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();

    auto.debugShow(states: {'a': CloudAutoState.done});
    await show(tester);
    expect(k('account-cloud'), findsOneWidget);
    expect(tester.widget<Switch>(k('account-cloud-auto')).value, isFalse);
    // off: what turning it on does
    expect(find.textContaining('켜면 곡이 저절로 올라가요'), findsOneWidget);
    await tester.tap(find.text('클라우드 자동 백업'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudAutoBackup.value, isTrue);
    expect(find.text('곡 1개가 모두 올라가 있어요'), findsOneWidget);
    auto.debugShow(states: {'a': CloudAutoState.failed}, errors: {'a': StateError('x')});
    await tester.pumpAndSettle();
    expect(find.text('1개를 올리지 못했어요'), findsOneWidget);
    await tester.tap(k('account-cloud-auto'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudAutoBackup.value, isFalse);
    expect(overflows, isEmpty);
  });

  testWidgets('3. without Pro (where the backup could run): the row with a PRO mark in the switch\u2019s place opens the subscription window', (tester) async {
    store.pro = false;
    auto.debugShow(offered: false, teaser: true);
    await show(tester);
    expect(k('account-cloud'), findsOneWidget);
    expect(find.descendant(of: k('account-cloud-pro'), matching: find.text('PRO')), findsOneWidget);
    expect(k('account-cloud-auto'), findsNothing);
    expect(k('account-cloud-wifi'), findsNothing);
    await tester.tap(k('account-cloud'));
    await tester.pumpAndSettle();
    expect(k('paywall-phone'), findsOneWidget);
    expect(LoopPrefs.instance.cloudAutoBackup.value, isFalse);
  });

  testWidgets('20. turning it on the first time asks once: "not now" leaves it off, "turn on" turns it on, and it is not asked again', (tester) async {
    LoopPrefs.instance.cloudAutoAsked = false;
    auto.debugShow();
    await show(tester);
    await tester.tap(k('account-cloud'));
    await tester.pumpAndSettle();
    expect(k('cloud-auto-confirm'), findsOneWidget);
    for (final text in [
      '클라우드 자동 백업을 켤까요?',
      '곡과 그 안의 음',
      '보컬 녹음(목소리)',
      '내가 만든 소리',
      'Wi-Fi일 때만 올려요(계정 창에서 바꿀 수 있어요)',
      '개인정보처리방침',
      '켜지 않기',
      '켜기',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    for (final key in ['cloud-auto-privacy', 'cloud-auto-no', 'cloud-auto-yes']) {
      expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
    }
    // the whole window is on the screen
    final dialog = tester.getRect(k('cloud-auto-confirm'));
    expect(dialog.top, greaterThanOrEqualTo(0));
    expect(dialog.bottom, lessThanOrEqualTo(390));
    await tester.tap(k('cloud-auto-no'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudAutoBackup.value, isFalse);
    expect(LoopPrefs.instance.cloudAutoAsked, isFalse);

    await tester.tap(k('account-cloud-auto'));
    await tester.pumpAndSettle();
    await tester.tap(k('cloud-auto-yes'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudAutoBackup.value, isTrue);
    expect(LoopPrefs.instance.cloudAutoAsked, isTrue);
    // off and on again: no question
    await tester.tap(k('account-cloud-auto'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudAutoBackup.value, isFalse);
    await tester.tap(k('account-cloud-auto'));
    await tester.pumpAndSettle();
    expect(k('cloud-auto-confirm'), findsNothing);
    expect(LoopPrefs.instance.cloudAutoBackup.value, isTrue);
    expect(overflows, isEmpty);
  });

  testWidgets('4. "upload on Wi-Fi only" shows only while the backup is on; its row switches it; songs that wait for Wi-Fi are said', (tester) async {
    auto.debugShow(states: {'a': CloudAutoState.done});
    await show(tester);
    expect(k('account-cloud-wifi'), findsNothing);
    await tester.tap(k('account-cloud'));
    await tester.pumpAndSettle();
    expect(k('account-cloud-wifi'), findsOneWidget);
    expect(find.text('Wi-Fi에서만 올리기'), findsOneWidget);
    expect(tester.getSize(k('account-cloud-wifi')).height, greaterThanOrEqualTo(46));
    expect(tester.getRect(k('account-cloud-wifi')).top, greaterThan(tester.getRect(k('account-cloud')).top));
    expect(tester.getRect(k('account-cloud-wifi')).bottom, lessThanOrEqualTo(tester.getRect(k('account-cloud-songs')).top));
    expect(tester.widget<Switch>(k('account-cloud-wifi-switch')).value, isTrue, reason: 'on unless turned off');
    await tester.tap(find.text('Wi-Fi에서만 올리기'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudWifiOnly.value, isFalse);
    await tester.tap(k('account-cloud-wifi-switch'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.cloudWifiOnly.value, isTrue);

    auto.debugShow(states: {'a': CloudAutoState.done, 'b': CloudAutoState.waitingWifi, 'c': CloudAutoState.waitingWifi});
    await tester.pumpAndSettle();
    expect(find.text('2개가 Wi-Fi를 기다려요'), findsOneWidget);
    // (a failure is the more urgent thing to say)
    auto.debugShow(states: {'a': CloudAutoState.failed, 'b': CloudAutoState.waitingWifi});
    await tester.pumpAndSettle();
    expect(find.text('1개를 올리지 못했어요'), findsOneWidget);
    expect(overflows, isEmpty);
  });

  testWidgets('a build without the cloud: no cloud rows at all', (tester) async {
    CloudAutoBackup.debugBuilt = false;
    await show(tester);
    expect(k('account-cloud'), findsNothing);
    expect(k('account-cloud-songs'), findsNothing);
    expect(k('account-restore'), findsOneWidget);
  });

  testWidgets('the count of the cloud is not known: the row without it', (tester) async {
    AccountHost.cloudCount = () async => null;
    await show(tester);
    expect(k('account-cloud-songs'), findsOneWidget);
    expect(find.textContaining('올려 둔 곡'), findsNothing);
  });

  testWidgets('5. restore asks the store; sign out signs out and the window shows the ways to sign in', (tester) async {
    await show(tester);
    await tester.tap(k('account-restore'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.restores, 1);
    await tester.tap(k('account-sign-out'));
    await tester.pumpAndSettle();
    expect(store.signOuts, 1);
    expect(k('account-sign-out'), findsNothing);
    expect(find.byType(GoogleSignInButton), findsOneWidget);
    // (the toast of the restore)
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('5. no store on this device: restore says so and takes no press', (tester) async {
    store.storeOn = false;
    await show(tester);
    expect(find.text('스토어를 사용할 수 없어요'), findsOneWidget);
    await tester.tap(k('account-restore'));
    await tester.pumpAndSettle();
    expect(store.restores, 0);
  });

  testWidgets('6. signed out: why on the left, Apple, Google and e-mail on the right', (tester) async {
    store.signedIn = false;
    await show(tester);
    final left = tester.getRect(k('phone-sheet-left')), right = tester.getRect(k('phone-sheet-right'));
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '계정');
    expect(left.contains(tester.getCenter(k('account-sign-in-sub'))), isTrue);
    expect(find.text('HumTrack 에 로그인'), findsOneWidget);
    for (final type in [AppleSignInButton, GoogleSignInButton]) {
      expect(right.contains(tester.getCenter(find.byType(type))), isTrue, reason: '$type');
    }
    expect(tester.getSize(k('account-email-open')).height, greaterThanOrEqualTo(44));
    await tester.tap(k('account-email-open'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.byType(GoogleSignInButton));
    await tester.pumpAndSettle();
    expect(store.signIns, ['google']);
    // signed in: the same window shows the account
    expect(k('account-sign-out'), findsOneWidget);
    expect(overflows, isEmpty);
  });

  testWidgets('6. opened to export once for free: it says why, and closes by itself once signed in', (tester) async {
    store.signedIn = false;
    await show(tester, forFreeExport: true);
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '로그인하고 무료로 내보내기');
    expect(find.text('HumTrack 에 로그인'), findsNothing);
    expect(tester.widget<Text>(k('account-sign-in-sub')).data, isNot('Pro 구독과 구매 복원에 로그인이 필요해요.'));
    await tester.tap(find.byType(GoogleSignInButton));
    await tester.pumpAndSettle();
    expect(k('account-sheet'), findsNothing);
  });

  for (final (name, insets) in const [('844', EdgeInsets.zero), ('notch', kPhoneInsets)]) {
    testWidgets('8. 844 x 390 ($name): everything in view without scrolling', (tester) async {
      auto.debugShow(states: {'a': CloudAutoState.done});
      LoopPrefs.instance.cloudAutoBackup.value = true;
      await show(tester, insets: insets);
      expect(scrollOf(tester, 'left'), 0);
      expect(scrollOf(tester, 'right'), 0);
      expect(overflows, isEmpty);
    });
  }

  for (final (name, size, insets, locale, long) in const [
    ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
    ('932', kPhoneLarge, EdgeInsets.zero, 'ko', false),
    ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
    ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('8. nothing overflows, signed in (PRO, free) and signed out: $name', (tester) async {
      auto.debugShow(states: {'a': CloudAutoState.failed});
      await show(tester, size: size, insets: insets, locale: locale, long: long);
      await tester.ensureVisible(k('account-sign-out'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      store
        ..pro = false
        ..lapsed = DateTime(2026, 11, 20);
      await show(tester, size: size, insets: insets, locale: locale, long: long);
      expect(k('account-resubscribe'), findsOneWidget);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      store.signedIn = false;
      await show(tester, size: size, insets: insets, locale: locale, long: long, forSubscribe: true);
      await tester.tap(k('account-email-open'));
      await tester.pumpAndSettle();
      expect(overflows, isEmpty);
    });
  }

  testWidgets('9. the desktop layout keeps its stacked window', (tester) async {
    LayoutMode.debugDesktopOverride = true;
    await show(tester, size: const Size(1280, 720));
    expect(k('account-sheet'), findsOneWidget);
    expect(k('phone-sheet'), findsNothing);
  });
}
