// biz-002 (docs/specs/biz/biz-002-desktop-sign-in-first.md): the Windows
// program starts signed in. Until someone is, the sign-in screen stands where
// the song list is; phones, the Mac and a build without sign-in keys start as
// before.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/screens/sign_in_gate.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/first_song_card.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/screens/legal_doc_screen.dart';
import 'package:humming/services/auth_service.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  bool signedIn = false;
  bool keys = true;
  bool startOk = true;
  AuthError? error;
  final started = <String>[];
  final emails = <String>[];

  @override
  bool get loaded => true;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'me', 'email': 'me@example.com', 'provider': 'Google'} : null;
  @override
  bool get authEnabled => keys;
  @override
  AuthError? get lastAuthError => error;
  @override
  bool get proActive => false;
  @override
  bool get iapEnabled => false;
  @override
  Future<bool> refreshSubscription() async => true;
  @override
  Future<bool> signInWith(String provider) async {
    started.add(provider);
    return startOk;
  }

  @override
  Future<bool> signInWithEmail(String email, String password) async {
    emails.add(email);
    signedIn = true;
    notifyListeners();
    return true;
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
    notifyListeners();
  }

  void change(void Function(_Store s) f) {
    f(this);
    notifyListeners();
  }
}

void main() {
  final errors = <String>[];

  Finder k(String key) => find.byKey(ValueKey(key));
  String textOf(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;

  Future<void> pump(
    WidgetTester tester,
    _Store store, {
    String locale = 'ko',
    Size size = const Size(1264, 681),
    Widget? songs,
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
          home: SignInGate(
            child: songs ?? const Scaffold(body: Text('the songs', key: ValueKey('songs'))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void gateTest(String description, WidgetTesterCallback body, {TargetPlatform platform = TargetPlatform.windows}) {
    testWidgets(description, (tester) async {
      errors.clear();
      debugDefaultTargetPlatformOverride = platform;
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

  test('the rule: only the Windows program starts signed in', () {
    expect(signInFirst(TargetPlatform.windows), isTrue);
    for (final p in [TargetPlatform.macOS, TargetPlatform.linux, TargetPlatform.android, TargetPlatform.iOS]) {
      expect(signInFirst(p), isFalse, reason: p.name);
    }
  });

  for (final locale in ['ko', 'en']) {
    final ko = locale == 'ko';
    gateTest('$locale: not signed in — the sign-in screen, not the songs', (tester) async {
      final store = _Store();
      await pump(tester, store, locale: locale);
      expect(k('sign-in-gate'), findsOneWidget);
      expect(k('songs'), findsNothing);
      expect(textOf(tester, 'gate-title'), ko ? '로그인하고 시작해요' : 'Sign in to start');
      expect(
        textOf(tester, 'gate-sub'),
        ko
            ? '폰 앱에서 구독한 계정으로 로그인하면 PC에서도 PRO예요. 처음이라면 Google이나 Apple 계정으로 바로 시작할 수 있어요.'
            : 'Sign in with the account you subscribed with in the phone app and you have PRO here too. New here? A Google or Apple account gets you started right away.',
      );
      expect(
        textOf(tester, 'gate-free'),
        ko ? '무료 계정은 곡 4개까지 만들 수 있어요.' : 'A free account can make up to 4 songs.',
      );
      expect(find.text(ko ? 'Google로 계속하기' : 'Continue with Google'), findsOneWidget);
      expect(find.text(ko ? 'Apple로 계속하기' : 'Continue with Apple'), findsOneWidget);
      // Google above Apple, the same width
      final google = tester.getRect(k('gate-google')), apple = tester.getRect(k('gate-apple'));
      expect(google.top, lessThan(apple.top));
      expect(google.width, apple.width);
      expect(k('gate-terms'), findsOneWidget);
      expect(k('gate-privacy'), findsOneWidget);
      expect(k('gate-contact'), findsOneWidget);
      expect(k('gate-waiting'), findsNothing, reason: 'nothing was started yet');
    });

    gateTest('$locale: with the browser note and the mail form open nothing overflows in the first window', (tester) async {
      final store = _Store();
      await pump(tester, store, locale: locale);
      await tester.tap(k('gate-google'));
      await tester.pumpAndSettle();
      expect(
        textOf(tester, 'gate-waiting'),
        ko
            ? '브라우저에서 로그인을 마치면 여기로 돌아와요. 브라우저가 안 열렸으면 버튼을 다시 눌러 주세요.'
            : 'Finish signing in in your browser and you come back here. If no browser opened, press the button again.',
      );
      await tester.tap(k('gate-email'));
      await tester.pumpAndSettle();
      expect(find.byType(EmailLoginForm), findsOneWidget);
      expect(k('gate-email'), findsNothing);
    });
  }

  gateTest('signing in shows the songs; signing out brings the screen back', (tester) async {
    final store = _Store();
    await pump(tester, store);
    expect(k('sign-in-gate'), findsOneWidget);
    store.change((s) => s.signedIn = true);
    await tester.pumpAndSettle();
    expect(k('sign-in-gate'), findsNothing);
    expect(k('songs'), findsOneWidget);
    store.change((s) => s.signedIn = false);
    await tester.pumpAndSettle();
    expect(k('sign-in-gate'), findsOneWidget);
    expect(k('songs'), findsNothing);
  });

  gateTest('already signed in when the program starts: the screen is never shown', (tester) async {
    final store = _Store()..signedIn = true;
    await pump(tester, store);
    expect(k('sign-in-gate'), findsNothing);
    expect(k('songs'), findsOneWidget);
  });

  gateTest('a build without sign-in keys is not gated (nobody could get in)', (tester) async {
    final store = _Store()..keys = false;
    await pump(tester, store);
    expect(k('sign-in-gate'), findsNothing);
    expect(k('songs'), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]) {
    gateTest('${platform.name}: starts without an account, as before', (tester) async {
      final store = _Store();
      await pump(tester, store);
      expect(k('sign-in-gate'), findsNothing);
      expect(k('songs'), findsOneWidget);
    }, platform: platform);
  }

  gateTest('each button starts its own provider; a start that failed says so', (tester) async {
    final store = _Store();
    await pump(tester, store, locale: 'en');
    await tester.tap(k('gate-apple'));
    await tester.pumpAndSettle();
    expect(store.started, ['apple']);
    expect(k('gate-waiting'), findsOneWidget);
    // the browser could not be opened
    store
      ..startOk = false
      ..error = AuthError.generic('google', 'no browser');
    await tester.tap(k('gate-google'));
    await tester.pumpAndSettle();
    expect(store.started, ['apple', 'google']);
    expect(find.text('Sign-in failed'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(k('gate-waiting'), findsNothing, reason: 'nothing is on its way');
    expect(k('sign-in-gate'), findsOneWidget);
  });

  gateTest('the mail form signs in an account that was made beforehand', (tester) async {
    final store = _Store();
    await pump(tester, store, locale: 'en');
    await tester.tap(k('gate-email'));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(EmailLoginForm), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), 'review@example.com');
    await tester.enterText(fields.at(1), 'secret');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(store.emails, ['review@example.com']);
    expect(k('songs'), findsOneWidget);
  });

  gateTest('the terms and the privacy policy open from the screen', (tester) async {
    final store = _Store();
    await pump(tester, store);
    await tester.tap(k('gate-terms'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<LegalDocScreen>(find.byType(LegalDocScreen)).doc, LegalDoc.terms);
    Navigator.of(tester.element(find.byType(LegalDocScreen))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(k('gate-privacy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<LegalDocScreen>(find.byType(LegalDocScreen)).doc, LegalDoc.privacy);
  });

  gateTest('"sign out" in the account window closes the window: the sign-in screen is what is left', (tester) async {
    final store = _Store()..signedIn = true;
    await pump(
      tester,
      store,
      locale: 'en',
      songs: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('songs'),
            onPressed: () => showAccountSheet(context),
            child: const Text('account'),
          ),
        ),
      ),
    );
    await tester.tap(k('songs'));
    await tester.pumpAndSettle();
    expect(k('account-sheet'), findsOneWidget);
    await tester.ensureVisible(k('account-sign-out'));
    await tester.tap(k('account-sign-out'));
    await tester.pumpAndSettle();
    expect(k('account-sheet'), findsNothing);
    expect(k('sign-in-gate'), findsOneWidget);
  });

  group('the first-song card', () {
    Future<String> hint(WidgetTester tester, String locale) async {
      late String text;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Builder(
            builder: (context) {
              text = firstSongHint(L10n.of(context));
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return text;
    }

    gateTest('Windows does not say "no sign-in needed"', (tester) async {
      expect(await hint(tester, 'ko'), '녹음 → 저장\n무료로 시작해요.');
    });
    gateTest('phones still do', (tester) async {
      expect(await hint(tester, 'ko'), '녹음 → 저장\n로그인 없이 무료로 시작해요.');
    }, platform: TargetPlatform.android);
  });
}
