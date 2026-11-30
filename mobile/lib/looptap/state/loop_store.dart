// LoopTap app state — the song list + persistence + auth/IAP integration.
// AuthService(Supabase) 와 IapService(humtrack_pro_*) 를 listen 해 UI 에
// 노출하는 thin facade. 키 미설정 / 스토어 미가용 시 services 가 자체적으로
// 비활성(enabled=false) 되므로 여기서는 그대로 흘려보낸다.
import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../main.dart' show engineApi;
import '../../services/auth_service.dart';
import '../../services/product_analytics.dart';
import '../../services/entitlement_cache.dart';
import '../../services/iap_service.dart';
import '../../services/observability_service.dart';
import '../models/loop_models.dart';
import '../music/soundfont_catalog.dart';
import '../music/theory.dart';
import 'loop_storage.dart';

enum ProStatus { inactive, active }

/// [LoopStore.restorePurchases] 결과 — UI 가 문구를 고른다 (audit M6).
enum RestoreOutcome { restored, alreadyActive, nothingFound, error }

/// [LoopStore.deleteAccount] 실패 사유 — UI 가 l10n 으로 해석 (audit M9/M12).
enum DeleteAccountFailure { notSignedIn, rejected, network }

/// A queued deletion must never be described as an already completed purge.
enum AccountDeletionReceipt {
  complete, pending, rejected;

  static AccountDeletionReceipt fromResponse(int status, Object? body) {
    if (status == 200 || status == 204) return complete;
    if (status == 202 && body is Map && body['status'] == 'deletion_pending') return pending;
    return rejected;
  }
}

class DeleteAccountError {
  const DeleteAccountError(this.kind, {this.code});
  final DeleteAccountFailure kind;

  /// [DeleteAccountFailure.rejected] 일 때 HTTP 상태.
  final int? code;
}

/// GET /iap/status 가 200 이 아닐 때 Sentry 로 보내는 예외 (본문 앞 200자).
class IapStatusHttpException implements Exception {
  IapStatusHttpException(this.status, Object? body) : body = _truncate(body);
  final int status;
  final String body;
  static String _truncate(Object? body) {
    final t = body?.toString() ?? '';
    return t.length <= 200 ? t : t.substring(0, 200);
  }

  @override
  String toString() => 'IapStatusHttpException($status): $body';
}

class LoopStore extends ChangeNotifier {
  final List<Song> _songs = [];
  bool _loaded = false;

  /// UI 가 그대로 사용하던 단순 user map — Supabase 세션에서 derive.
  /// 키: name, provider, email. 비로그인 시 null.
  Map<String, String>? _user;

  ProStatus _pro = ProStatus.inactive;
  DateTime? _renewsAt;
  String? _proStatus; // trial | active | cancelled | expired | null (표시용)
  String? _proProductId;
  String? _proStore; // app_store | play_store | … (구독 관리 링크용)

  // biz-001: the last ask of the server failed (offline): Pro, if any, is
  // the cached verdict's. And when the server last answered.
  bool _refreshFailed = false;
  DateTime? _checkedAt;

  /// entitlement.json 의 메모리 사본 — bootstrap 에서 로드.
  EntitlementCacheState _entitlement = EntitlementCacheState.empty;

  StreamSubscription? _authSub;
  StreamSubscription? _iapSub;

  List<Song> get songs => List.unmodifiable(_songs);
  bool get loaded => _loaded;

  /// What loading the library had to do (storage audit 2026-10-30), shown on
  /// the song list until dismissed.
  LoadIssue _loadIssue = LoadIssue.none;
  LoadIssue get loadIssue => _loadIssue;
  void dismissLoadIssue() {
    if (_loadIssue == LoadIssue.none) return;
    _loadIssue = LoadIssue.none;
    notifyListeners();
  }
  Map<String, String>? get user => _user;
  bool get isSignedIn => _user != null;
  // Debug-only Pro override so paywall-gated features (export) can be exercised
  // without a real purchase. Stripped from release builds (kDebugMode == false),
  // so store gating is unaffected in production. Opt in only for local QA:
  // --dart-define=HUMTRACK_QA_PRO=true (default false).
  static const bool _debugProOverride = bool.fromEnvironment(
    'HUMTRACK_QA_PRO',
    defaultValue: false,
  );
  bool get proActive =>
      _pro == ProStatus.active || (kDebugMode && _debugProOverride);
  DateTime? get proRenewsAt => _renewsAt;

  /// 서버 status 문자열 (trial/active/cancelled/expired) — 표시용. Pro 판정은
  /// [proActive] 만 쓴다.
  String? get proStatus => _proStatus;
  String? get proProductId => _proProductId;

  /// biz-001: where the subscription was bought, when the server said.
  String? get proStore => _proStore;

  /// biz-001: when the server last answered about this account's Pro (null:
  /// not yet in this sign-in and nothing cached).
  DateTime? get proCheckedAt => _checkedAt;

  /// biz-001: Pro is on, but only by the saved verdict: the server could not
  /// be reached the last time it was asked.
  bool get proUnverified => _refreshFailed && _pro == ProStatus.active;

  /// biz-001: for how many more days the saved verdict keeps Pro on while
  /// the server cannot be reached (null when that is not the situation).
  int? get proOfflineDaysLeft {
    if (!proUnverified) return null;
    return _entitlement.verdict?.offlineDaysLeft(
      AuthService.instance.current.userId,
      DateTime.now().toUtc(),
    );
  }

  /// biz-001: the account had Pro, the server could not be reached for more
  /// than a week, and so the app is on the free plan until it answers.
  bool get proOfflineLapsed =>
      _refreshFailed &&
      !proActive &&
      (_entitlement.verdict?.offlineLapsed(
            AuthService.instance.current.userId,
            DateTime.now().toUtc(),
          ) ??
          false);

  /// When the user HAD Pro and it lapsed: the lapse date, else null. Lets the
  /// paywall and account sheet say "your trial ended on …" instead of showing
  /// a cold paywall to someone whose trial silently expired (there are dozens
  /// of such rows in production — store webhooks never reached us).
  DateTime? get proLapsedAt {
    if (proActive) return null;
    final at = _renewsAt;
    if (at == null || !at.isBefore(DateTime.now())) return null;
    return switch (_proStatus) {
      'trial' || 'active' || 'cancelled' || 'expired' => at,
      _ => null,
    };
  }

  /// True when the lapsed entitlement was a free trial (vs a paid period).
  bool get proLapsedWasTrial => _proStatus == 'trial';
  bool get authEnabled => AuthService.instance.enabled;
  bool get iapEnabled => IapService.instance.enabled;
  AuthError? get lastAuthError => AuthService.instance.lastError;

  Future<void> bootstrap() async {
    // IAP verify dio 주입 + Bearer 인터셉터는 main_looptap.dart 가 init() 이전에
    // 이미 처리. 여기서는 song / auth / iap 상태만 hydrate.
    await LoopStorage.ensureDirs(); // warm Documents cache for vocal basename resolution
    // Runtime soundfont catalog: warm the cached manifest (instant, offline-ok)
    // then refresh from the backend in the background.
    await SoundfontCatalog.instance.warm();
    unawaited(SoundfontCatalog.instance.refresh());
    final loaded = await LoopStorage.load();
    _loadIssue = LoopStorage.lastIssue;
    // Seed the demos exactly once per install (C30): an empty library after
    // the user deleted everything stays empty. NEVER seed + persist over an
    // unreadable songs.json (C1) — that would overwrite the user's data with
    // demos and let the next sweep delete every vocal take.
    final seededBefore = await LoopStorage.seeded();
    final seedNow = loaded.isEmpty && !LoopStorage.loadFailed && !seededBefore;
    _songs
      ..clear()
      ..addAll(seedNow ? _seed() : loaded);
    _songs.sort(
      (a, b) =>
          (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
    );
    _loaded = true;
    if (seedNow) {
      try {
        await _persist();
        await LoopStorage.markSeeded();
      } catch (e) {
        debugPrint('[looptap] could not save demo songs: $e');
      }
    } else if (!seededBefore && loaded.isNotEmpty) {
      // pre-marker install that already has songs — record it so a later
      // delete-all doesn't bring the demos back.
      await LoopStorage.markSeeded();
    }

    // 마지막 서버 판정 캐시 (오프라인/장애 시 폴백, M3). 세션 listener 보다
    // 먼저 읽어야 _onSession 이 즉시 폴백을 적용할 수 있다.
    _entitlement = await EntitlementCache.load();

    // Supabase 세션 listener — 부트 시점에 cached session 이 있으면 즉시 발행됨.
    _authSub = AuthService.instance.onSession.listen(_onSession);
    final cur = AuthService.instance.current;
    if (cur.isSignedIn) _onSession(cur);

    // IAP 결제 결과 → proActive 갱신.
    _iapSub = IapService.instance.onPurchaseResult.listen(_onPurchase);

    notifyListeners();
  }

  // ── auth ────────────────────────────────────────────────────────────
  bool _restoredOnSignIn = false;
  void _onSession(AuthSession s) {
    if (s.isSignedIn) {
      final email = s.email ?? '';
      final name =
          email.isNotEmpty ? email.split('@').first : (s.provider ?? 'User');
      _user = {
        'name': name,
        'provider': _providerLabel(s.provider),
        'email': email,
      };
      final uid = s.userId!;
      final now = DateTime.now().toUtc();
      // 1) 캐시된 판정을 즉시 적용 — 서버 응답 전/오프라인에도 유료 사용자가
      //    paywall 을 보지 않도록 (같은 유저 + 만료 유예 내에서만).
      final cached = _entitlement.verdict;
      if (cached != null && cached.isUsable(uid, now)) {
        _applyVerdict(cached, notify: false);
      }
      if (cached != null && cached.userId == uid) _checkedAt = cached.checkedAt;
      // 2) 로그인 직후 1회 restore — IapService 가 토큰 없을 때 큐에 남겨둔
      //    영수증을 재배달받아 verify 한다. /iap/verify 는 서버 throttle 이
      //    있으므로 유저당 24h 에 한 번만 (캐시 판정이 만료됐으면 즉시).
      if (!_restoredOnSignIn && IapService.instance.enabled) {
        _restoredOnSignIn = true;
        if (_entitlement.restoreDue(uid, now)) {
          _markRestore(uid, now);
          unawaited(IapService.instance.restore());
        } else {
          debugPrint(
            '[loopstore] startup restore throttled (last ${_entitlement.lastRestoreAt})',
          );
        }
      }
      // 3) 서버 판정 — 리뷰 계정처럼 IAP 영수증 없이 부여된 Pro 도 이 경로.
      unawaited(refreshSubscription());
    } else {
      _user = null;
      _clearPro();
      _restoredOnSignIn = false;
      _entitlement = EntitlementCacheState.empty;
      unawaited(EntitlementCache.clear());
    }
    notifyListeners();
  }

  void _clearPro() {
    _pro = ProStatus.inactive;
    _renewsAt = null;
    _proStatus = null;
    _proProductId = null;
    _proStore = null;
    _refreshFailed = false;
    _checkedAt = null;
  }

  /// 서버/캐시 판정을 상태에 반영. 변화가 있을 때만 notify.
  void _applyVerdict(EntitlementVerdict v, {bool notify = true}) {
    final next = v.pro ? ProStatus.active : ProStatus.inactive;
    final changed =
        _pro != next ||
        _renewsAt != v.expiresAt ||
        _proStatus != v.status ||
        _proProductId != v.productId ||
        _proStore != v.store;
    _pro = next;
    _renewsAt = v.expiresAt;
    _proStatus = v.status;
    _proProductId = v.productId;
    _proStore = v.store;
    ProductAnalytics.instance.setPlan(v.pro);
    if (changed && notify) notifyListeners();
  }

  void _markRestore(String uid, DateTime now) {
    _entitlement = _entitlement.copyWith(
      lastRestoreAt: now,
      lastRestoreUserId: uid,
    );
    unawaited(EntitlementCache.save(_entitlement));
  }

  String _providerLabel(String? p) {
    switch (p) {
      case 'apple':
        return 'Apple';
      case 'google':
        return 'Google';
      case 'email':
        return 'Email';
      default:
        return p ?? '';
    }
  }

  /// provider: 'apple' | 'google'. 성공 시 onSession listener 가 _user 갱신.
  /// 반환값은 호출 자체가 시작/완료됐는지 — 실패 시 [lastAuthError] 확인.
  Future<bool> signInWith(String provider) {
    return AuthService.instance.signInWith(provider);
  }

  /// Email + password 로그인 — review-only.
  Future<bool> signInWithEmail(String email, String password) {
    return AuthService.instance.signInWithEmail(email, password);
  }

  Future<void> signOut() async {
    await AuthService.instance.signOut();
    // 사용자 전환 — 리플레이 세션 분리 + 로컬 권한 캐시 폐기.
    ProductAnalytics.instance.reset();
    _entitlement = EntitlementCacheState.empty;
    await EntitlementCache.clear();
    // listener 가 _user=null 로 처리하지만, auth 비활성 환경(_enabled=false) 에서는
    // listener 가 발화하지 않으므로 여기서도 보강.
    if (!AuthService.instance.enabled && _user != null) {
      _user = null;
      _clearPro();
      notifyListeners();
    }
  }

  /// 회원 탈퇴 — backend DELETE /account → Supabase user + 관련 row 삭제 → 로컬
  /// signOut. 실패 시 사유 반환 (문구는 UI 가 l10n 으로).
  bool _accountDeletionPending = false;
  bool get accountDeletionPending => _accountDeletionPending;

  Future<DeleteAccountError?> deleteAccount() async {
    _accountDeletionPending = false;
    if (!AuthService.instance.enabled || _user == null) {
      return const DeleteAccountError(DeleteAccountFailure.notSignedIn);
    }
    try {
      // 전역 engineApi 의 dio 에 Bearer 인터셉터가 자동 부착됨.
      final dio = engineApi.dio;
      final res = await dio.delete<dynamic>(
        '/account',
        options: Options(validateStatus: (_) => true,
          headers: {'X-Account-Deletion-Receipt': 'pending-v1'}),
      );
      final code = res.statusCode ?? 0;
      final receipt = AccountDeletionReceipt.fromResponse(code, res.data);
      if (receipt == AccountDeletionReceipt.rejected) {
        ObservabilityService.instance.captureException(
          StateError('account delete rejected ($code)'),
          StackTrace.current,
          tags: {'http_status': '$code'},
          hint: 'deleteAccount rejected',
        );
        return DeleteAccountError(DeleteAccountFailure.rejected, code: code);
      }
      _accountDeletionPending = receipt == AccountDeletionReceipt.pending;
      await signOut();
      return null;
    } catch (e, st) {
      ObservabilityService.instance.captureException(
        e,
        st,
        hint: 'deleteAccount failed',
      );
      return const DeleteAccountError(DeleteAccountFailure.network);
    }
  }

  // ── IAP ─────────────────────────────────────────────────────────────
  void _onPurchase(IapResult r) {
    if (!r.ok) {
      notifyListeners();
      return;
    }
    // 서버 verify 가 pro=true 를 돌려줬다 (IapService 가 이미 판정). 즉시 반영
    // + 캐시, 그리고 /iap/status 로 정본 status/expires_at 동기화.
    final uid = AuthService.instance.current.userId;
    final isYearly = r.productId == kProductYearly;
    final renews =
        r.renewsAt ?? DateTime.now().add(Duration(days: isYearly ? 365 : 30));
    final v = EntitlementVerdict(
      userId: uid ?? '',
      pro: true,
      status: 'active',
      productId: r.productId,
      expiresAt: renews,
      checkedAt: DateTime.now().toUtc(),
    );
    _applyVerdict(v, notify: false);
    if (uid != null) {
      _entitlement = _entitlement.copyWith(verdict: v);
      unawaited(EntitlementCache.save(_entitlement));
    }
    notifyListeners();
    unawaited(refreshSubscription());
  }

  Future<void> loadProducts() => IapService.instance.loadProducts();

  /// null = 스토어 시트가 떴음 (결과는 IapService.onPurchaseResult).
  /// [onAlreadyOwned]: Android 에서 이미 다른 Pro 구독이 자동 갱신 중이라
  /// 새 결제 대신 그 영수증을 검증할 때, 결과가 올 상품 id 로 호출된다.
  Future<IapError?> buyMonthly({void Function(String)? onAlreadyOwned}) =>
      IapService.instance.buy(kProductMonthly, onAlreadyOwned: onAlreadyOwned);
  Future<IapError?> buyYearly({void Function(String)? onAlreadyOwned}) =>
      IapService.instance.buy(kProductYearly, onAlreadyOwned: onAlreadyOwned);

  /// 구매 복원 (audit M6): 스토어 restore 를 요청하고 **첫 결과**(onPurchaseResult)
  /// 또는 pro 가 켜지는 상태 변화를 [timeout] 까지 기다린 뒤 /iap/status 로
  /// 정본을 다시 읽어 결과를 판정한다. 영수증이 없으면 스토어가 아무 것도
  /// 보내지 않으므로 timeout 이 곧 "복원할 것 없음".
  Future<RestoreOutcome> restorePurchases({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final wasActive = proActive;
    final uid = AuthService.instance.current.userId;
    if (!IapService.instance.enabled) {
      // 스토어 없이도 서버에 직접 부여된 Pro 는 잡힌다.
      final ok = await refreshSubscription();
      return _restoreOutcome(wasActive, null, refreshed: ok);
    }
    final first = Completer<IapResult?>();
    late final StreamSubscription<IapResult> sub;
    sub = IapService.instance.onPurchaseResult.listen((r) {
      if (r.error == IapError.pending) return; // 중간 상태 — 계속 대기.
      if (!first.isCompleted) first.complete(r);
    });
    void onFlip() {
      if (proActive && !wasActive && !first.isCompleted) first.complete(null);
    }

    addListener(onFlip);
    IapResult? result;
    var launched = false;
    try {
      if (uid != null) _markRestore(uid, DateTime.now().toUtc());
      launched = await IapService.instance.restore();
      if (launched) {
        try {
          result = await first.future.timeout(timeout);
        } on TimeoutException {
          result = null;
        }
      }
    } finally {
      await sub.cancel();
      removeListener(onFlip);
    }
    if (!launched) {
      ProductAnalytics.instance.track(
        ProductEvent.purchaseFailed,
        properties: const {
          'feature': 'restore',
          'error_code': 'store_unavailable',
        },
      );
      return RestoreOutcome.error; // IapService.restore 가 이미 Sentry 보고.
    }
    final refreshed = await refreshSubscription();
    final outcome = _restoreOutcome(wasActive, result, refreshed: refreshed);
    if (outcome == RestoreOutcome.nothingFound) {
      ObservabilityService.instance.breadcrumb(
        'restore empty',
        category: 'iap',
        data: {'had_result': result != null, 'error': result?.error?.name},
      );
    } else if (outcome == RestoreOutcome.error) {
      ProductAnalytics.instance.track(
        ProductEvent.purchaseFailed,
        properties: const {
          'feature': 'restore',
          'error_code': 'restore_failed',
        },
      );
      ObservabilityService.instance.captureException(
        StateError(
          'restore failed: ${result?.error?.name ?? 'status refresh failed'}',
        ),
        StackTrace.current,
        tags: {'iap_error': result?.error?.name ?? 'none'},
        hint: 'iap restore failed',
      );
    }
    return outcome;
  }

  RestoreOutcome _restoreOutcome(
    bool wasActive,
    IapResult? result, {
    bool refreshed = true,
  }) {
    if (proActive && !wasActive) return RestoreOutcome.restored;
    if (proActive) return RestoreOutcome.alreadyActive;
    final err = result?.error;
    if (err != null && err != IapError.canceled) return RestoreOutcome.error;
    if (!refreshed && result == null) return RestoreOutcome.error;
    return RestoreOutcome.nothingFound;
  }

  /// GET /iap/status — 서버의 권한 판정(`pro`)이 유일한 정본 (audit M2).
  /// 성공하면 캐시 갱신(pro:true) / 폐기(pro:false). 실패(오프라인·5xx·401)
  /// 하면 같은 유저의 유효한 캐시로 폴백하고 false 반환.
  Future<bool> refreshSubscription() async {
    if (!AuthService.instance.enabled) return false;
    final uid = AuthService.instance.current.userId;
    if (uid == null) return false;
    int? httpStatus;
    try {
      final r = await engineApi.dio.get<Map<String, dynamic>>(
        '/iap/status',
        options: Options(
          validateStatus: (_) => true,
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      httpStatus = r.statusCode;
      final data = r.data;
      if (httpStatus != 200 || data == null) {
        throw IapStatusHttpException(httpStatus ?? 0, r.data);
      }
      // 응답이 오는 사이 로그아웃됐으면 무시.
      if (AuthService.instance.current.userId != uid) return false;
      final v = EntitlementVerdict.fromServer(
        data,
        userId: uid,
        now: DateTime.now().toUtc(),
      );
      _refreshFailed = false;
      _checkedAt = v.checkedAt;
      _applyVerdict(v, notify: false);
      _entitlement =
          v.pro
              ? _entitlement.copyWith(verdict: v)
              : _entitlement.copyWith(
                clearVerdict: true,
              ); // 확정 pro:false → 캐시 폐기
      unawaited(EntitlementCache.save(_entitlement));
      // always: the time of the check is on the account window, and the
      // offline note goes
      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('[loopstore] refreshSubscription failed: $e');
      // ops-001: not for "no internet", and not once a refresh
      ObservabilityService.instance.report(
        'subscription',
        e,
        st,
        tags: {'endpoint': '/iap/status', 'http_status': '${httpStatus ?? 0}'},
        hint: 'iap status failed',
      );
      final cached = _entitlement.verdict;
      if (cached != null && cached.isUsable(uid, DateTime.now().toUtc())) {
        _applyVerdict(cached, notify: false);
      } else if (_pro == ProStatus.active && cached != null && cached.userId == uid) {
        // biz-001: the saved verdict has run out while the app was open (a
        // week without the server): Pro goes, and the song list says why
        _pro = ProStatus.inactive;
      }
      _refreshFailed = true;
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _iapSub?.cancel();
    super.dispose();
  }

  // ── songs ──────────────────────────────────────────────────────────
  Future<void> _persist() => LoopStorage.save(_songs);

  Future<void> _songChanges = Future<void>.value();

  Future<void> _changeSongs(Future<void> Function() change) {
    final result = _songChanges.then((_) => change());
    _songChanges = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }

  Future<void> _commitSongs(List<Song> next) async {
    next.sort(
      (a, b) =>
          (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
    );
    await LoopStorage.save(next);
    // Publish only a successfully saved library. Failed deletes/renames must
    // leave both the UI and the cleanup reference set intact.
    _songs
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  Song createNew() {
    final s = Song(
      id: 'lt${DateTime.now().millisecondsSinceEpoch}',
      title: nextUntitledTitle(_songs.map((s) => s.title)),
      updatedAt: DateTime.now(),
    );
    return s;
  }

  /// ui-006 D: a new song with no tracks at all ("start with an empty
  /// editor"). Every base track is taken away in its one section, the way a
  /// deleted base track is; adding a track of a kind brings that one back.
  Song createBlank() {
    final s = createNew();
    return Song(
      id: s.id,
      title: s.title,
      updatedAt: s.updatedAt,
      sections: [
        Section(
          id: 'A',
          name: 'A',
          removedBaseTracks: {for (final t in kTracks) t.id},
        ),
      ],
    );
  }

  /// ui-006 B: the new song of "start with a hum". Only the melody track is
  /// there; the other base tracks are taken away like in [createBlank].
  Song createHumStart() {
    final s = createNew();
    return Song(
      id: s.id,
      title: s.title,
      updatedAt: s.updatedAt,
      sections: [
        Section(
          id: 'A',
          name: 'A',
          removedBaseTracks: {
            for (final t in kTracks)
              if (t.id != 'melody') t.id,
          },
        ),
      ],
    );
  }

  /// "Untitled loop N" with the next free N (2026-11-02: new songs used to
  /// all be "Untitled loop" and couldn't be told apart).
  static String nextUntitledTitle(Iterable<String> titles) {
    var max = 0;
    for (final t in titles) {
      final m = kUntitledTitle.firstMatch(t.trim());
      if (m == null) continue;
      max = math.max(max, int.tryParse(m.group(1) ?? '') ?? 0);
    }
    return 'Untitled loop ${max + 1}';
  }

  /// The default title of a new song, with or without its number.
  static final kUntitledTitle = RegExp(r'^Untitled loop(?: (\d+))?$');

  Future<void> upsert(Song song) {
    final snapshot = Song.fromJson(song.toJson())..updatedAt = DateTime.now();
    return _changeSongs(() async {
      final next = List<Song>.of(_songs);
      final i = next.indexWhere((s) => s.id == snapshot.id);
      if (i >= 0) {
        next[i] = snapshot;
      } else {
        next.insert(0, snapshot);
      }
      await _commitSongs(next);
    });
  }

  Future<void> delete(String id) => _changeSongs(() async {
    await _commitSongs(_songs.where((s) => s.id != id).toList());
    // reference-based sweep (NOT prefix delete): a duplicated song shares the
    // source song's vocal files, so only drop files nothing references.
    await LoopStorage.sweepVocals(_songs);
  });

  /// Drop vocal files no song references anymore. Call when an editor session
  /// ends (its undo stack — the last holder of stale paths — is gone).
  Future<void> sweepVocals() =>
      _changeSongs(() => LoopStorage.sweepVocals(_songs));

  /// Add [song] (a new id) together with the audio files [write] puts in
  /// place, as one library change: no vocal sweep can run between the files
  /// landing and the library referencing them. If writing or saving fails,
  /// [undo] removes what was written and the error is rethrown (storage
  /// audit 2026-10-30: project backup import).
  Future<void> addWithFiles(
    Song song, {
    required Future<void> Function() write,
    required Future<void> Function() undo,
  }) {
    final snapshot = Song.fromJson(song.toJson())..updatedAt = DateTime.now();
    return _changeSongs(() async {
      if (_songs.any((s) => s.id == snapshot.id)) {
        throw StateError('song ${snapshot.id} already exists');
      }
      try {
        await write();
        await _commitSongs([snapshot, ..._songs]);
      } catch (_) {
        await undo();
        rethrow;
      }
    });
  }

  /// 새 ID 로 deep-copy + " (copy)" suffix. 새 노래는 grid 맨 앞으로.
  /// JSON 왕복으로 복제 — 필드를 하나씩 옮기면 generationLocks 처럼 새로
  /// 추가된 필드가 조용히 빠진다. jsonEncode 를 거쳐 공유 참조도 남지 않는다.
  Future<Song> duplicate(Song src) async {
    final dup =
        Song.fromJson(
            (jsonDecode(jsonEncode(src.toJson())) as Map)
                .cast<String, dynamic>(),
          )
          ..id = 'lt${DateTime.now().millisecondsSinceEpoch}'
          ..title = '${src.title} (copy)'
          ..updatedAt = DateTime.now();
    await upsert(dup);
    return dup;
  }

  /// 제목만 변경. id 는 보존.
  Future<void> rename(String id, String newTitle) => _changeSongs(() async {
    final i = _songs.indexWhere((s) => s.id == id);
    if (i < 0) return;
    final next = List<Song>.of(_songs);
    next[i] =
        Song.fromJson(_songs[i].toJson())
          ..title = newTitle.trim().isEmpty ? 'Untitled loop' : newTitle.trim()
          ..updatedAt = DateTime.now();
    await _commitSongs(next);
  });

  // ── 3 demo songs (parallels index.html seeds) ─────────────────────
  List<Song> _seed() {
    Section drumSection(String id, String name, {int bars = 2}) {
      final steps = stepsForBars(bars);
      final drums = <DrumNote>[];
      for (var s = 0; s < steps; s++) {
        if (s % 8 == 0) drums.add(DrumNote(kind: 'kick', step: s));
        if (s % 8 == 4) drums.add(DrumNote(kind: 'snare', step: s));
        if (s % 2 == 0) drums.add(DrumNote(kind: 'hihat', step: s));
      }
      final sec = Section(id: id, name: name, bars: bars);
      sec.tracks['drums'] = TrackData(drums: drums);
      return sec;
    }

    Song demo(
      String id,
      String title,
      String key,
      String scale,
      int bpm,
      int bars,
    ) {
      final song = Song(
        id: id,
        title: title,
        key: key,
        scale: scale,
        bpm: bpm,
        bars: bars,
        sections: [drumSection('A', 'A', bars: bars)],
        updatedAt: DateTime.now(),
      );
      final ladder = buildLadder(key, scale, 4, 8);
      final mel = <PitchNote>[];
      for (var i = 0; i < 4; i++) {
        final r = ladder[(i * 2) % ladder.length];
        mel.add(PitchNote(midi: r.midi, freq: r.freq, step: i * 4, dur: 2));
      }
      song.sections.first.tracks['melody'] = TrackData(notes: mel);
      return song;
    }

    return [
      demo('seed1', 'Midnight Tap', 'A', 'minor', 92, 2),
      demo('seed2', 'Sunrise Penta', 'C', 'pentatonic', 104, 2),
      demo('seed3', 'Dorian Drift', 'D', 'dorian', 88, 4),
    ];
  }
}
