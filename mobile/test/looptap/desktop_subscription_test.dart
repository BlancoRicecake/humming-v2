// biz-001 A (docs/specs/biz/biz-001-desktop-subscription.md, WO-09): the
// Windows subscription window, the PRO button, the account window and the
// "could not check your subscription" strip. Windows has no store: it shows
// the plans and "subscribe" (which, until the web checkout exists, signs in
// and says paying on the PC is not ready), never "restore purchases" or "the
// store is unavailable". Phones and the direct-download Mac build keep their
// windows (paywall_channel_refresh_test.dart).
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/widgets/store_qr.dart';
import 'package:humming/looptap/widgets/store_qr_data.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/pro_offline_banner.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';
import 'package:humming/screens/legal_doc_screen.dart';
import 'package:humming/services/entitlement_cache.dart';
import 'package:humming/services/iap_types.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

/// An account as the server would describe it; every field can be changed
/// while a window is open.
class _Store extends LoopStore {
  bool signedIn = true;
  bool pro = false;
  String? status, product, storeName;
  DateTime? renews, lapsed, checked;
  bool lapsedTrial = false;
  int? daysLeft;
  bool offlineGone = false;
  bool isLoaded = false;

  int refreshes = 0, signOuts = 0;

  /// What the next server check does before it answers ([refreshOk]).
  void Function(_Store s)? onRefresh;
  bool refreshOk = true;
  Completer<void>? gate;

  @override
  bool get loaded => isLoaded || super.loaded;
  @override
  bool get proActive => pro;
  @override
  String? get proStatus => status;
  @override
  String? get proProductId => product;
  @override
  String? get proStore => storeName;
  @override
  DateTime? get proRenewsAt => renews;
  @override
  DateTime? get proLapsedAt => pro ? null : lapsed;
  @override
  bool get proLapsedWasTrial => lapsedTrial;
  @override
  DateTime? get proCheckedAt => checked;
  @override
  bool get proUnverified => daysLeft != null;
  @override
  int? get proOfflineDaysLeft => daysLeft;
  @override
  bool get proOfflineLapsed => offlineGone;
  @override
  bool get iapEnabled => false;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'me', 'email': 'me@example.com', 'provider': 'Google'} : null;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<void> signOut() async {
    signOuts++;
    signedIn = false;
    pro = false;
    notifyListeners();
  }

  @override
  Future<bool> refreshSubscription() async {
    refreshes++;
    await gate?.future;
    onRefresh?.call(this);
    notifyListeners();
    return refreshOk;
  }

  void change(void Function(_Store s) f) {
    f(this);
    notifyListeners();
  }
}

void main() {
  final errors = <String>[];
  final opened = <Uri>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    opened.clear();
    AccountHost.openUrl = (url) async => opened.add(url);
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    AccountHost.reset();
  });

  /// A page with one button that opens [open] (a window of the app).
  Future<void> pump(
    WidgetTester tester,
    _Store store,
    void Function(BuildContext) open, {
    String locale = 'ko',
    Size size = const Size(1264, 681),
  }) async {
    useOfflineTestFonts();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          scaffoldMessengerKey: rootMessengerKey,
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(onPressed: () => open(context), child: const Text('open')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  void windowTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
        expect(errors, isEmpty);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A window opening or closing while a button of the window under it
  /// shows its spinner (which never "settles").
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }
  String textOf(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;
  List<String> textsUnder(WidgetTester tester, String key) => [
    for (final t in tester.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text))))
      if (t.data != null) t.data!,
  ];
  void paywall(BuildContext c, [PaywallTrigger trigger = PaywallTrigger.upgrade]) =>
      showPaywallSheet(c, trigger: trigger);

  group('the rule', () {
    test('only Windows subscribes through a web checkout', () {
      debugDefaultTargetPlatformOverride = null;
      expect(usesWebCheckout(TargetPlatform.windows), isTrue);
      for (final p in [TargetPlatform.macOS, TargetPlatform.linux, TargetPlatform.android, TargetPlatform.iOS]) {
        expect(usesWebCheckout(p), isFalse, reason: p.name);
      }
      expect(hasStorePurchases(TargetPlatform.windows), isFalse);
    });

    test('how long a saved Pro stands in for the server', () {
      debugDefaultTargetPlatformOverride = null;
      final now = DateTime.utc(2026, 11, 28, 12);
      EntitlementVerdict v({required Duration age, DateTime? expires, bool pro = true}) => EntitlementVerdict(
        userId: 'u1',
        pro: pro,
        checkedAt: now.subtract(age),
        expiresAt: expires,
        store: 'app_store',
      );
      expect(v(age: Duration.zero).offlineDaysLeft('u1', now), 7);
      expect(v(age: const Duration(days: 2, hours: 1)).offlineDaysLeft('u1', now), 5);
      expect(v(age: const Duration(days: 6, hours: 23)).offlineDaysLeft('u1', now), 1, reason: 'never 0 while it stands');
      expect(v(age: const Duration(days: 7, minutes: 1)).offlineDaysLeft('u1', now), isNull);
      expect(v(age: Duration.zero).offlineDaysLeft('someone-else', now), isNull);
      expect(v(age: Duration.zero, pro: false).offlineDaysLeft('u1', now), isNull);
      // the subscription itself runs out first: its end + 3 days of grace
      expect(v(age: Duration.zero, expires: now.subtract(const Duration(days: 1))).offlineDaysLeft('u1', now), 2);
      expect(v(age: Duration.zero, expires: now.subtract(const Duration(days: 4))).offlineDaysLeft('u1', now), isNull);
      // a week without the server: the reason the app is on the free plan
      expect(v(age: const Duration(days: 8)).offlineLapsed('u1', now), isTrue);
      expect(v(age: const Duration(days: 6)).offlineLapsed('u1', now), isFalse);
      expect(v(age: const Duration(days: 8)).offlineLapsed('u2', now), isFalse);
      expect(
        v(age: const Duration(days: 8), expires: now.subtract(const Duration(days: 5))).offlineLapsed('u1', now),
        isFalse,
        reason: 'that one simply ended',
      );
      // where it was bought is kept (and an older file without it still reads)
      final back = EntitlementVerdict.fromJson(v(age: Duration.zero).toJson())!;
      expect(back.store, 'app_store');
      expect(EntitlementVerdict.fromJson({'userId': 'u1', 'pro': true, 'checkedAt': now.toIso8601String()})!.store, isNull);
      expect(
        EntitlementVerdict.fromServer({'pro': true, 'store': 'PLAY_STORE'}, userId: 'u1', now: now).store,
        'play_store',
      );
    });
  });

  for (final locale in const ['ko', 'en']) {
    windowTest('$locale: the subscription window — three benefits, the two store codes of the phone app, sign in, the terms; nothing of a store', (tester) async {
      final ko = locale == 'ko';
      final store = _Store()..signedIn = false;
      // (a build that has the cloud: the third benefit is there)
      CloudAutoBackup.debugBuilt = true;
      addTearDown(() => CloudAutoBackup.debugBuilt = null);
      await pump(tester, store, paywall, locale: locale);
      expect(k('paywall-web'), findsOneWidget);
      expect(textOf(tester, 'paywall-title'), 'HumTrack PRO');
      expect(textsUnder(tester, 'paywall-benefit-songs'), ko ? ['곡을 마음껏', '무료는 4곡까지'] : ['As many songs as you like', 'The free plan stops at 4 songs']);
      expect(textsUnder(tester, 'paywall-benefit-export'), ko ? ['내보내기', '오디오(WAV · MP3) · MIDI · 스템'] : ['Export', 'Audio (WAV · MP3) · MIDI · stems']);
      expect(
        textsUnder(tester, 'paywall-benefit-cloud'),
        ko ? ['클라우드 백업', '곡을 올려 두고 다른 컴퓨터나 폰에서 받아요'] : ['Cloud backup', 'Keep songs in the cloud and get them on another computer or phone'],
      );
      // biz-001 E: nothing is sold on the PC; the way is the phone app
      expect(textOf(tester, 'paywall-phone-title'), ko ? '구독은 폰 앱에서 해요' : 'Subscribe in the phone app');
      expect(
        textsUnder(tester, 'paywall-phone').sublist(1, 7),
        ko
            ? ['1', 'QR을 찍어 HumTrack 앱을 받아요.', '2', '앱에서 PRO를 구독해요.', '3', '여기서 같은 계정으로 로그인하면 PC도 PRO가 돼요.']
            : ['1', 'Scan a code to get the HumTrack app.', '2', 'Subscribe to PRO in the app.', '3', 'Sign in here with that account for PRO.'],
      );
      expect(
        textOf(tester, 'paywall-prices'),
        ko ? '연간 ₩55,000 · 월간 ₩5,500 · 실제 결제 금액은 앱에서 확인해 주세요.' : 'Yearly ₩55,000 · monthly ₩5,500 · the app shows the price you pay.',
      );
      expect(textsUnder(tester, 'paywall-qr-ios'), ['iPhone · iPad']);
      expect(textsUnder(tester, 'paywall-qr-android'), ['Android']);
      expect(tester.widget<StoreQr>(find.descendant(of: k('paywall-qr-ios'), matching: find.byType(StoreQr))).rows, same(kAppStoreQr));
      expect(tester.widget<StoreQr>(find.descendant(of: k('paywall-qr-android'), matching: find.byType(StoreQr))).rows, same(kPlayStoreQr));
      for (final key in ['paywall-subscribe', 'paywall-plan-yearly', 'paywall-plan-monthly', 'paywall-web-soon']) {
        expect(k(key), findsNothing, reason: key);
      }
      expect(tester.widget<FilledButton>(k('paywall-have-sub')).onPressed, isNotNull);
      expect(
        find.descendant(of: k('paywall-have-sub'), matching: find.text(ko ? '폰에서 이미 구독했어요 · 로그인' : 'I already subscribed on my phone · Sign in')),
        findsOneWidget,
      );
      expect(find.descendant(of: k('paywall-terms'), matching: find.text(ko ? '서비스 약관' : 'Terms of Service')), findsOneWidget);
      expect(find.descendant(of: k('paywall-refund'), matching: find.text(ko ? '환불 정책' : 'Refund Policy')), findsOneWidget);
      // nothing of a store, nothing of the older "account Pro only" note
      final l = lookupL10n(Locale(locale));
      for (final gone in [l.payRestore, l.payStoreUnavailable, l.payAccountProOnly, l.payDesktopRefresh]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      for (final key in ['restore-purchases', 'paywall-account-pro-only', 'desktop-refresh-pro', 'paywall-sign-in', 'paywall-hint', 'paywall-lapsed']) {
        expect(k(key), findsNothing, reason: key);
      }
      // fits the window, nothing scrolls
      final box = tester.getRect(k('paywall-web'));
      expect(box.top, greaterThanOrEqualTo(20));
      expect(box.bottom, lessThanOrEqualTo(681 - 20));
    });
  }

  windowTest('why it opened and an ended subscription are said first; the terms open', (tester) async {
    final store = _Store()
      ..lapsed = DateTime(2026, 11, 20)
      ..status = 'expired';
    await pump(tester, store, (c) => paywall(c, PaywallTrigger.export), locale: 'en');
    expect(k('paywall-hint'), findsOneWidget);
    expect(textOf(tester, 'paywall-lapsed'), contains('Nov 20, 2026'));
    await tester.ensureVisible(k('paywall-refund'));
    await tester.pump();
    await tester.tap(k('paywall-refund'));
    await settle(tester); // (the document shows a spinner while it loads)
    expect(find.byType(LegalDocScreen), findsOneWidget);
  });

  windowTest('a code opens its store page in the browser too', (tester) async {
    final store = _Store()..signedIn = false;
    await pump(tester, store, paywall);
    await tester.tap(k('paywall-qr-ios'));
    await tester.pump();
    expect(opened.single.toString(), 'https://apps.apple.com/app/id6775845423');
    opened.clear();
    await tester.tap(k('paywall-qr-android'));
    await tester.pump();
    expect(opened.single.toString(), 'https://play.google.com/store/apps/details?id=com.humtrack.app');
    expect(store.refreshes, 0);
    expect(k('paywall-web'), findsOneWidget);
    // a build without the cloud does not promise it
    expect(k('paywall-benefit-songs'), findsOneWidget);
    expect(k('paywall-benefit-cloud'), findsNothing);
  });

  windowTest('"I already subscribed", signed in: the server is asked once while it is busy', (tester) async {
    final store = _Store()..gate = Completer<void>();
    await pump(tester, store, paywall, locale: 'en');
    expect(find.descendant(of: k('paywall-have-sub'), matching: find.text('Check my subscription again')), findsOneWidget);
    await tester.tap(k('paywall-have-sub'));
    await tester.pump();
    // busy: a second press sends nothing
    await tester.tap(k('paywall-have-sub'), warnIfMissed: false);
    await tester.pump();
    expect(store.refreshes, 1);
    expect(tester.widget<FilledButton>(k('paywall-have-sub')).onPressed, isNull);
    store.gate!.complete();
    await tester.pumpAndSettle();
    expect(textOf(tester, 'paywall-check-note'), 'This account has no subscription.');
    expect(k('paywall-web'), findsOneWidget, reason: 'the window stays');
    expect(tester.widget<FilledButton>(k('paywall-have-sub')).onPressed, isNotNull);
    expect(opened, isEmpty, reason: 'no browser');
  });

  windowTest('"I already subscribed", signed out: sign in first (and say why); the window goes on by itself once signed in', (tester) async {
    final store = _Store()..signedIn = false;
    await pump(tester, store, paywall);
    await tester.tap(k('paywall-have-sub'));
    await settle(tester);
    expect(textOf(tester, 'account-title'), '구독한 계정으로 로그인');
    expect(textOf(tester, 'account-sign-in-sub'), '구독은 계정에 붙어요. 로그인해 두면 다른 컴퓨터나 폰에서도 PRO로 쓸 수 있어요.');
    expect(store.refreshes, 0);
    // the browser comes back signed in
    store.change((s) => s.signedIn = true);
    await settle(tester);
    expect(k('account-sheet'), findsNothing, reason: 'the sign-in window closed itself');
    expect(store.refreshes, 1);
    expect(textOf(tester, 'paywall-check-note'), '이 계정에는 구독이 없어요.');
    // signed in now: the button asks to check again
    expect(find.descendant(of: k('paywall-have-sub'), matching: find.text('구독 다시 확인')), findsOneWidget);
  });

  windowTest('closing the sign-in window without signing in changes nothing', (tester) async {
    final store = _Store()..signedIn = false;
    await pump(tester, store, paywall);
    await tester.tap(k('paywall-have-sub'));
    await settle(tester);
    expect(k('account-sheet'), findsOneWidget);
    await tester.tap(find.descendant(of: k('account-sheet'), matching: find.byTooltip('닫기')));
    await settle(tester);
    expect(store.refreshes, 0);
    expect(k('paywall-web'), findsOneWidget);
    expect(k('paywall-check-note'), findsNothing);
  });

  windowTest('"I already subscribed": Pro closes the window; no subscription and no internet are said', (tester) async {
    final store = _Store();
    await pump(tester, store, paywall, locale: 'en');
    await tester.tap(k('paywall-have-sub'));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'paywall-check-note'), 'This account has no subscription.');
    store.refreshOk = false;
    await tester.tap(k('paywall-have-sub'));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'paywall-check-note'), 'That could not be checked. Check your internet connection.');
    // the phone's subscription has reached the server
    store
      ..refreshOk = true
      ..onRefresh = (s) => s.pro = true;
    await tester.tap(k('paywall-have-sub'));
    await tester.pumpAndSettle();
    expect(k('paywall-web'), findsNothing);
    expect(find.text('You are on PRO.'), findsOneWidget);
    expect(store.refreshes, 3);
  });

  windowTest('becoming Pro elsewhere while the window is open closes it', (tester) async {
    final store = _Store();
    await pump(tester, store, paywall);
    store.change((s) => s.pro = true);
    await tester.pumpAndSettle();
    expect(k('paywall-web'), findsNothing);
  });

  group('the account window', () {
    void account(BuildContext c) => showAccountSheet(c);

    for (final locale in const ['ko', 'en']) {
      windowTest('$locale: a yearly subscription — the next payment and its amount, "manage" opens the store it came from', (tester) async {
        final ko = locale == 'ko';
        final now = DateTime.now();
        final store = _Store()
          ..pro = true
          ..status = 'active'
          ..product = kProductYearly
          ..storeName = 'app_store'
          ..renews = DateTime(2027, 11, 26)
          ..checked = DateTime(now.year, now.month, now.day, 20, 1);
        await pump(tester, store, account, locale: locale);
        expect(textOf(tester, 'account-title'), ko ? '계정' : 'Account');
        expect(textOf(tester, 'account-email'), 'me@example.com');
        expect(find.text(ko ? '로그인됨 · Google' : 'Signed in · Google'), findsOneWidget);
        expect(textOf(tester, 'account-plan-title'), ko ? 'PRO · 연간 구독' : 'PRO · yearly');
        expect(
          textOf(tester, 'account-plan-sub'),
          ko ? '다음 결제일 2027년 11월 26일 · ₩55,000' : 'Next payment November 26, 2027 · ₩55,000',
        );
        expect(textOf(tester, 'account-checked-at'), ko ? '오늘 20:01' : 'Today 20:01');
        await tester.tap(k('account-manage'));
        await tester.pump();
        expect(opened.single.toString(), 'https://apps.apple.com/account/subscriptions');
        // the older rows are gone
        final l = lookupL10n(Locale(locale));
        expect(find.text(l.payDesktopRefresh), findsNothing);
        expect(find.text(l.payRestore), findsNothing);
        expect(find.text(l.payStoreUnavailable), findsNothing);
        expect(tester.getRect(k('account-sheet')).bottom, lessThanOrEqualTo(681 - 20));
      });
    }

    windowTest('each state says one thing: monthly from Google Play, a trial, cancelled, Pro without a date, ended, free', (tester) async {
      final store = _Store()
        ..pro = true
        ..status = 'active'
        ..product = kProductMonthly
        ..storeName = 'play_store'
        ..renews = DateTime(2026, 12, 28);
      await pump(tester, store, account, locale: 'en');
      expect(textOf(tester, 'account-plan-title'), 'PRO · monthly');
      expect(textOf(tester, 'account-plan-sub'), 'Next payment December 28, 2026 · ₩5,500');
      await tester.tap(k('account-manage'));
      await tester.pump();
      expect(opened.single.host, 'play.google.com');
      expect(opened.single.queryParameters['sku'], kProductMonthly);

      store.change((s) => s
        ..status = 'trial'
        ..product = kProductYearly
        ..renews = DateTime(2026, 12, 5));
      await tester.pump();
      expect(textOf(tester, 'account-plan-title'), 'PRO · free trial');
      expect(textOf(tester, 'account-plan-sub'), 'Payment starts on December 5, 2026 · ₩55,000');

      store.change((s) => s
        ..status = 'cancelled'
        ..renews = DateTime(2027, 11, 26));
      await tester.pump();
      expect(textOf(tester, 'account-plan-title'), 'PRO · cancelled');
      expect(textOf(tester, 'account-plan-sub'), 'Yours until November 26, 2027');

      // where it was bought is not known: say where to look instead
      store.change((s) => s
        ..status = 'active'
        ..storeName = null);
      await tester.pump();
      expect(k('account-manage'), findsNothing);
      expect(textOf(tester, 'account-manage-note'), 'Manage it in the store you subscribed in (App Store · Google Play).');

      // a Pro that is not a subscription (a review account): just PRO
      store.change((s) => s
        ..status = null
        ..product = null
        ..renews = null);
      await tester.pump();
      expect(textOf(tester, 'account-plan-title'), 'PRO');
      expect(k('account-plan-sub'), findsNothing);
      expect(k('account-manage'), findsNothing);
      expect(k('account-manage-note'), findsNothing);

      // ended
      store.change((s) => s
        ..pro = false
        ..status = 'expired'
        ..lapsed = DateTime(2026, 11, 20));
      await tester.pump();
      expect(textOf(tester, 'account-plan-title'), 'PRO ended on 2026-11-20');
      expect(find.descendant(of: k('account-resubscribe'), matching: find.text('Subscribe again')), findsOneWidget);
      await tester.tap(k('account-resubscribe'));
      await tester.pumpAndSettle();
      expect(k('paywall-web'), findsOneWidget);
      await tester.tap(k('paywall-close'));
      await tester.pumpAndSettle();

      // never subscribed
      store.change((s) => s
        ..status = null
        ..lapsed = null);
      await tester.pump();
      expect(textOf(tester, 'account-plan-title'), 'Free · up to 4 songs');
      expect(find.descendant(of: k('account-learn-pro'), matching: find.text('See what PRO gives')), findsOneWidget);
    });

    windowTest('"last checked" asks the server again; signing out signs out', (tester) async {
      final store = _Store()..gate = Completer<void>();
      await pump(tester, store, account, locale: 'en');
      expect(textOf(tester, 'account-checked-at'), 'Not checked yet');
      final now = DateTime.now();
      store.onRefresh = (s) => s.checked = DateTime(now.year, now.month, now.day, 9, 5);
      await tester.tap(k('account-checked'));
      await tester.pump();
      await tester.tap(k('account-checked'), warnIfMissed: false);
      await tester.pump();
      expect(store.refreshes, 1, reason: 'one request at a time');
      expect(k('account-checked-at'), findsNothing, reason: 'a spinner while it asks');
      store.gate!.complete();
      await tester.pumpAndSettle();
      expect(textOf(tester, 'account-checked-at'), 'Today 09:05');
      // checked on another day: the date too
      store.change((s) => s.checked = DateTime(2026, 3, 4, 18, 30));
      await tester.pump();
      expect(textOf(tester, 'account-checked-at'), 'Mar 4 18:30');
      await tester.tap(k('account-sign-out'));
      await tester.pumpAndSettle();
      expect(store.signOuts, 1);
      expect(k('account-plan'), findsNothing);
    });
  });

  group('the song list', () {
    late Directory root;
    setUp(() async {
      root = await Directory.systemTemp.createTemp('humtrack_subscription_');
      LoopStorage.rootOverride = root;
      await LoopStorage.ensureDirs();
      await LoopStorage.load();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => root.path,
      );
    });
    tearDown(() async {
      SongsScreen.debugDesktopOverride = null;
      EditScreen.debugDesktopOverride = null;
      LoopStorage.rootOverride = null;
      await root.delete(recursive: true);
    });

    Future<void> list(WidgetTester tester, _Store store, {String locale = 'ko'}) async {
      useOfflineTestFonts();
      SongsScreen.debugDesktopOverride = true;
      EditScreen.debugDesktopOverride = true;
      store.isLoaded = true;
      await tester.runAsync(() => store.upsert(Song(id: 'lt1', title: 'Mine')));
      tester.view.physicalSize = const Size(1264, 681);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<LoopStore>.value(
          value: store,
          child: MaterialApp(
            scaffoldMessengerKey: rootMessengerKey,
            locale: Locale(locale),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: const SongsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    windowTest('the PRO button is always there: the subscription window when free, the account window when Pro', (tester) async {
      final store = _Store();
      await list(tester, store);
      expect(k('songs-pro'), findsOneWidget);
      await tester.tap(k('songs-pro'));
      await tester.pumpAndSettle();
      expect(k('paywall-web'), findsOneWidget);
      expect(k('account-sheet'), findsNothing);
      await tester.tap(k('paywall-close'));
      await tester.pumpAndSettle();
      store.change((s) => s
        ..pro = true
        ..status = 'active');
      await tester.pump();
      await tester.tap(k('songs-pro'));
      await tester.pumpAndSettle();
      expect(k('account-sheet'), findsOneWidget);
      expect(k('account-plan'), findsOneWidget);
      expect(k('paywall-web'), findsNothing);
    });

    testWidgets('on a phone a free account has no PRO button (as before)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final store = _Store();
        await list(tester, store);
        expect(k('songs-pro'), findsNothing);
        expect(k('pro-offline-banner'), findsNothing);
        store.change((s) => s
          ..pro = true
          ..daysLeft = 3);
        await tester.pump();
        expect(k('songs-pro'), findsOneWidget);
        expect(k('pro-offline-banner'), findsNothing, reason: 'the strip is Windows only');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    for (final locale in const ['ko', 'en']) {
      windowTest('$locale: Pro that could not be checked says for how many days it stays; "check again" asks once; after a week it says why it is free', (tester) async {
        final ko = locale == 'ko';
        final store = _Store()
          ..pro = true
          ..daysLeft = 5
          ..gate = Completer<void>();
        await list(tester, store, locale: locale);
        expect(k('pro-offline-banner'), findsOneWidget);
        expect(
          textOf(tester, 'pro-offline-text'),
          ko
              ? '인터넷에 연결되지 않아 구독을 확인하지 못했어요. 5일 동안은 PRO로 계속 쓸 수 있어요.'
              : 'Your subscription could not be checked (no internet). PRO keeps working for 5 more days.',
        );
        expect(find.descendant(of: k('pro-offline-retry'), matching: find.text(ko ? '다시 확인' : 'Check again')), findsOneWidget);
        expect(tester.getRect(k('pro-offline-banner')).right, lessThanOrEqualTo(1264));
        // the server answers: the strip goes
        store.onRefresh = (s) => s.daysLeft = null;
        await tester.tap(k('pro-offline-retry'));
        await tester.pump();
        await tester.tap(k('pro-offline-retry'), warnIfMissed: false);
        await tester.pump();
        expect(store.refreshes, 1);
        store.gate!.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(k('pro-offline-banner'), findsNothing);
        // one day left reads as one day
        store.change((s) => s.daysLeft = 1);
        await tester.pump();
        expect(textOf(tester, 'pro-offline-text'), contains(ko ? '1일 동안은' : 'for 1 more day.'));
        // a week without the server
        store.change((s) => s
          ..daysLeft = null
          ..pro = false
          ..offlineGone = true);
        await tester.pump();
        expect(
          textOf(tester, 'pro-offline-text'),
          ko
              ? '7일 동안 구독을 확인하지 못해 무료로 바뀌었어요. 인터넷에 연결하고 다시 확인해 주세요.'
              : 'Your subscription could not be checked for 7 days, so the app is on the free plan. Connect to the internet and check again.',
        );
      });
    }

    testWidgets('the strip is its own widget: nothing when all is well', (tester) async {
      final store = _Store()..pro = true;
      await list(tester, store);
      expect(find.byType(ProOfflineBanner), findsOneWidget);
      expect(k('pro-offline-banner'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
