// LoopTap — Pro paywall sheet. humtrack_pro_monthly_v2 / yearly 구독을 띄움.
// 가격은 IapPricing 헬퍼가 스토어 ProductDetails 우선, 폴백 KRW 상수.
//
// 결제 결과 처리 (audit M5/M6):
//   - canceled          → 조용히 버튼만 복구.
//   - pending           → "승인 대기" 표시, 타임아웃 없이 최종 결과를 기다림.
//   - verifyFailed 등   → "결제 확인됨 — 활성화 중, 안 보이면 구매 복원" 안내.
//   - 타임아웃          → 스토어 시트가 열려 있는 동안은 재지 않는다. 스토어
//                         결과가 도착해 서버 verify 가 시작되면
//                         (IapService.onVerifyStarted) 그때부터 verify 최악
//                         소요 시간만큼 기다리고, 넘으면 verifyFailed 문구.
//   - restore           → LoopStore.restorePurchases() 의 결과(enum)로 문구 결정.
// 모든 사용자 문구는 L10n (pay*) — audit M12.
import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../services/product_analytics.dart';
import '../../../services/iap_pricing.dart';
import '../../../services/iap_service.dart';
import '../../../screens/legal_doc_screen.dart';
import '../../app.dart' show rootMessengerKey;
import '../../state/cloud_auto_backup.dart' show cloudBackupBuilt;
import '../../state/loop_store.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'account_sheet.dart';
import '../store_qr.dart';
import '../store_qr_data.dart';
import 'lt_modal.dart';
import 'phone_sheet.dart';
import '../../layout_mode.dart';

/// Free-plan song quota shown in the benefits line. Keep in sync with
/// `kFreeSongQuota` in screens/songs_screen.dart (not imported to avoid a
/// screen → sheet → screen import cycle).
const int _kFreeSongQuota = 4;

/// Paywall 진입점 — 어떤 기능 시도가 Pro 게이트에 막혀 시트가 떴는지.
/// 상단 contextual banner 의 문구가 이걸로 결정됨. 사용자가 "왜 결제 화면이
/// 떴는지" 즉시 인지하게 해주는 게 목적.
enum PaywallTrigger {
  /// 트랙 export 시도 (MIDI/오디오 내보내기).
  export,

  /// 무료 플랜 곡 개수 한도 도달.
  songQuota,

  /// 일반 업그레이드 진입 (계정/설정에서 직접 진입). 별도 banner 표시 없음.
  upgrade;

  /// banner 에 표시할 한 줄 — null 이면 banner 미노출.
  String? hint(L10n l) => switch (this) {
    PaywallTrigger.export => l.looptapPaywallTriggerExport,
    PaywallTrigger.songQuota => l.looptapPaywallTriggerSongQuota,
    PaywallTrigger.upgrade => null,
  };
}

Future<void> showPaywallSheet(
  BuildContext context, {
  PaywallTrigger trigger = PaywallTrigger.upgrade,
}) {
  // biz-001 (WO-09): Windows has no store, and gets its own window (the
  // benefits, "subscribe in the phone app" with the two store codes, "I
  // already subscribed · sign in"); the store platforms and the
  // direct-download Mac build keep theirs
  if (usesWebCheckout(defaultTargetPlatform)) {
    return showLtModal(context, width: 640, child: _WebPaywall(trigger: trigger));
  }
  // ui-025 C: on a phone the window is the landscape frame, in two columns
  // (ui-029 F: a tablet's too)
  if (LayoutMode.touch && hasStorePurchases(defaultTargetPlatform)) {
    return showPhoneSheet<void>(
      context,
      label: 'paywall',
      builder: (_) => _PaywallSheet(trigger: trigger, phone: true),
    );
  }
  return showLtModal(
    context,
    width: 440,
    child: _PaywallSheet(trigger: trigger),
  );
}

/// ui-025 C: one benefit of the phone's subscription window.
Widget _phoneBenefit(String key, IconData icon, String title, String sub) => Padding(
  key: ValueKey(key),
  padding: const EdgeInsets.only(bottom: 12),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(padding: const EdgeInsets.only(top: 1), child: Ms(icon, size: 18, color: LT.lime)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: LTType.inter(size: 13.5, weight: FontWeight.w800, color: LT.t1)),
            const SizedBox(height: 2),
            Text(sub, style: LTType.inter(size: 12, color: LT.t2, height: 1.35)),
          ],
        ),
      ),
    ],
  ),
);

/// biz-001 A.1 + E: the subscription window of the channel without a store
/// (Windows). Three benefits; "subscribe in the phone app": three steps, the
/// prices, and a QR code for each store's page of the phone app; the one
/// button "I already subscribed on my phone · sign in"; the terms. No store
/// here: no "restore purchases", no "the store is unavailable".
///
/// Nothing is sold on the PC (the owner's decision, 2026-12-01: people who
/// subscribe in the phone app use the PC program with the same account). A
/// web checkout, if it ever comes, is biz-001 B.
class _WebPaywall extends StatefulWidget {
  const _WebPaywall({required this.trigger});
  final PaywallTrigger trigger;

  @override
  State<_WebPaywall> createState() => _WebPaywallState();
}

class _WebPaywallState extends State<_WebPaywall> {
  bool _busy = false;
  bool _closing = false;
  String _closeOutcome = 'dismissed';

  /// What the last check has to say, under the button.
  String? _note;

  @override
  void initState() {
    super.initState();
    ProductAnalytics.instance.track(
      ProductEvent.paywallViewed,
      properties: {
        'feature': 'subscription',
        'entry_source': widget.trigger.name,
        'trigger': widget.trigger.name,
      },
    );
  }

  @override
  void dispose() {
    ProductAnalytics.instance.track(
      ProductEvent.paywallClosed,
      properties: {
        'feature': 'subscription',
        'entry_source': widget.trigger.name,
        'outcome': _busy ? 'in_progress' : _closeOutcome,
      },
    );
    super.dispose();
  }

  void _toast(String msg) {
    rootMessengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: LT.surface2,
          content: Text(msg, style: LTType.inter(size: 13, color: LT.t1)),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  /// Signed in (asking for it when not) and the server asked about this
  /// account's Pro: true = it answered. Closes the window when it is Pro.
  Future<bool?> _signInAndCheck(LoopStore store) async {
    final l = L10n.of(context);
    if (!store.isSignedIn) {
      await showAccountSheet(context, forSubscribe: true);
      if (!mounted || !store.isSignedIn) return null; // closed without signing in
    }
    final ok = await store.refreshSubscription();
    if (!mounted) return null;
    if (store.proActive) {
      _closeOutcome = 'restored';
      _toast(l.payNowPro);
      _close();
      return null;
    }
    return ok;
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).maybePop();
  }

  Future<void> _run(Future<void> Function() body) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await body();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "I already subscribed on my phone · sign in" / "check again".
  Future<void> _haveSub(LoopStore store) => _run(() async {
    final l = L10n.of(context);
    final answered = await _signInAndCheck(store);
    if (answered == null || !mounted) return;
    setState(() => _note = answered ? l.payNoSub : l.payCheckFailed);
  });

  Widget _benefit(String key, IconData icon, String title, String sub) => Padding(
    key: ValueKey(key),
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Ms(icon, size: 18, color: LT.lime),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
              const SizedBox(height: 2),
              Text(sub, style: LTType.inter(size: 12, color: LT.t2, height: 1.35)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _step(String number, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: LT.lime.withValues(alpha: .7)),
          ),
          child: Text(number, style: LTType.inter(size: 10.5, weight: FontWeight.w800, color: LT.lime)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: LTType.inter(size: 12, color: LT.t1, height: 1.4)),
        ),
      ],
    ),
  );

  Widget _link(String key, String text, VoidCallback? onTap) => TextButton(
    key: ValueKey(key),
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: LT.t2,
      minimumSize: const Size(0, 32),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: LTType.inter(size: 12, weight: FontWeight.w600),
    ),
    child: Text(text),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LoopStore>();
    final l = L10n.of(context);
    // became Pro while this was open (checked here, or on another device)
    if (store.proActive && !_closing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
    final hint = widget.trigger.hint(l);
    return Column(
      key: const ValueKey('paywall-web'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Ms(LtIcons.workspacePremium, size: 24, color: LT.lime),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.payTitlePro,
                key: const ValueKey('paywall-title'),
                style: LTType.inter(size: 19, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
            IconBtn(
              key: const ValueKey('paywall-close'),
              icon: LtIcons.close,
              size: 30,
              tooltip: l.close,
              onTap: _close,
            ),
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('paywall-hint'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: LT.lime.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: LT.lime.withValues(alpha: 0.35)),
            ),
            child: Text(
              hint,
              style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t1, height: 1.4),
            ),
          ),
        ],
        if (store.proLapsedAt != null) ...[
          const SizedBox(height: 10),
          Text(
            store.proLapsedWasTrial
                ? l.payLapsedTrial(_fmtDate(context, store.proLapsedAt!))
                : l.payLapsedSub(_fmtDate(context, store.proLapsedAt!)),
            key: const ValueKey('paywall-lapsed'),
            style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t1, height: 1.4),
          ),
        ],
        const SizedBox(height: 16),
        _benefit(
          'paywall-benefit-songs',
          LtIcons.musicNote,
          l.payBenefitSongs,
          l.payBenefitSongsSub(_kFreeSongQuota),
        ),
        _benefit('paywall-benefit-export', LtIcons.iosShare, l.payBenefitExport, l.payBenefitExportSub),
        // (2026-12-01) only in a build that has the cloud, and in words that
        // say what it does: songs are kept there and fetched, not kept in step
        if (cloudBackupBuilt) _benefit('paywall-benefit-cloud', LtIcons.cloudDone, l.payBenefitCloud, l.payBenefitCloudSub),
        const SizedBox(height: 6),
        // biz-001 E: the way to a subscription from the PC is the phone app
        Container(
          key: const ValueKey('paywall-phone'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: LT.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.payPhoneTitle,
                      key: const ValueKey('paywall-phone-title'),
                      style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1),
                    ),
                    const SizedBox(height: 10),
                    _step('1', l.payPhoneStep1),
                    _step('2', l.payPhoneStep2),
                    _step('3', l.payPhoneStep3),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              StoreQrTile(
                key: const ValueKey('paywall-qr-ios'),
                rows: kAppStoreQr,
                label: l.payQrIphone,
                semanticLabel: l.payQrLabel(l.payQrIphone),
                tooltip: l.payQrOpenTip,
                onOpen: () => AccountHost.openUrl(Uri.parse(kAppStoreUrl)),
              ),
              const SizedBox(width: 10),
              StoreQrTile(
                key: const ValueKey('paywall-qr-android'),
                rows: kPlayStoreQr,
                label: l.payQrAndroid,
                semanticLabel: l.payQrLabel(l.payQrAndroid),
                tooltip: l.payQrOpenTip,
                onOpen: () => AccountHost.openUrl(Uri.parse(kPlayStoreUrl)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.payPhonePrices(IapPricing.yearlyLabel(), IapPricing.monthlyLabel()),
          key: const ValueKey('paywall-prices'),
          style: LTType.inter(size: 11.5, color: LT.t2, height: 1.4),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const ValueKey('paywall-have-sub'),
          onPressed: _busy ? null : () => _haveSub(store),
          style: FilledButton.styleFrom(
            backgroundColor: LT.lime,
            foregroundColor: LT.bg,
            disabledBackgroundColor: LT.lime.withValues(alpha: .55),
            minimumSize: const Size(0, 48),
            shape: const StadiumBorder(),
            textStyle: LTType.inter(size: 15, weight: FontWeight.w800),
          ),
          child:
              _busy
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: LT.bg),
                  )
                  : Text(store.isSignedIn ? l.payCheckAgain : l.payHaveSub),
        ),
        if (_note != null) ...[
          const SizedBox(height: 10),
          Text(
            _note!,
            key: const ValueKey('paywall-check-note'),
            style: LTType.inter(size: 12, color: LT.t1, height: 1.45),
          ),
        ],
        const SizedBox(height: 8),
        // with long words the links wrap instead of running out
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _link('paywall-terms', l.termsTitle, () => LegalDocScreen.open(context, LegalDoc.terms)),
            Text(' · ', style: LTType.inter(size: 12, color: LT.t3)),
            _link('paywall-refund', l.refundScreenTitle, () => LegalDocScreen.open(context, LegalDoc.refund)),
          ],
        ),
      ],
    );
  }
}

/// 사용자에게 보여줄 결제 실패 문구 — null 이면 조용히 (취소). 순수 매핑이라
/// 테스트 가능.
String? paywallMessageFor(L10n l, IapError? e, {required bool storeEnabled}) {
  switch (e) {
    case null:
    case IapError.canceled:
      return null;
    case IapError.pending:
    case IapError.paymentPending:
      return l.payPendingApproval;
    case IapError.verifyFailed:
    case IapError.network:
    case IapError.throttled:
      return l.payVerifyFailed;
    case IapError.notSignedIn:
      return l.paySignInRequired;
    case IapError.storeError:
      return storeEnabled ? l.payPurchaseFailed : l.payStoreUnavailableDevice;
  }
}

/// 복원 결과 문구.
String restoreMessageFor(L10n l, RestoreOutcome o) => switch (o) {
  RestoreOutcome.restored => l.payRestoreDone,
  RestoreOutcome.alreadyActive => l.payRestoreAlready,
  RestoreOutcome.nothingFound => l.payRestoreEmpty,
  RestoreOutcome.error => l.payRestoreError,
};

class _PaywallSheet extends StatefulWidget {
  const _PaywallSheet({required this.trigger, this.phone = false});

  final PaywallTrigger trigger;

  /// ui-025 C: drawn in the phone's landscape frame (two columns).
  final bool phone;

  @override
  State<_PaywallSheet> createState() => _PaywallSheetState();
}

String _fmtDate(BuildContext context, DateTime d) => DateFormat.yMMMd(
  Localizations.localeOf(context).toString(),
).format(d.toLocal());

class _PaywallSheetState extends State<_PaywallSheet> {
  bool _busy = false;
  String _closeOutcome = 'dismissed';

  /// 스토어가 "승인 대기"(Ask to Buy 등) 를 알려온 상태 — 타임아웃 없이 대기.
  bool _pending = false;
  String _selected = kProductYearly;

  StreamSubscription<IapResult>? _sub;
  StreamSubscription<String>? _verifySub;
  Timer? _verifyTimer;
  Timer? _storeSafetyTimer;
  Completer<IapResult>? _purchase;

  /// 스토어 시트에서 아무 결과도 오지 않을 때의 안전장치 (pending 이면 무시).
  /// 사용자가 스토어 시트에 머무는 시간은 정상이므로 넉넉하게.
  static const Duration _storeSafetyTimeout = Duration(minutes: 10);

  @override
  void initState() {
    super.initState();
    ProductAnalytics.instance.track(
      ProductEvent.paywallViewed,
      properties: {
        'feature': 'subscription',
        'entry_source': widget.trigger.name,
        'trigger': widget.trigger.name,
      },
    );
    // 시트 진입 시점에 ProductDetails 로드 — 라벨이 KRW 폴백 → 스토어 가격으로 갱신.
    final store = context.read<LoopStore>();
    store.loadProducts().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ProductAnalytics.instance.track(
      ProductEvent.paywallClosed,
      properties: {
        'feature': 'subscription',
        'entry_source': widget.trigger.name,
        'outcome':
            _pending
                ? 'pending'
                : _busy
                ? 'in_progress'
                : _closeOutcome,
      },
    );
    _sub?.cancel();
    _verifySub?.cancel();
    _verifyTimer?.cancel();
    _storeSafetyTimer?.cancel();
    // 시트가 닫혀도 대기 루프가 영원히 남지 않도록 — 결과는 LoopStore 가
    // onPurchaseResult 로 계속 받아 Pro 를 켠다.
    final c = _purchase;
    if (c != null && !c.isCompleted) {
      c.complete(
        const IapResult(ok: false, productId: '', error: IapError.canceled),
      );
    }
    super.dispose();
  }

  void _toast(String msg) {
    // rootMessenger 사용 — paywall (showGeneralDialog) 위에서도 보이도록.
    rootMessengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: LT.surface2,
          content: Text(msg, style: LTType.inter(size: 13, color: LT.t1)),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  Future<void> _buy(LoopStore store, String productId) async {
    if (_busy) return;
    final l = L10n.of(context);
    // 로그인이 안 돼 있으면 /iap/verify 가 401 이고 applicationUserName 도 못
    // 채운다 (M1). 결제 진입 전에 로그인 강제.
    if (!store.isSignedIn) {
      await showAccountSheet(context);
      if (!mounted) return;
      if (!store.isSignedIn) return; // 사용자가 로그인 안 하고 닫음 — 조용히 종료.
    }
    setState(() {
      _busy = true;
      _pending = false;
    });
    ProductAnalytics.instance.track(
      ProductEvent.purchaseStarted,
      properties: {
        'feature': 'subscription',
        'entry_source': widget.trigger.name,
        'store': usesAppStore(defaultTargetPlatform) ? 'app_store' : 'play_store',
      },
    );
    // buy() 호출 직전에 listener 부착 — 해당 productId 의 결과만 받는다.
    // (Android 에서 이미 다른 Pro 구독을 소유 중이면 그 상품 id 로 결과가 온다.)
    final completer = Completer<IapResult>();
    _purchase = completer;
    String? ownedProductId;
    bool matches(String id) => id == productId || id == ownedProductId;
    void timeoutAsActivating() {
      if (completer.isCompleted) return;
      // 결제는 됐을 수 있다 — "실패" 대신 "활성화 중, 안 보이면 구매 복원".
      completer.complete(
        IapResult(
          ok: false,
          productId: productId,
          error: IapError.verifyFailed,
          message: 'timeout',
        ),
      );
    }

    _sub?.cancel();
    _sub = IapService.instance.onPurchaseResult.listen((r) {
      if (!matches(r.productId)) return;
      if (r.error == IapError.pending) {
        // 중간 상태 — 최종 purchased/error 가 뒤따른다.
        if (mounted) setState(() => _pending = true);
        return;
      }
      if (!completer.isCompleted) completer.complete(r);
    });
    // 타임아웃은 스토어 결과가 도착해 서버 verify 가 시작된 뒤부터만 잰다.
    _verifySub?.cancel();
    _verifySub = IapService.instance.onVerifyStarted.listen((id) {
      if (!matches(id)) return;
      _storeSafetyTimer?.cancel();
      _verifyTimer?.cancel();
      _verifyTimer = Timer(
        IapService.instance.verifyWorstCase,
        timeoutAsActivating,
      );
    });
    void onOwned(String id) => ownedProductId = id;
    final launchErr =
        productId == kProductYearly
            ? await store.buyYearly(onAlreadyOwned: onOwned)
            : await store.buyMonthly(onAlreadyOwned: onOwned);
    final IapResult result;
    if (launchErr != null) {
      result = IapResult(ok: false, productId: productId, error: launchErr);
    } else {
      if (!completer.isCompleted && _verifyTimer == null) {
        _storeSafetyTimer = Timer(_storeSafetyTimeout, () {
          if (!_pending) timeoutAsActivating();
        });
      }
      result = await completer.future;
    }
    _sub?.cancel();
    _sub = null;
    _verifySub?.cancel();
    _verifySub = null;
    _verifyTimer?.cancel();
    _verifyTimer = null;
    _storeSafetyTimer?.cancel();
    _storeSafetyTimer = null;
    _purchase = null;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _pending = false;
    });
    if (result.ok) {
      _closeOutcome = 'purchased';
      Navigator.of(context).maybePop();
      return;
    }
    if (result.error != IapError.canceled) {
      ProductAnalytics.instance.track(
        ProductEvent.purchaseFailed,
        properties: {
          'feature': 'subscription',
          'entry_source': widget.trigger.name,
          'error_code': result.error?.name ?? 'unknown',
          'store': usesAppStore(defaultTargetPlatform) ? 'app_store' : 'play_store',
        },
      );
    }
    final msg = paywallMessageFor(
      l,
      result.error,
      storeEnabled: store.iapEnabled,
    );
    if (msg != null) _toast(msg);
  }

  Future<void> _restore(LoopStore store) async {
    if (_busy) return;
    final l = L10n.of(context);
    setState(() => _busy = true);
    ProductAnalytics.instance.track(
      ProductEvent.restoreStarted,
      properties: {'feature': 'restore', 'entry_source': widget.trigger.name},
    );
    var outcome = 'error';
    try {
      // Restoration still requires the account used for server verification.
      if (!store.isSignedIn) {
        await showAccountSheet(context);
        if (!mounted || !store.isSignedIn) {
          outcome = 'auth_cancelled';
          return;
        }
      }
      final result = await store.restorePurchases();
      outcome = result.name;
      if (!mounted) return;
      _toast(restoreMessageFor(l, result));
      if (result == RestoreOutcome.restored ||
          result == RestoreOutcome.alreadyActive) {
        _closeOutcome = 'restored';
        Navigator.of(context).maybePop();
      }
    } catch (_) {
      if (mounted) _toast(l.payRestoreError);
    } finally {
      ProductAnalytics.instance.track(
        ProductEvent.restoreCompleted,
        properties: {
          'feature': 'restore',
          'entry_source': widget.trigger.name,
          'outcome': outcome,
        },
      );
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshDesktopPro(LoopStore store) async {
    if (_busy) return;
    final l = L10n.of(context);
    setState(() => _busy = true);
    try {
      if (!store.isSignedIn) await showAccountSheet(context);
      if (!mounted || !store.isSignedIn) return;
      final ok = await store.refreshSubscription();
      if (!mounted) return;
      _toast(!ok ? l.payRestoreError : store.proActive ? l.payRestoreAlready : l.payRestoreEmpty);
      if (ok && store.proActive) Navigator.of(context).maybePop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The phone's right column (the plans, what is billed, the auto-renewal
  /// words, the button) grows with the device's text size only this far, so
  /// that on a small phone the plans keep most of their room above what is
  /// billed (the sweep's E). The left column and the links follow the device.
  static const double _phoneRightTextScale = 1.15;

  /// ui-025 C: the phone's two columns. The same states and the same
  /// handlers as the stacked window; only the places differ. Left: why the
  /// window opened, the benefits, the small links. Right: the two plans,
  /// what is billed and the auto-renewal words (App Store Guideline
  /// 3.1.2(c): never left out), and the button; those three stay in view
  /// (the plans scroll above them where the screen is short).
  Widget _phone(BuildContext context, LoopStore store, L10n l, {required bool disabled, required String? hint}) {
    final isYearly = _selected == kProductYearly;
    final billed = isYearly ? IapPricing.yearlyLabel() : IapPricing.monthlyLabel();
    final period = isYearly ? l.payPeriodYear : l.payPeriodMonth;
    final disclosure =
        IapPricing.hasFreeTrial(_selected)
            ? l.payDisclosureTrial(IapPricing.trialDays, billed, period)
            : l.payDisclosureNoTrial(billed, period);
    Widget link(String key, String text, VoidCallback? onTap) => TextButton(
      key: ValueKey(key),
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: LT.t2,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: LTType.inter(size: 11.5, weight: FontWeight.w600),
      ),
      child: Text(text),
    );
    return PhoneSheet(
      key: const ValueKey('paywall-phone'),
      leading: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: LT.lime, borderRadius: BorderRadius.circular(7)),
        child: const Center(child: Ms(LtIcons.workspacePremium, size: 16, color: LT.bg)),
      ),
      title: l.payTitlePro,
      under:
          hint == null
              ? null
              : Text(
                hint,
                key: const ValueKey('paywall-hint'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t1, height: 1.35),
              ),
      left: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // someone whose trial or subscription ran out reads why first
          if (store.proLapsedAt != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                store.proLapsedWasTrial
                    ? l.payLapsedTrial(_fmtDate(context, store.proLapsedAt!))
                    : l.payLapsedSub(_fmtDate(context, store.proLapsedAt!)),
                key: const ValueKey('paywall-lapsed'),
                style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t1, height: 1.4),
              ),
            ),
          const SizedBox(height: 4),
          _phoneBenefit(
            'paywall-benefit-songs',
            LtIcons.musicNote,
            l.payBenefitSongs,
            l.payBenefitSongsSub(_kFreeSongQuota),
          ),
          _phoneBenefit(
            'paywall-benefit-export',
            LtIcons.iosShare,
            l.payBenefitExport,
            l.payBenefitExportSubPhone,
          ),
          if (cloudBackupBuilt)
            _phoneBenefit('paywall-benefit-cloud', LtIcons.cloudDone, l.payBenefitCloud, l.payBenefitCloudSub),
        ],
      ),
      // the small links: restore, and the three documents
      leftFooter: Wrap(
        key: const ValueKey('paywall-links'),
        children: [
          link('restore-purchases', l.payRestore, disabled || _busy ? null : () => _restore(store)),
          link('paywall-terms', l.termsTitle, () => LegalDocScreen.open(context, LegalDoc.terms)),
          link('paywall-privacy', l.privacyTitle, () => LegalDocScreen.open(context, LegalDoc.privacy)),
          link('paywall-refund', l.refundScreenTitle, () => LegalDocScreen.open(context, LegalDoc.refund)),
        ],
      ),
      right: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _phoneRightTextScale,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PlanCard(
              productId: kProductYearly,
              title: l.payPlanYearly,
              price: IapPricing.yearlyLabel(),
              per: l.payPerMonthEquiv(IapPricing.yearlyAsMonthlyLabel()),
              selected: isYearly,
              dense: true,
              onTap: _busy ? null : () => setState(() => _selected = kProductYearly),
            ),
            const SizedBox(height: 8),
            _PlanCard(
              productId: kProductMonthly,
              title: l.payPlanMonthly,
              price: IapPricing.monthlyLabel(),
              per: l.payBilledMonthly,
              selected: !isYearly,
              dense: true,
              onTap: _busy ? null : () => setState(() => _selected = kProductMonthly),
            ),
          ],
        ),
      ),
      rightFooter: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _phoneRightTextScale,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // what is billed is the largest price on the screen; the trial
            // and auto-renewal words sit under it, smaller. Both are with
            // the button, outside the part that scrolls: on a small phone
            // with large text the two plans scroll, these never leave the
            // screen (the sweep's E)
            Text.rich(
              key: const ValueKey('paywall-billed'),
              TextSpan(
                children: [
                  TextSpan(
                    text: billed,
                    style: LTType.inter(size: 20, weight: FontWeight.w800, color: LT.t1),
                  ),
                  TextSpan(
                    text: l.payPerPeriod(period),
                    style: LTType.inter(size: 12.5, weight: FontWeight.w600, color: LT.t2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              disclosure,
              key: const ValueKey('paywall-disclosure'),
              style: LTType.inter(size: 11, color: LT.t3, height: 1.4),
            ),
            const SizedBox(height: 6),
            Semantics(
              button: true,
              enabled: !(disabled || _busy),
              child: GestureDetector(
                key: const ValueKey('paywall-subscribe'),
                onTap: disabled || _busy ? null : () => _buy(store, _selected),
                child: Opacity(
                  opacity: disabled || _busy ? 0.55 : 1,
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: LT.lime,
                      borderRadius: BorderRadius.circular(LTRadius.control),
                    ),
                    child:
                        _busy
                            ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: LT.bg),
                                ),
                                if (_pending) ...[
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      l.payPendingButton,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.bg),
                                    ),
                                  ),
                                ],
                              ],
                            )
                            : Text(
                              l.paySubscribe,
                              style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.bg),
                            ),
                  ),
                ),
              ),
            ),
            if (disabled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l.payStoreUnavailable,
                  key: const ValueKey('paywall-store-unavailable'),
                  style: LTType.inter(size: 11.5, color: LT.t3),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LoopStore>();
    final l = L10n.of(context);
    final disabled = !store.iapEnabled;
    final hint = widget.trigger.hint(l);
    if (widget.phone) return _phone(context, store, l, disabled: disabled, hint: hint);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: LT.lime,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Center(
                    child: Ms(LtIcons.workspacePremium, size: 18, color: LT.bg),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  l.payTitle,
                  style: LTType.inter(
                    size: 17,
                    weight: FontWeight.w800,
                    color: LT.t1,
                  ),
                ),
              ],
            ),
            IconBtn(
              icon: LtIcons.close,
              tooltip: l.close,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
        // 진입점 contextual banner — Export 같은 특정 기능에서 들어왔을 때
        // "왜 결제 화면이 떴는지" 즉시 인지시키는 핀포인트 메시지.
        if (hint != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: LT.lime.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: LT.lime.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Ms(LtIcons.workspacePremium, size: 16, color: LT.lime),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hint,
                    style: LTType.inter(
                      size: 12,
                      weight: FontWeight.w600,
                      color: LT.t1,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        // 체험/구독이 끝나서 온 사용자에게는 이유를 먼저 말한다 — 조용히
        // 만료된 뒤 처음 보는 화면이 차가운 결제창이면 안 된다.
        if (store.proLapsedAt != null) ...[
          const SizedBox(height: 10),
          Text(
            store.proLapsedWasTrial
                ? l.payLapsedTrial(_fmtDate(context, store.proLapsedAt!))
                : l.payLapsedSub(_fmtDate(context, store.proLapsedAt!)),
            style: LTType.inter(
              size: 12,
              weight: FontWeight.w600,
              color: LT.t1,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 14),
        // 실제 제공 혜택만 (M10): 무제한 곡 + WAV/MIDI/스템 내보내기.
        Text(
          l.payBenefits(_kFreeSongQuota),
          style: LTType.inter(size: 12, color: LT.t2, height: 1.5),
        ),
        const SizedBox(height: 8),
        // No store channel in this build (direct-download Mac, other desktops):
        // no prices or purchase/restore UI, only account Pro guidance — and,
        // once signed in, a server check of the account's Pro (2026-11-03).
        if (!hasStorePurchases(defaultTargetPlatform)) ...[
          Text(
            key: const ValueKey('paywall-account-pro-only'),
            l.payAccountProOnly,
            style: LTType.inter(size: 13, color: LT.t1, height: 1.5),
          ),
          if (!store.isSignedIn) ...[
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey('paywall-sign-in'),
              onPressed: () => showAccountSheet(context),
              child: Text(l.accountSignIn),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('desktop-refresh-pro'),
                onPressed: _busy ? null : () => _refreshDesktopPro(store),
                icon: const Icon(Icons.sync, size: 18),
                label: Text(l.payDesktopRefresh),
              ),
            ),
          ],
        ] else ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('restore-purchases'),
              onPressed: disabled || _busy ? null : () => _restore(store),
              icon: const Icon(Icons.restore, size: 18),
              label: Text(l.payRestore),
            ),
          ),
          const SizedBox(height: 10),
          _PlanCard(
            productId: kProductYearly,
            title: l.payPlanYearly,
            price: IapPricing.yearlyLabel(),
            per: l.payPerMonthEquiv(IapPricing.yearlyAsMonthlyLabel()),
            selected: _selected == kProductYearly,
            onTap:
                _busy ? null : () => setState(() => _selected = kProductYearly),
          ),
          const SizedBox(height: 10),
          _PlanCard(
            productId: kProductMonthly,
            title: l.payPlanMonthly,
            price: IapPricing.monthlyLabel(),
            per: l.payBilledMonthly,
            selected: _selected == kProductMonthly,
            onTap:
                _busy ? null : () => setState(() => _selected = kProductMonthly),
          ),
          const SizedBox(height: 16),
          // Billed amount is the most prominent pricing element (App Store
          // Guideline 3.1.2(c)); free-trial wording is kept subordinate to it —
          // smaller, dimmer, and below the total. Apple rejected the prior layout
          // where the lime CTA promoted only "Start free trial" with no billed
          // amount or auto-renewal disclosure.
          () {
            final isYearly = _selected == kProductYearly;
            final billed =
                isYearly ? IapPricing.yearlyLabel() : IapPricing.monthlyLabel();
            final period = isYearly ? l.payPeriodYear : l.payPeriodMonth;
            // Trial wording (M11): iOS cannot tell intro-offer eligibility
            // client-side, so the line is explicitly "for new subscribers" and
            // StoreKit decides at checkout. On Android, Google Play drops the
            // trial offer once used, so a returning user sees plain billing
            // terms instead — the purchase flow bills them immediately to match
            // (see IapService._androidOfferToken).
            final hasTrial = IapPricing.hasFreeTrial(_selected);
            final disclosure =
                hasTrial
                    ? l.payDisclosureTrial(IapPricing.trialDays, billed, period)
                    : l.payDisclosureNoTrial(billed, period);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: billed,
                        style: LTType.inter(
                          size: 22,
                          weight: FontWeight.w800,
                          color: LT.t1,
                        ),
                      ),
                      TextSpan(
                        text: l.payPerPeriod(period),
                        style: LTType.inter(
                          size: 13,
                          weight: FontWeight.w600,
                          color: LT.t2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  disclosure,
                  style: LTType.inter(size: 11, color: LT.t3, height: 1.45),
                ),
              ],
            );
          }(),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: disabled || _busy ? null : () => _buy(store, _selected),
            child: Opacity(
              opacity: disabled || _busy ? 0.55 : 1,
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LT.lime,
                  borderRadius: BorderRadius.circular(LTRadius.control),
                ),
                child:
                    _busy
                        ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: LT.bg,
                              ),
                            ),
                            if (_pending) ...[
                              const SizedBox(width: 10),
                              Text(
                                l.payPendingButton,
                                style: LTType.inter(
                                  size: 14,
                                  weight: FontWeight.w800,
                                  color: LT.bg,
                                ),
                              ),
                            ],
                          ],
                        )
                        : Text(
                          l.paySubscribe,
                          style: LTType.inter(
                            size: 14,
                            weight: FontWeight.w800,
                            color: LT.bg,
                          ),
                        ),
              ),
            ),
          ),
          if (disabled) ...[
            const SizedBox(height: 10),
            Text(
              l.payStoreUnavailable,
              style: LTType.inter(size: 13, color: LT.t3),
            ),
          ],
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.productId,
    required this.title,
    required this.price,
    required this.per,
    required this.selected,
    required this.onTap,
    this.dense = false,
  });
  final String productId;
  final String title;
  final String price;
  final String per;
  final bool selected;
  final VoidCallback? onTap;

  /// ui-025 C (the phone's two columns): a lower card.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('paywall-plan-$productId'),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 16, vertical: dense ? 8 : 14),
        decoration: BoxDecoration(
          color: selected ? LT.surface3 : LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.control),
          border: Border.all(
            color: selected ? LT.lime : LT.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? LT.lime : LT.borderStrong,
                  width: 2,
                ),
              ),
              child:
                  selected
                      ? Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: LT.lime,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                      : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: LTType.inter(
                      size: 14,
                      weight: FontWeight.w800,
                      color: LT.t1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(per, style: LTType.inter(size: 11, color: LT.t3)),
                ],
              ),
            ),
            Text(
              price,
              style: LTType.mono(
                size: 14,
                weight: FontWeight.w700,
                color: LT.t1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
