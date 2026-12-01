// Supabase 인증 통합. dart-define SUPABASE_URL/SUPABASE_ANON_KEY 미설정 시 비활성.
//
// 외부에 노출하는 인터페이스:
//   - bootstrap()        — main() 에서 한 번 호출 (Supabase.initialize)
//   - enabled            — 키 설정 완료 여부
//   - signInWith(...)    — apple / google OAuth (글로벌 타겟 — Kakao 미지원)
//   - signOut()          — 세션 종료
//   - onSession          — Stream<({email?, provider?, userId?})>; ProjectStore 에서 listen
//
// 비활성(키 미설정) 상태에서는 모든 호출이 false 반환 — 호출자는 mockLogin 으로 폴백.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, SocketException;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'observability_service.dart';

class AuthSession {
  const AuthSession({this.userId, this.email, this.provider});
  final String? userId;
  final String? email;
  final String? provider;
  bool get isSignedIn => userId != null;
}

/// 사용자 표시용 인증 에러 — UI 에서 L10n 으로 해석.
/// code 가 known 이면 ARB 키, 아니면 'generic' (raw 사용).
class AuthError {
  const AuthError._({required this.code, this.provider, this.providers = const [], this.raw, this.appleCode, this.appleMessage});
  final String code;
  final String? provider;       // 'Apple' | 'Google' | …
  final List<String> providers; // for identityBlockedSpecific
  final String? raw;
  final String? appleCode;
  final String? appleMessage;

  factory AuthError.disabled() => const AuthError._(code: 'disabled');
  factory AuthError.googleNoIdToken() => const AuthError._(code: 'googleNoIdToken');
  factory AuthError.identityBlockedGeneric() =>
      const AuthError._(code: 'identityBlockedGeneric');
  factory AuthError.identityBlockedSpecific(List<String> providers) =>
      AuthError._(code: 'identityBlockedSpecific', providers: providers);
  factory AuthError.appleCode(String code, String? message) =>
      AuthError._(code: 'appleCode', appleCode: code, appleMessage: message ?? '');
  factory AuthError.generic(String provider, String raw) =>
      AuthError._(code: 'generic', provider: provider, raw: raw);
}

/// 인증 관련 알림 이벤트 — UI 가 onAuthEvent 로 수신해 사용자에게 표시.
/// [signInFailed]: a sign-in that went out to the browser came back with a
/// "no" from the provider or the server ([AuthService.lastError] says what).
enum AuthEventKind { sessionExpired, refreshFailed, signInFailed }

class AuthEvent {
  const AuthEvent(this.kind, {this.detail});
  final AuthEventKind kind;
  final String? detail;
}

/// OAuth return scheme (PKCE: the callback must reach the app that started the
/// sign-in). The direct-download Mac build (flavor `direct`, bundle
/// com.humtrack.app.direct) registers `humtrack-direct` so its callback never
/// lands in the App Store app on the same Mac; every other build uses `humtrack`.
const String kAuthCallbackScheme =
    String.fromEnvironment('HUMTRACK_AUTH_SCHEME', defaultValue: 'humtrack');
const String kAuthCallbackUrl = '$kAuthCallbackScheme://auth/callback';

/// biz-002: the Windows program starts signed in (the song list is behind
/// the sign-in screen). Phones and the Mac start without an account.
bool signInFirst(TargetPlatform platform) => platform == TargetPlatform.windows;

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool _enabled = false;
  bool get enabled => _enabled;

  final _sessionCtl = StreamController<AuthSession>.broadcast();
  Stream<AuthSession> get onSession => _sessionCtl.stream;
  AuthSession _current = const AuthSession();
  AuthSession get current => _current;

  /// 세션 만료/리프레시 실패 등 사용자 안내가 필요한 이벤트 채널.
  /// UI(account_sheet, paywall 등)가 이 stream 을 listen 해 dialog/snackbar 표시.
  final _authEventCtl = StreamController<AuthEvent>.broadcast();
  Stream<AuthEvent> get onAuthEvent => _authEventCtl.stream;

  /// signInWith 가 false 반환했을 때 진단용 에러 — 사용자 취소면 null.
  /// UI 단에서 L10n 으로 해석해 snackbar/dialog 등으로 표시.
  AuthError? lastError;

  /// 가장 최근 signInWith 의 provider — appMetadata['provider'] 는 최초 가입 provider
  /// 만 가리키므로, 같은 이메일로 다른 provider 로그인 시 UI 표시를 정확히 하기 위해 별도 추적.
  /// bootstrap 시 cached session 복원이면 null → identities[latest] 로 폴백.
  String? _lastSignInProvider;

  /// The provider of a browser sign-in that has not come back yet, and when
  /// it went out. One that was given up in the browser is forgotten after
  /// [pendingBrowserFor]: a link opened much later is not "the sign-in failed".
  String? _pendingBrowser;
  DateTime? _pendingBrowserAt;
  static const pendingBrowserFor = Duration(minutes: 10);

  @visibleForTesting
  void debugPendingBrowser(String? provider, {DateTime? at}) {
    _pendingBrowser = provider;
    _pendingBrowserAt = provider == null ? null : (at ?? DateTime.now());
  }

  StreamSubscription? _sub;

  Future<void> bootstrap() async {
    const url = String.fromEnvironment('SUPABASE_URL');
    const anon = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (url.isEmpty || anon.isEmpty) {
      debugPrint('[supabase] keys not set — auth disabled (mock fallback)');
      return;
    }
    try {
      await sb.Supabase.initialize(url: url, anonKey: anon, debug: kDebugMode);
      _enabled = true;
      _sub = sb.Supabase.instance.client.auth.onAuthStateChange
          .listen(_onChange, onError: onAuthStreamError);
      // 부트 시점에 이미 세션이 있으면 즉시 발행.
      final cur = sb.Supabase.instance.client.auth.currentSession;
      if (cur != null) _emitFromSession(cur);
    } catch (e) {
      debugPrint('[supabase] init failed: $e');
    }
  }

  /// The browser came back with a failure instead of a session (the return
  /// address carries `error_description`; the library puts it on the session
  /// stream as an error). Without this nobody is told: the program would just
  /// keep waiting. Other errors on the stream (a refresh that could not reach
  /// the server, …) are dealt with where the token is asked for.
  @visibleForTesting
  void onAuthStreamError(Object e, [StackTrace? st]) {
    final provider = _pendingBrowser, since = _pendingBrowserAt;
    debugPrint('[supabase] auth stream error: $e');
    _pendingBrowser = null;
    _pendingBrowserAt = null;
    if (provider == null || since == null) return;
    if (DateTime.now().difference(since) > pendingBrowserFor) return;
    final name = provider == 'apple' ? 'Apple' : provider == 'google' ? 'Google' : provider;
    // the words come from the address that was opened (any web page can open
    // one): they are kept short, and never shown as they are
    final raw = e is sb.AuthException ? e.message : '$e';
    final words = raw.length > 200 ? '${raw.substring(0, 200)}…' : raw;
    lastError = AuthError.generic(name, words);
    _reportSignInFailure(provider, StateError('browser sign-in failed: $words'), st ?? StackTrace.current);
    _authEventCtl.add(AuthEvent(AuthEventKind.signInFailed, detail: words));
  }

  void _onChange(sb.AuthState s) {
    final session = s.session;
    if (session != null) {
      _pendingBrowser = null;
      _pendingBrowserAt = null;
    }
    if (session == null) {
      _current = const AuthSession();
    } else {
      _emitFromSession(session);
      return;
    }
    _sessionCtl.add(_current);
  }

  void _emitFromSession(sb.Session session) {
    final u = session.user;
    // 우선순위:
    //   1) _lastSignInProvider — 방금 사용한 provider (이번 세션에서 signInWith 호출이 있었음)
    //   2) identities 의 가장 최근 updated_at provider — cached session 복원 케이스
    //   3) appMetadata['provider'] — 최초 가입 provider 폴백
    String? provider = _lastSignInProvider;
    if (provider == null) {
      final ids = u.identities;
      if (ids != null && ids.isNotEmpty) {
        final latest = ids.reduce((a, b) {
          final at = a.updatedAt ?? a.lastSignInAt ?? '';
          final bt = b.updatedAt ?? b.lastSignInAt ?? '';
          return at.compareTo(bt) >= 0 ? a : b;
        });
        provider = latest.provider;
      }
      provider ??= u.appMetadata['provider'] as String?;
    }
    _current = AuthSession(userId: u.id, email: u.email, provider: provider);
    _sessionCtl.add(_current);
  }

  /// Email + password 로그인 — 스토어 리뷰용 사전 생성 계정 전용.
  /// public sign-up 은 백엔드에서 비활성. 사용자 취소가 따로 없으므로 실패
  /// 시 [lastError] 가 채워진다.
  Future<bool> signInWithEmail(String email, String password) async {
    lastError = null;
    _lastSignInProvider = 'email';
    if (!_enabled) {
      lastError = AuthError.disabled();
      return false;
    }
    try {
      final r = await sb.Supabase.instance.client.auth
          .signInWithPassword(email: email, password: password);
      return r.session != null;
    } on sb.AuthException catch (e, st) {
      debugPrint('[supabase] email signIn failed: ${e.message} (status=${e.statusCode})');
      lastError = AuthError.generic('Email', e.message);
      _reportSignInFailure('email', e, st);
      return false;
    } catch (e, st) {
      debugPrint('[supabase] email signIn error: $e');
      lastError = AuthError.generic('Email', '$e');
      _reportSignInFailure('email', e, st);
      return false;
    }
  }

  /// provider: 'apple' | 'google'.
  /// iOS 에서는 native AuthenticationServices(Apple) / GoogleSignIn(SDK) 으로
  /// idToken 을 받아 supabase.signInWithIdToken 호출 — Safari deep-link 라운드트립
  /// 없이 native sheet 만으로 인증 → 앱 자동 복귀.
  /// 그 외 플랫폼(Android/web) 은 기존 signInWithOAuth (browser redirect) 사용.
  /// 반환값 true: 흐름 시작/완료 성공. 실제 세션은 onSession 으로 도착.
  Future<bool> signInWith(String provider) async {
    lastError = null;
    _lastSignInProvider = provider;
    if (!_enabled) {
      lastError = AuthError.disabled();
      return false;
    }
    try {
      // iOS native Apple Sign In — 자동 복귀 문제 해결.
      if (Platform.isIOS && provider == 'apple') {
        return await _nativeAppleSignIn();
      }
      // Google native flow (iOS/Android 공통) — Safari 라운드트립 없이 native sheet.
      if (provider == 'google' && (Platform.isIOS || Platform.isAndroid)) {
        return await _nativeGoogleSignIn();
      }
      // Fallback: browser-based OAuth (Android Apple, web 등).
      sb.OAuthProvider p;
      switch (provider) {
        case 'apple':  p = sb.OAuthProvider.apple; break;
        case 'google': p = sb.OAuthProvider.google; break;
        default: return false;
      }
      await sb.Supabase.instance.client.auth.signInWithOAuth(
        p,
        redirectTo: kAuthCallbackUrl,
      );
      _pendingBrowser = provider;
      _pendingBrowserAt = DateTime.now();
      return true;
    } catch (e, st) {
      debugPrint('[supabase] signIn($provider) failed: $e');
      lastError = AuthError.generic(provider, '$e');
      _reportSignInFailure(provider, e, st);
      return false;
    }
  }

  /// 로그인 실패 보고 (M8) — 사용자 취소는 호출부에서 걸러진다. provider 만
  /// 태깅하고 이메일 등 PII 는 보내지 않는다.
  void _reportSignInFailure(String provider, Object e, StackTrace st) {
    ObservabilityService.instance.captureException(
      e, st,
      tags: {'auth_provider': provider, 'auth_error': lastError?.code ?? 'unknown'},
      hint: 'sign-in failed ($provider)',
    );
  }

  Future<bool> _nativeAppleSignIn() async {
    String? email;
    try {
      final rawNonce = _randomNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
      email = credential.email; // Apple 은 첫 가입 때만 채워주고 그 이후 null.
      final idToken = credential.identityToken;
      if (idToken == null) return false;
      await sb.Supabase.instance.client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      return true;
    } on SignInWithAppleAuthorizationException catch (e, st) {
      debugPrint('[supabase] apple native cancel/fail: ${e.code}');
      if (e.code != AuthorizationErrorCode.canceled) {
        lastError = AuthError.appleCode(e.code.name, e.message);
        _reportSignInFailure('apple', e, st);
      }
      return false;
    } catch (e, st) {
      debugPrint('[supabase] apple native error: $e');
      lastError = await _humanizeAuthError('Apple', e, email: email);
      _reportSignInFailure('apple', e, st);
      return false;
    }
  }

  Future<bool> _nativeGoogleSignIn() async {
    String? email;
    const webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    final googleSignIn = GoogleSignIn(
      serverClientId: webClientId.isEmpty ? null : webClientId,
      scopes: const ['email', 'profile'],
    );
    try {
      final account = await googleSignIn.signIn();
      if (account == null) return false;
      email = account.email;
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if (idToken == null) {
        lastError = AuthError.googleNoIdToken();
        _reportSignInFailure('google', StateError('google idToken missing'), StackTrace.current);
        // 캐시 비워서 다음 시도 시 chooser 표시.
        await googleSignIn.signOut().catchError((_) => null);
        return false;
      }
      await sb.Supabase.instance.client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      return true;
    } catch (e, st) {
      debugPrint('[supabase] google native error: $e');
      lastError = await _humanizeAuthError('Google', e, email: email);
      _reportSignInFailure('google', e, st);
      // 실패 시 Google SDK 의 cached account 를 비워야 다음 탭에서 chooser 가 다시 뜸.
      // 안 비우면 같은 계정으로 silent 재시도 → 같은 에러 반복.
      await googleSignIn.signOut().catchError((_) => null);
      return false;
    }
  }

  /// auth provider 의 raw 에러 메시지를 사용자 친화적 한국어로 변환.
  /// Trigger(`prevent_oauth_auto_link`) 차단 시 GoTrue 가 wrap 해서 보내는
  /// **정확한 시그니처** 만 매칭 — 다른 server 에러를 잘못 흡수하지 않도록 보수적으로.
  ///
  /// 차단으로 판정되고 email 이 있으면 Supabase RPC `providers_for_email` 로
  /// 실제 가입된 provider 목록을 조회해서 구체적으로 안내. RPC 실패 시 generic fallback.
  Future<AuthError> _humanizeAuthError(
    String triedProvider,
    Object e, {
    String? email,
  }) async {
    final raw = e.toString();
    final isCreateIdentityErr = raw.contains('"message":"Error creating identity"');
    final is500 = raw.contains('statusCode: 500');
    if (!(isCreateIdentityErr && is500)) {
      return AuthError.generic(triedProvider, raw);
    }
    // 차단 확정 — RPC 로 실제 provider 목록 조회.
    List<String> providers = [];
    if (email != null && email.isNotEmpty) {
      try {
        final result = await sb.Supabase.instance.client
            .rpc('providers_for_email', params: {'target_email': email});
        if (result is List) {
          providers = result.cast<String>();
        }
      } catch (rpcErr) {
        debugPrint('[supabase] providers_for_email RPC failed: $rpcErr');
      }
    }
    if (providers.isEmpty) {
      return AuthError.identityBlockedGeneric();
    }
    return AuthError.identityBlockedSpecific(providers);
  }

  String _randomNonce([int length = 32]) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._';
    final rnd = Random.secure();
    return List.generate(length, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  /// 현재 세션의 access token — 백엔드 API 호출 시 Authorization: Bearer 로.
  ///
  /// 만료된(or 곧 만료될) 토큰이면 자동으로 refreshSession() 호출. Supabase SDK
  /// 의 background auto-refresh 가 실패한 케이스(앱이 오래 백그라운드, 디바이스
  /// 시계 점프 등)에서도 안전하게 fresh 토큰을 돌려주도록 보강.
  ///
  /// 갱신 실패 처리 (audit M7): refresh token 이 무효/만료라는 *확정* 응답일 때만
  /// signOut + [AuthEventKind.refreshFailed]. 네트워크 단절·타임아웃·5xx 같은
  /// 일시적 실패는 세션을 유지하고 현재(만료됐을 수 있는) 토큰을 돌려준다 —
  /// 호출부의 401 은 다음 시도에서 회복된다.
  Future<String?> currentAccessToken() async {
    if (!_enabled) return null;
    final auth = sb.Supabase.instance.client.auth;
    var session = auth.currentSession;
    if (session == null) return null;
    // expiresAt: epoch seconds. 60초 미만 남았으면 refresh.
    final expSec = session.expiresAt;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final remaining = expSec == null ? 0 : (expSec - now);
    if (remaining <= 60) {
      try {
        debugPrint('[supabase] session expiring (remaining=${remaining}s) → refresh');
        final r = await auth.refreshSession();
        session = r.session ?? auth.currentSession;
      } catch (e, st) {
        final definitive = isDefinitiveRefreshFailure(e);
        debugPrint('[supabase] refreshSession failed (definitive=$definitive): $e');
        // ops-001: not for "no internet", and not once a refresh
        ObservabilityService.instance.report(
          'sign-in',
          e,
          st,
          tags: {'auth_stage': 'refresh', 'definitive': '$definitive'},
          hint: 'token refresh failed',
        );
        if (!definitive) {
          // 일시적 실패 — 세션 유지. stale 토큰이라도 돌려주면 서버가 401 로
          // 알려주고, 다음 호출에서 다시 refresh 를 시도한다.
          return auth.currentSession?.accessToken;
        }
        // Refresh token 자체가 만료/무효 → 복구 불가. 자동 signOut + UI 안내.
        _authEventCtl.add(AuthEvent(
          AuthEventKind.refreshFailed,
          detail: e.toString(),
        ));
        try {
          await auth.signOut();
        } catch (_) {}
        return null;
      }
    }
    return session?.accessToken;
  }

  /// refreshSession 예외가 "refresh token 무효/만료" 로 확정된 실패인지 (순수
  /// 함수 — 테스트 대상). false 면 재시도 가능한 일시 오류로 간주해 세션을
  /// 유지한다.
  static bool isDefinitiveRefreshFailure(Object e) {
    if (e is sb.AuthRetryableFetchException) return false;
    if (e is sb.AuthSessionMissingException) return true;
    if (e is sb.AuthException) {
      final status = int.tryParse(e.statusCode ?? '');
      if (status != null && status >= 500) return false;
      const definitiveCodes = {
        'refresh_token_not_found',
        'refresh_token_already_used',
        'session_not_found',
        'session_expired',
        'invalid_grant',
        'bad_jwt',
        'user_not_found',
        'user_banned',
      };
      final code = e.code?.toLowerCase();
      if (code != null && definitiveCodes.contains(code)) return true;
      final msg = e.message.toLowerCase();
      if (RegExp(r'refresh[ _]?token|invalid[ _]grant|session (not found|expired)|token (is )?expired|revoked')
          .hasMatch(msg)) {
        return true;
      }
      return status == 400 || status == 401 || status == 403;
    }
    // SocketException / TimeoutException / ClientException / 기타 → 네트워크.
    if (e is SocketException || e is TimeoutException) return false;
    return false;
  }

  Future<void> signOut() async {
    _lastSignInProvider = null;
    // GoogleSignIn 패키지가 native 단에서 별도 account 캐시를 들고 있어 Supabase 만
    // signOut 하면 다음 시도 시 화면 없이 즉시 재로그인 됨. 양쪽 모두 비워야 함.
    try {
      await GoogleSignIn().signOut();
    } catch (e) {
      debugPrint('[supabase] GoogleSignIn.signOut failed: $e');
    }
    if (!_enabled) return;
    try {
      await sb.Supabase.instance.client.auth.signOut();
    } catch (e) {
      debugPrint('[supabase] signOut failed: $e');
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _sessionCtl.close();
    await _authEventCtl.close();
  }
}
