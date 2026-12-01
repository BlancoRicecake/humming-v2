// biz-002 (docs/specs/biz/biz-002-desktop-sign-in-first.md): the Windows
// program starts signed in. Until someone is, the sign-in screen stands where
// the song list is; phones, the Mac and a build without sign-in keys start as
// before.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show AuthEventListener, rootMessengerKey;
import 'package:humming/looptap/screens/sign_in_gate.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/first_song_card.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/screens/legal_doc_screen.dart';
import 'package:humming/services/auth_service.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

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
  /// Every piece of text on the sign-in screen, top to bottom.
  List<String> texts(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(of: k('sign-in-gate'), matching: find.byType(Text)))
      .map((t) => t.data ?? t.textSpan!.toPlainText())
      .toList();

  Future<void> pump(
    WidgetTester tester,
    _Store store, {
    String locale = 'ko',
    Size size = const Size(1264, 681),
    Widget? songs,
    bool events = false,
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
          home: Builder(
            builder: (context) {
              final gate = SignInGate(
                child: songs ?? const Scaffold(body: Text('the songs', key: ValueKey('songs'))),
              );
              return events ? AuthEventListener(child: gate) : gate;
            },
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
      // the mark, the two buttons, the two legal links; in the corners the
      // mail sign-in and "contact us". Nothing that explains.
      expect(
        texts(tester),
        ko
            ? ['HumTrack', 'Google로 계속하기', 'Apple로 계속하기', '서비스 약관', '·', '개인정보처리방침', '이메일로 로그인', '문의하기']
            : [
                'HumTrack',
                'Continue with Google',
                'Continue with Apple',
                'Terms of Service',
                '·',
                'Privacy Policy',
                'Sign in with email',
                'Contact support',
              ],
      );
      // Google above Apple, the same width
      final google = tester.getRect(k('gate-google')), apple = tester.getRect(k('gate-apple'));
      expect(google.top, lessThan(apple.top));
      expect(google.width, apple.width);
      expect(k('gate-terms'), findsOneWidget);
      expect(k('gate-privacy'), findsOneWidget);
      expect(k('gate-contact'), findsOneWidget);
      // the two small links are out of the way, in the bottom corners
      final email = tester.getRect(k('gate-email')), contact = tester.getRect(k('gate-contact'));
      expect(email.top, greaterThan(tester.getRect(k('gate-privacy')).bottom));
      expect(email.left, lessThan(100));
      expect(contact.right, greaterThan(1264 - 100));
    });

    gateTest('$locale: a started sign-in adds no text, and with the mail form open nothing overflows in the first window', (tester) async {
      final store = _Store();
      await pump(tester, store, locale: locale);
      final before = texts(tester);
      await tester.tap(k('gate-google'));
      await tester.pumpAndSettle();
      expect(texts(tester), before);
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
    expect(k('sign-in-gate'), findsOneWidget);
  });

  // 2026-12-02, on the real program: Apple said no in the browser ("Unable to
  // exchange external code") and the program showed nothing at all.
  for (final locale in ['ko', 'en']) {
    final ko = locale == 'ko';
    gateTest('$locale: a sign-in that the browser brought back as failed is said', (tester) async {
      final store = _Store();
      final auth = AuthService.instance;
      addTearDown(() {
        auth.lastError = null;
        auth.debugPendingBrowser(null);
      });
      await pump(tester, store, locale: locale, events: true);
      auth.debugPendingBrowser('apple');
      auth.onAuthStreamError(const AuthException('Unable to exchange external code: cd3f'));
      await tester.pumpAndSettle();
      expect(find.text(ko ? '로그인 실패' : 'Sign-in failed'), findsOneWidget);
      expect(
        find.text(ko ? 'Apple 로그인에 실패했어요. 다시 시도해 주세요.' : 'Could not sign in with Apple. Please try again.'),
        findsOneWidget,
      );
      await tester.tap(find.text(ko ? '확인' : 'OK'));
      await tester.pumpAndSettle();
      expect(k('sign-in-gate'), findsOneWidget);
    });
  }

  gateTest('an error on the session stream while no browser sign-in is out says nothing', (tester) async {
    final store = _Store();
    final auth = AuthService.instance;
    addTearDown(() => auth.lastError = null);
    await pump(tester, store, locale: 'en', events: true);
    auth.debugPendingBrowser(null);
    auth.onAuthStreamError(const AuthException('refresh could not reach the server'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in failed'), findsNothing);
    expect(auth.lastError, isNull);
  });

  gateTest('the failure is said once: the same error again, with nothing out, is quiet', (tester) async {
    final store = _Store();
    final auth = AuthService.instance;
    addTearDown(() => auth.lastError = null);
    await pump(tester, store, locale: 'en', events: true);
    auth.debugPendingBrowser('google');
    auth.onAuthStreamError(const AuthException('access_denied'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    auth.onAuthStreamError(const AuthException('access_denied'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in failed'), findsNothing);
  });

  // any web page can ask the browser to open humtrack://auth/callback?error…
  gateTest('a sign-in given up in the browser long ago is not "failed" when a link comes much later', (tester) async {
    final store = _Store();
    final auth = AuthService.instance;
    addTearDown(() => auth.lastError = null);
    await pump(tester, store, locale: 'en', events: true);
    auth.debugPendingBrowser('google', at: DateTime.now().subtract(const Duration(minutes: 11)));
    auth.onAuthStreamError(const AuthException('made up by a web page'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in failed'), findsNothing);
    expect(auth.lastError, isNull);
  });

  gateTest('the words that came with the link are kept short and are not what is shown', (tester) async {
    final store = _Store();
    final auth = AuthService.instance;
    addTearDown(() => auth.lastError = null);
    await pump(tester, store, locale: 'en', events: true);
    auth.debugPendingBrowser('apple');
    auth.onAuthStreamError(AuthException('x' * 5000));
    await tester.pumpAndSettle();
    expect(auth.lastError!.raw!.length, lessThan(210));
    expect(find.text('Could not sign in with Apple. Please try again.'), findsOneWidget);
    expect(find.textContaining('xxxx'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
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
