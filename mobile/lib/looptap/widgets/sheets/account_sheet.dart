// LoopTap — My Page / Sign-in sheet. Logged out: Apple + Google native OAuth
// (Supabase) plus a discreet "Sign in with email" path (review accounts only).
// Logged in: avatar, provider chip, Pro/Restore rows, sign out.
//
// 글로벌 Apple+Google 만 지원 (legacy auth_service.dart 와 동일). Kakao/Naver 는
// 백엔드 미연동. Email/password 는 스토어 리뷰용 사전 생성 계정 전용 — 백엔드
// 가 public sign-up 을 차단한 상태에서만 안전하게 노출.
import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../screens/legal_doc_screen.dart';
import '../../../services/auth_service.dart';
import '../../../services/iap_pricing.dart';
import '../../../services/iap_types.dart'
    show hasStorePurchases, kProductMonthly, kProductYearly, manageSubscriptionUri, usesWebCheckout;
import '../../app.dart' show rootMessengerKey;
import '../../screens/cloud_backup_screen.dart';
import '../../state/cloud_auto_backup.dart';
import '../../state/loop_prefs.dart';
import '../../state/loop_store.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../social_sign_in_buttons.dart';
import 'lt_modal.dart';
import 'phone_cloud_songs_sheet.dart';
import 'phone_sheet.dart';
import '../../layout_mode.dart';
import '../cloud_backup_actions.dart' show cloudApi;
import 'paywall_sheet.dart';

/// AuthError → 사용자 표시용 문자열 (L10n, audit M12). 사용자 취소는 호출부에서
/// 걸러지므로 여기 도달한 null 은 "알 수 없는 실패".
String authErrorMessage(L10n l, AuthError? e, {required bool authEnabled}) {
  if (!authEnabled) return l.authNotConfigured;
  if (e == null) return l.authFailedGeneric;
  switch (e.code) {
    case 'disabled':
      return l.authUnavailable;
    case 'googleNoIdToken':
      return l.authGoogleNoIdToken;
    case 'identityBlockedGeneric':
      return l.authErrIdentityBlockedGeneric;
    case 'identityBlockedSpecific':
      return l.authErrIdentityBlockedSpecific(e.providers.join(', '));
    case 'appleCode':
      return l.authAppleFailed(e.appleCode ?? '', e.appleMessage ?? '').trim();
    case 'generic':
    default:
      return l.authProviderFailed(e.provider ?? '');
  }
}

/// Modal sheet 위에 dialog 띄우기 — SnackBar 는 모달 아래에 깔려 안 보임.
Future<void> showAuthErrorDialog(BuildContext context, AuthError? err, {required bool authEnabled}) {
  final l = L10n.of(context);
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (dctx) => AlertDialog(
      backgroundColor: LT.surface,
      title: Text(l.loginFailedTitle, style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.danger)),
      content: SelectableText(
        authErrorMessage(l, err, authEnabled: authEnabled),
        style: LTType.inter(size: 13, color: LT.t1),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dctx).pop(),
          child: Text(l.ok, style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.lime)),
        ),
      ],
    ),
  );
}

/// [forSubscribe] (biz-001, the Windows subscription window): the sign-in
/// step of "subscribe" — it says why, and closes by itself once signed in.
/// [forFreeExport] (biz-001 C, the export panel): the same for "sign in to
/// export once for free".
/// The free plan's song limit as the account window says it. Keep in sync
/// with `kFreeSongQuota` in screens/songs_screen.dart (not imported: a
/// screen → sheet → screen import cycle).
const int kAccountFreeSongs = 4;

/// What the account window opens outside the app, replaceable (tests and QA
/// never open a browser).
class AccountHost {
  AccountHost._();
  static Future<void> Function(Uri url) openUrl = _open;

  /// ui-026 A: how many songs the account has in the cloud (the phone's
  /// "get songs from the cloud" row), or null when that cannot be told.
  static Future<int?> Function() cloudCount = _cloudCount;

  /// Tests: what the phone's "get songs from the cloud" row opens (null:
  /// the window itself).
  static Future<void> Function(BuildContext context)? openCloudSongs;
  static void reset() {
    openUrl = _open;
    cloudCount = _cloudCount;
    openCloudSongs = null;
  }

  static Future<int?> _cloudCount() async {
    try {
      final api = cloudApi();
      return api == null ? null : (await api.list()).length;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _open(Uri url) async {
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[account] open ${url.host} failed: ${e.runtimeType}');
    }
  }
}

Future<void> showAccountSheet(
  BuildContext context, {
  bool forSubscribe = false,
  bool forFreeExport = false,
}) {
  // ui-026 A: on a phone the window is the landscape frame, in two columns
  // (ui-029 F: a tablet's too: the window goes with the device's store and
  // cloud, not with the layout)
  if (LayoutMode.touch) {
    return showPhoneSheet<void>(
      context,
      label: 'account',
      builder: (_) => _AccountSheet(forSubscribe: forSubscribe, forFreeExport: forFreeExport, phone: true),
    );
  }
  return showLtModal(
    context,
    width: 400,
    child: _AccountSheet(forSubscribe: forSubscribe, forFreeExport: forFreeExport),
  );
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({this.forSubscribe = false, this.forFreeExport = false, this.phone = false});
  final bool forSubscribe, forFreeExport;

  /// ui-026 A: drawn in the phone's landscape frame.
  final bool phone;

  /// Opened as a step of something else: closes once signed in.
  bool get asStep => forSubscribe || forFreeExport;
  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  String? _busyProvider; // 'apple' / 'google' / 'email' — 진행 중 표시.
  bool _restoring = false;

  Future<void> _signIn(LoopStore store, String providerId) async {
    if (_busyProvider != null) return;
    setState(() => _busyProvider = providerId);
    final ok = await store.signInWith(providerId);
    if (!mounted) return;
    setState(() => _busyProvider = null);
    if (!ok) {
      final err = store.lastAuthError;
      // 사용자 취소(err == null) 면 silent.
      if (err == null && store.authEnabled) return;
      await showAuthErrorDialog(context, err, authEnabled: store.authEnabled);
    }
  }

  /// Email sign-in 진입 — EmailLoginForm 이 직접 호출.
  Future<bool> _signInEmail(LoopStore store, String email, String pw) async {
    if (_busyProvider != null) return false;
    setState(() => _busyProvider = 'email');
    final ok = await store.signInWithEmail(email, pw);
    if (!mounted) return ok;
    setState(() => _busyProvider = null);
    if (!ok) {
      await showAuthErrorDialog(context, store.lastAuthError, authEnabled: store.authEnabled);
    }
    return ok;
  }

  bool _leaving = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LoopStore>();
    final l = L10n.of(context);
    final user = store.user;
    // biz-001: the Windows look (subscription card, last check)
    final web = usesWebCheckout(defaultTargetPlatform);
    if (widget.asStep && user != null && !_leaving) {
      // signed in (the browser came back): on with what asked for it
      _leaving = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
    if (widget.phone) return _phone(context, store, l, user);
    return Column(
      key: const ValueKey('account-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                widget.asStep && user == null
                    ? (widget.forFreeExport ? l.acctFreeExportTitle : l.acctSubscribeTitle)
                    : (web ? l.acctTitleDesktop : l.acctTitle),
                key: const ValueKey('account-title'),
                style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
            IconBtn(icon: LtIcons.close, tooltip: l.close, onTap: () => Navigator.of(context).pop()),
          ],
        ),
        const SizedBox(height: 18),
        if (user != null)
          ...(web ? _signedInWeb(context, store, user) : _signedIn(context, store, user))
        else
          _SignedOutView(
            busyProvider: _busyProvider,
            why:
                widget.forFreeExport
                    ? l.acctFreeExportSub
                    : (widget.forSubscribe ? l.acctSubscribeSub : null),
            onSocial: (providerId) => _signIn(store, providerId),
            onEmail: (email, pw) => _signInEmail(store, email, pw),
          ),
      ],
    );
  }

  // ── biz-001 A.3: the account window of the web-checkout channel ──────
  bool _checking = false;

  Future<void> _checkAgain(LoopStore store) async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await store.refreshSubscription();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  String _longDate(BuildContext context, DateTime d) =>
      DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(d.toLocal());

  /// "Today 20:01", or the date and the time.
  String _checkedText(BuildContext context, L10n l, DateTime? at) {
    if (at == null) return l.acctCheckedNever;
    final local = at.toLocal(), now = DateTime.now();
    final locale = Localizations.localeOf(context).toString();
    final time = DateFormat.Hm(locale).format(local);
    final today = local.year == now.year && local.month == now.month && local.day == now.day;
    return today ? l.acctCheckedToday(time) : '${DateFormat.MMMd(locale).format(local)} $time';
  }

  /// The plan in words: one thing to say for each state (biz-001, "정한 것"
  /// 6). The desktop's subscription card and the phone's plan chip.
  ({String title, String? sub}) _planWords(BuildContext context, LoopStore store) {
    final l = L10n.of(context);
    final lapsed = store.proLapsedAt;
    final renews = store.proRenewsAt;
    final product = store.proProductId;
    final price = switch (product) {
      kProductYearly => IapPricing.yearlyLabel(),
      kProductMonthly => IapPricing.monthlyLabel(),
      _ => null,
    };
    String withPrice(String text) => price == null ? text : '$text · $price';
    final String title;
    String? sub;
    if (store.proActive) {
      switch (store.proStatus) {
        case 'trial':
          title = l.acctPlanTrial;
          sub = renews == null ? null : withPrice(l.acctTrialBilling(_longDate(context, renews)));
        case 'cancelled':
          title = l.acctPlanCancelled;
          sub = renews == null ? null : l.acctUntil(_longDate(context, renews));
        default:
          title = switch (product) {
            kProductYearly => l.acctPlanYearly,
            kProductMonthly => l.acctPlanMonthly,
            _ => l.acctPlanPro,
          };
          sub = renews == null ? null : withPrice(l.acctNextBilling(_longDate(context, renews)));
      }
    } else if (lapsed != null) {
      title = l.acctEnded(DateFormat('yyyy-MM-dd').format(lapsed.toLocal()));
    } else {
      title = l.acctPlanFree(kAccountFreeSongs);
    }
    return (title: title, sub: sub);
  }

  // ── ui-026 A: the phone's account window ─────────────────────────────
  /// How many songs are in the cloud (asked once, when the window opens
  /// signed in).
  Future<int?>? _cloudSongs;

  /// Left: who is signed in and the plan. Right: the cloud rows, restore,
  /// sign out. Signed out: why on the left, the ways to sign in on the
  /// right. The handlers are the stacked window's.
  Widget _phone(BuildContext context, LoopStore store, L10n l, Map<String, String>? user) {
    if (user == null) {
      _cloudSongs = null;
      final why =
          widget.forFreeExport ? l.acctFreeExportSub : (widget.forSubscribe ? l.acctSubscribeSub : null);
      return PhoneSheet(
        key: const ValueKey('account-sheet'),
        title:
            widget.asStep
                ? (widget.forFreeExport ? l.acctFreeExportTitle : l.acctSubscribeTitle)
                : l.acctTitleDesktop,
        left: Padding(
          padding: const EdgeInsets.fromLTRB(8, 22, 8, 0),
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: LT.border),
                ),
                child: const Center(child: Ms(LtIcons.person, size: 30, color: LT.t2)),
              ),
              const SizedBox(height: 10),
              if (why == null) ...[
                Text(
                  l.acctSignInTitle,
                  textAlign: TextAlign.center,
                  style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                why ?? l.acctSignInSub,
                key: const ValueKey('account-sign-in-sub'),
                textAlign: TextAlign.center,
                style: LTType.inter(size: 12, color: LT.t2, height: 1.4),
              ),
            ],
          ),
        ),
        right: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _SignedOutView(
            header: false,
            busyProvider: _busyProvider,
            onSocial: (providerId) => _signIn(store, providerId),
            onEmail: (email, pw) => _signInEmail(store, email, pw),
          ),
        ),
      );
    }
    final cloud = cloudBackupBuilt;
    if (cloud) _cloudSongs ??= AccountHost.cloudCount();
    final name = user['name'] ?? '';
    final provider = user['provider'] ?? '';
    final email = user['email'] ?? '';
    final shown = name.isNotEmpty ? name : (email.isNotEmpty ? email : 'User');
    final pro = store.proActive;
    final lapsed = store.proLapsedAt;
    final plan = _planWords(context, store);
    // no store channel in this build: the server check instead of "restore"
    final noStore = !hasStorePurchases(defaultTargetPlatform);
    return PhoneSheet(
      key: const ValueKey('account-sheet'),
      title: l.acctTitleDesktop,
      left: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(color: LT.lime, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                shown[0].toUpperCase(),
                style: LTType.inter(size: 22, weight: FontWeight.w900, color: LT.bg),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shown,
              key: const ValueKey('account-name'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
            ),
            if (email.isNotEmpty && email != shown) ...[
              const SizedBox(height: 2),
              Text(
                email,
                key: const ValueKey('account-email'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 11.5, color: LT.t3),
              ),
            ],
            const SizedBox(height: 3),
            Text(
              provider.isEmpty ? l.acctSignedIn : l.acctSignedInWith(provider),
              style: LTType.inter(size: 11.5, color: LT.t2),
            ),
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('account-plan'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: pro ? LT.lime.withValues(alpha: .08) : LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: pro ? LT.lime.withValues(alpha: .55) : LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Ms(LtIcons.workspacePremium, size: 15, color: pro ? LT.lime : LT.t2),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      plan.title,
                      key: const ValueKey('account-plan-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12.5, weight: FontWeight.w800, color: pro ? LT.lime : LT.t1),
                    ),
                  ),
                ],
              ),
            ),
            if (plan.sub != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  plan.sub!,
                  key: const ValueKey('account-plan-sub'),
                  textAlign: TextAlign.center,
                  style: LTType.inter(size: 11.5, color: LT.t2, height: 1.35),
                ),
              ),
            if (!pro)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  key: ValueKey(lapsed != null ? 'account-resubscribe' : 'account-learn-pro'),
                  onPressed: () => showPaywallSheet(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LT.t1,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    side: const BorderSide(color: LT.borderStrong),
                    textStyle: LTType.inter(size: 12.5, weight: FontWeight.w700),
                  ),
                  child: Text(lapsed != null ? l.acctResubscribe : l.acctLearnPro),
                ),
              ),
          ],
        ),
      ),
      right: Column(
        children: [
          const _PhoneCloudAuto(),
          if (cloud)
            FutureBuilder<int?>(
              future: _cloudSongs,
              builder:
                  (context, snap) => _PhoneAccRow(
                    key: const ValueKey('account-cloud-songs'),
                    icon: Icons.cloud_download_outlined,
                    title: l.acctCloudSongs,
                    sub: snap.data == null ? null : l.acctCloudSongsCount(snap.data!),
                    // ui-026 C: the cloud's songs, in the same frame
                    onTap: () async {
                      await (AccountHost.openCloudSongs ?? showPhoneCloudSongs)(context);
                      // (songs may have been deleted there)
                      if (!mounted) return;
                      final again = AccountHost.cloudCount();
                      setState(() {
                        _cloudSongs = again;
                      });
                    },
                  ),
            ),
          _PhoneAccRow(
            key: const ValueKey('account-restore'),
            icon: LtIcons.restore,
            title: noStore ? l.payDesktopRefresh : l.payRestore,
            sub: noStore || store.iapEnabled ? null : l.payStoreUnavailable,
            busy: _restoring,
            onTap:
                (noStore || store.iapEnabled) && !_restoring
                    ? () => _handleRestore(store, desktop: noStore)
                    : null,
          ),
          _PhoneAccRow(
            key: const ValueKey('account-sign-out'),
            icon: Icons.logout,
            title: l.acctSignOut,
            onTap: () => store.signOut(),
          ),
        ],
      ),
    );
  }

  List<Widget> _signedInWeb(BuildContext context, LoopStore store, Map<String, String> user) {
    final l = L10n.of(context);
    final provider = user['provider'] ?? '';
    final email = user['email'] ?? '';
    final name = user['name'] ?? '';
    final pro = store.proActive;
    final lapsed = store.proLapsedAt;
    final product = store.proProductId;
    final (:title, :sub) = _planWords(context, store);
    final manage = switch (store.proStore) {
      'app_store' => manageSubscriptionUri(isIOS: true),
      'play_store' => manageSubscriptionUri(isIOS: false, productId: product),
      _ => null,
    };
    Widget cardButton(String key, IconData? icon, String text, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: ValueKey(key),
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: LT.t1,
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            side: const BorderSide(color: LT.borderStrong),
            textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
          ),
          icon: icon == null ? const SizedBox.shrink() : Ms(icon, size: 15, color: LT.t1),
          label: Text(text),
        ),
      ),
    );
    return [
      Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: LT.surface2,
              shape: BoxShape.circle,
              border: Border.all(color: LT.border),
            ),
            child: const Center(child: Ms(LtIcons.person, size: 22, color: LT.t2)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email.isNotEmpty ? email : name,
                  key: const ValueKey('account-email'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
                ),
                const SizedBox(height: 2),
                Text(
                  provider.isEmpty ? l.acctSignedIn : l.acctSignedInWith(provider),
                  style: LTType.inter(size: 12, color: LT.t2),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Container(
        key: const ValueKey('account-plan'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pro ? LT.lime.withValues(alpha: .08) : LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.card),
          border: Border.all(color: pro ? LT.lime.withValues(alpha: .55) : LT.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Ms(LtIcons.workspacePremium, size: 18, color: pro ? LT.lime : LT.t2),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    key: const ValueKey('account-plan-title'),
                    style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1),
                  ),
                ),
              ],
            ),
            if (sub != null) ...[
              const SizedBox(height: 6),
              Text(
                sub,
                key: const ValueKey('account-plan-sub'),
                style: LTType.inter(size: 12, color: LT.t1, height: 1.4),
              ),
            ],
            if (pro && manage != null)
              cardButton('account-manage', LtIcons.iosShare, l.acctManage, () => AccountHost.openUrl(manage))
            else if (pro && store.proStatus != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.acctManageNote,
                  key: const ValueKey('account-manage-note'),
                  style: LTType.inter(size: 11, color: LT.t2, height: 1.4),
                ),
              )
            else if (!pro)
              cardButton(
                lapsed != null ? 'account-resubscribe' : 'account-learn-pro',
                null,
                lapsed != null ? l.acctResubscribe : l.acctLearnPro,
                () => showPaywallSheet(context),
              ),
          ],
        ),
      ),
      // biz-001 D: automatic cloud backup (only where it can run)
      const _CloudAutoRow(),
      const SizedBox(height: 6),
      // "last checked": a click asks the server again
      Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('account-checked'),
          behavior: HitTestBehavior.opaque,
          onTap: _checking ? null : () => _checkAgain(store),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                const Ms(LtIcons.refresh, size: 18, color: LT.t2),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.acctChecked,
                    style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1),
                  ),
                ),
                if (_checking)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: LT.t2),
                  )
                else
                  Text(
                    _checkedText(context, l, store.proCheckedAt),
                    key: const ValueKey('account-checked-at'),
                    style: LTType.inter(size: 12, color: LT.t2),
                  ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton(
          key: const ValueKey('account-sign-out'),
          onPressed: () async {
            final navigator = Navigator.of(context);
            await store.signOut();
            // biz-002: the sign-in screen takes the song list's place, so
            // this window goes (it would only repeat that screen)
            if (signInFirst(defaultTargetPlatform) && navigator.mounted) {
              navigator.maybePop();
            }
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: LT.danger,
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            side: const BorderSide(color: LT.border),
            textStyle: LTType.inter(size: 13, weight: FontWeight.w700),
          ),
          child: Text(l.acctSignOut),
        ),
      ),
    ];
  }

  List<Widget> _signedIn(BuildContext context, LoopStore store, Map<String, String> user) {
    final l = L10n.of(context);
    // no store channel (Windows / Linux / Mac direct): the server check of the
    // account's Pro instead of "restore purchases"; the Mac App Store build
    // and the phones keep restore (2026-11-03, same rule as the paywall)
    final desktop = !hasStorePurchases(defaultTargetPlatform);
    final name = user['name'] ?? 'User';
    final provider = user['provider'] ?? '';
    final email = user['email'] ?? '';
    final renews = store.proRenewsAt;
    final proSub = renews == null
        ? l.acctProBenefits
        : '${l.acctProBenefits} · ${l.acctProUntil(DateFormat.yMMMd(Localizations.localeOf(context).toString()).format(renews.toLocal()))}';
    return [
      Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(color: LT.lime, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U',
                style: LTType.inter(size: 22, weight: FontWeight.w900, color: LT.bg)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1)),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 11, color: LT.t3)),
                ],
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: LT.surface2,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: LT.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 7, height: 7, decoration: const BoxDecoration(color: LT.lime, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      Text(provider.isEmpty ? l.acctSignedIn : l.acctSignedInWith(provider),
                          style: LTType.inter(size: 10, weight: FontWeight.w700, color: LT.t2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      // 실제 제공 혜택만 (M10): 무제한 곡 + WAV/MIDI/스템 내보내기.
      if (store.proActive)
        _AccRow(
          icon: LtIcons.workspacePremium,
          title: l.acctProActive,
          sub: proSub,
          accent: true,
        )
      else
        _AccRow(
          icon: LtIcons.workspacePremium,
          title: l.acctUpgrade,
          sub: store.proLapsedAt == null
              ? l.acctProBenefits
              : (store.proLapsedWasTrial
                  ? l.payLapsedTrial(DateFormat.yMMMd(Localizations.localeOf(context).toString())
                      .format(store.proLapsedAt!.toLocal()))
                  : l.payLapsedSub(DateFormat.yMMMd(Localizations.localeOf(context).toString())
                      .format(store.proLapsedAt!.toLocal()))),
          onTap: () => showPaywallSheet(context),
        ),
      _AccRow(
        icon: LtIcons.restore,
        title: desktop ? l.payDesktopRefresh : l.payRestore,
        sub: desktop ? l.payDesktopInfo : store.iapEnabled ? '' : l.payStoreUnavailable,
        busy: _restoring,
        onTap: (desktop || store.iapEnabled) && !_restoring
            ? () => _handleRestore(store, desktop: desktop) : null,
      ),
      const SizedBox(height: 10),
      GestureDetector(
        onTap: () => store.signOut(),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: LT.border),
          ),
          child: Text(l.acctSignOut, style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.danger)),
        ),
      ),
    ];
  }

  /// Restore purchases — LoopStore 가 스토어 결과(또는 8초 timeout) 를 기다린
  /// 뒤 /iap/status 로 판정한 [RestoreOutcome] 을 돌려주므로, 그때 문구를
  /// 결정한다 (audit M6). rootMessenger 사용 — account sheet 위에서도 보이도록.
  Future<void> _handleRestore(LoopStore store, {bool desktop = false}) async {
    if (_restoring) return;
    final l = L10n.of(context);
    setState(() => _restoring = true);
    RestoreOutcome outcome;
    try {
      if (desktop) {
        final ok = await store.refreshSubscription();
        outcome = !ok ? RestoreOutcome.error : store.proActive
            ? RestoreOutcome.alreadyActive : RestoreOutcome.nothingFound;
      } else {
        outcome = await store.restorePurchases();
      }
    } catch (_) {
      outcome = RestoreOutcome.error;
    }
    if (!mounted) return;
    setState(() => _restoring = false);
    rootMessengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(SnackBar(
        backgroundColor: LT.surface2,
        content: Text(restoreMessageFor(l, outcome), style: LTType.inter(size: 13, color: LT.t1)),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ));
  }
}

/// How the automatic backup stands, in one line (and its colour).
(String, Color) _cloudAutoStatus(L10n l, CloudAutoBackup auto, bool on) {
  final c = auto.counts;
  return !on
      ? (l.cloudAutoOff, LT.t2)
      : c.failed > 0
      ? (l.cloudAutoFailedCount(c.failed), LT.danger)
      : c.elsewhere > 0
      ? (l.cloudAutoElsewhereCount(c.elsewhere), LT.amber)
      : c.working > 0
      ? (l.cloudAutoWorking(c.working), LT.t2)
      : c.total == 0
      ? (l.cloudAutoNone, LT.t2)
      : (l.cloudAutoAllDone(c.total), LT.t2);
}

/// ui-026 A, B: the phone's "automatic cloud backup" rows: the switch with
/// how the songs stand and, while it is on, "upload on Wi-Fi only". An
/// account without Pro sees the row with a PRO mark (the subscription
/// window). Not there at all unless the automatic backup can run on this
/// device ([CloudAutoBackup.offered] / [CloudAutoBackup.teaser]).
class _PhoneCloudAuto extends StatelessWidget {
  const _PhoneCloudAuto();

  @override
  Widget build(BuildContext context) {
    final auto = CloudAutoBackup.instance;
    final pref = LoopPrefs.instance.cloudAutoBackup;
    final wifi = LoopPrefs.instance.cloudWifiOnly;
    return ListenableBuilder(
      listenable: Listenable.merge([auto, pref, wifi]),
      builder: (context, _) {
        final l = L10n.of(context);
        if (auto.teaser) {
          return _PhoneAccRow(
            key: const ValueKey('account-cloud'),
            icon: LtIcons.cloudDone,
            title: l.cloudAutoTitle,
            onTap: () => showPaywallSheet(context),
            right: Container(
              key: const ValueKey('account-cloud-pro'),
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: LT.lime, borderRadius: BorderRadius.circular(6)),
              child: Text(
                'PRO',
                style: LTType.inter(size: 10, weight: FontWeight.w900, color: LT.bg, letterSpacing: .6),
              ),
            ),
          );
        }
        if (!auto.offered) return const SizedBox.shrink();
        final on = pref.value;
        var (String status, Color color) = _cloudAutoStatus(l, auto, on);
        // (songs that only wait for Wi-Fi: said as such)
        final waiting = auto.waitingWifi;
        if (on && waiting > 0 && auto.counts.failed == 0 && auto.counts.elsewhere == 0) {
          (status, color) = (l.cloudAutoWifiWaiting(waiting), LT.t2);
        }
        Future<void> set(bool v) async {
          // the first time it is turned on: what goes up, said once
          if (v && !LoopPrefs.instance.cloudAutoAsked) {
            if (await showCloudAutoConfirm(context) != true) return;
            // (the switch does not wait for the preferences file)
            unawaited(LoopPrefs.instance.setCloudAutoAsked());
          }
          unawaited(LoopPrefs.instance.setCloudAutoBackup(v));
        }

        return Column(
          children: [
            _PhoneAccRow(
              key: const ValueKey('account-cloud'),
              icon: LtIcons.cloudDone,
              title: l.cloudAutoTitle,
              sub: status,
              subColor: color,
              onTap: () => set(!on),
              right: Switch(
                key: const ValueKey('account-cloud-auto'),
                value: on,
                activeThumbColor: LT.bg,
                activeTrackColor: LT.lime,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: set,
              ),
            ),
            if (on)
              _PhoneAccRow(
                key: const ValueKey('account-cloud-wifi'),
                icon: LtIcons.wifi,
                title: l.cloudWifiOnly,
                onTap: () => LoopPrefs.instance.setCloudWifiOnly(!wifi.value),
                right: Switch(
                  key: const ValueKey('account-cloud-wifi-switch'),
                  value: wifi.value,
                  activeThumbColor: LT.bg,
                  activeTrackColor: LT.lime,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) => LoopPrefs.instance.setCloudWifiOnly(v),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// ui-026 B: "turn on automatic cloud backup?": what goes up by itself from
/// now on (songs, voice recordings, the sounds the user made), that it is on
/// Wi-Fi only, what it is used for and where it is turned off. true only on
/// "turn on".
Future<bool?> showCloudAutoConfirm(BuildContext context) {
  final l = L10n.of(context);
  Widget line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Ms(icon, size: 17, color: LT.lime),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: LTType.inter(size: 13, color: LT.t1, height: 1.3))),
      ],
    ),
  );
  return showDialog<bool>(
    context: context,
    builder:
        (dctx) => Dialog(
          key: const ValueKey('cloud-auto-confirm'),
          backgroundColor: LT.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LTRadius.card),
            side: const BorderSide(color: LT.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.cloudAutoAskTitle, style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1)),
                  const SizedBox(height: 6),
                  Text(l.cloudAutoAskBody, style: LTType.inter(size: 13, color: LT.t1, height: 1.35)),
                  const SizedBox(height: 4),
                  line(LtIcons.musicNote, l.cloudAutoAskSongs),
                  line(LtIcons.mic, l.cloudAutoAskVoice),
                  line(LtIcons.graphicEq, l.cloudAutoAskSounds),
                  line(LtIcons.wifi, l.cloudAutoAskWifi),
                  const SizedBox(height: 10),
                  Text(l.cloudAutoAskNote, style: LTType.inter(size: 12, color: LT.t2, height: 1.35)),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        key: const ValueKey('cloud-auto-privacy'),
                        onPressed: () => LegalDocScreen.open(dctx, LegalDoc.privacy),
                        style: TextButton.styleFrom(foregroundColor: LT.t2, minimumSize: const Size(0, 44)),
                        child: Text(l.privacyTitle),
                      ),
                      TextButton(
                        key: const ValueKey('cloud-auto-no'),
                        onPressed: () => Navigator.of(dctx).pop(false),
                        style: TextButton.styleFrom(foregroundColor: LT.t1, minimumSize: const Size(0, 44)),
                        child: Text(l.cloudAutoAskNo),
                      ),
                      FilledButton(
                        key: const ValueKey('cloud-auto-yes'),
                        onPressed: () => Navigator.of(dctx).pop(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: LT.lime,
                          foregroundColor: LT.bg,
                          minimumSize: const Size(0, 44),
                          textStyle: LTType.inter(size: 13, weight: FontWeight.w800),
                        ),
                        child: Text(l.cloudAutoAskYes),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
  );
}

/// biz-001 D: the account window's "automatic cloud backup" — the switch
/// (default on), how the songs stand, and the way to the cloud list. Not
/// there at all unless the automatic backup can run for this account
/// ([CloudAutoBackup.offered]).
class _CloudAutoRow extends StatelessWidget {
  const _CloudAutoRow();

  @override
  Widget build(BuildContext context) {
    final auto = CloudAutoBackup.instance;
    final pref = LoopPrefs.instance.cloudAutoBackup;
    return ListenableBuilder(
      listenable: Listenable.merge([auto, pref]),
      builder: (context, _) {
        if (!auto.offered) return const SizedBox.shrink();
        final l = L10n.of(context);
        final on = pref.value;
        final (String status, Color color) = _cloudAutoStatus(l, auto, on);
        return Padding(
          key: const ValueKey('account-cloud'),
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 8),
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.card),
              border: Border.all(color: LT.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Ms(LtIcons.cloudDone, size: 18, color: on ? LT.lime : LT.t2),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.cloudAutoTitle,
                        style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                      ),
                    ),
                    Switch(
                      key: const ValueKey('account-cloud-auto'),
                      value: on,
                      activeThumbColor: LT.bg,
                      activeTrackColor: LT.lime,
                      onChanged: (v) => LoopPrefs.instance.setCloudAutoBackup(v),
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 28),
                      child: Text(
                        status,
                        key: const ValueKey('account-cloud-status'),
                        style: LTType.inter(size: 12, color: color, height: 1.35),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('account-cloud-open'),
                      onPressed: () => CloudBackupScreen.open(context),
                      style: TextButton.styleFrom(
                        foregroundColor: LT.t1,
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
                      ),
                      child: Text(l.cloudAutoOpen),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Logged-out view: 공식 Apple/Google 브랜드 버튼 + 보일 듯 말 듯한 email login
/// 진입 ("Sign in with email"). public sign-up 은 백엔드에서 차단되어 있으므로
/// 사전 생성된 review 계정만 이 path 로 로그인 가능 — 사인업 버튼은 의도적
/// 으로 없음.
class _SignedOutView extends StatefulWidget {
  const _SignedOutView({
    required this.busyProvider,
    required this.onSocial,
    required this.onEmail,
    this.why,
    this.header = true,
  });

  /// ui-026 A (the phone's two columns): false leaves the picture and the
  /// words out (they are in the left column there).
  final bool header;

  /// biz-001: as a step of "subscribe" / "export once for free" it says why
  /// it asks (in place of the usual title and text).
  final String? why;
  final String? busyProvider;
  final void Function(String providerId) onSocial;
  final Future<bool> Function(String email, String password) onEmail;

  @override
  State<_SignedOutView> createState() => _SignedOutViewState();
}

class _SignedOutViewState extends State<_SignedOutView> {
  bool _emailOpen = false;

  @override
  Widget build(BuildContext context) {
    final busy = widget.busyProvider;
    final l = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.header) ...[
          Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: LT.border),
                ),
                child: const Center(child: Ms(LtIcons.person, size: 30, color: LT.t2)),
              ),
              const SizedBox(height: 10),
              if (widget.why == null) ...[
                Text(l.acctSignInTitle, style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1)),
                const SizedBox(height: 4),
              ],
              // 실제 제공 기능만 (M10): 로그인은 Pro 구독 / 구매 복원에 필요.
              Text(widget.why ?? l.acctSignInSub,
                  key: const ValueKey('account-sign-in-sub'),
                  textAlign: TextAlign.center, style: LTType.inter(size: 12, color: LT.t2, height: 1.4)),
            ],
          ),
          const SizedBox(height: 18),
        ],
        // 공식 브랜드 가이드라인 준수 버튼 (legacy widgets/social_sign_in_buttons.dart 재사용).
        SocialButtonBusy(
          busy: busy == 'apple',
          disabled: busy != null && busy != 'apple',
          child: AppleSignInButton(
            label: l.appleSignInCta,
            onPressed: () => widget.onSocial('apple'),
          ),
        ),
        SocialButtonBusy(
          busy: busy == 'google',
          disabled: busy != null && busy != 'google',
          child: GoogleSignInButton(
            label: l.googleSignInCta,
            onPressed: () => widget.onSocial('google'),
          ),
        ),
        const SizedBox(height: 3),
        // Discreet email login (review-only). 탭 시 email/password 폼이 열림.
        if (!_emailOpen)
          GestureDetector(
            key: const ValueKey('account-email-open'),
            behavior: HitTestBehavior.opaque,
            onTap: busy != null ? null : () => setState(() => _emailOpen = true),
            child: Container(
              // (the phone's frame: a finger's height)
              height: widget.header ? 36 : 44,
              alignment: Alignment.center,
              child: Text(l.acctSignInWithEmail,
                  style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2)),
            ),
          )
        else
          EmailLoginForm(
            busy: busy == 'email',
            onSubmit: widget.onEmail,
          ),
      ],
    );
  }
}

/// Email/password sign-in — login only, NO sign-up. Supabase
/// signInWithPassword 로 실제 인증. public sign-up 은 backend에서 비활성
/// 이므로 사전 생성된 review 계정만 통과.
class EmailLoginForm extends StatefulWidget {
  const EmailLoginForm({super.key, required this.busy, required this.onSubmit});
  final bool busy;
  final Future<bool> Function(String email, String password) onSubmit;

  @override
  State<EmailLoginForm> createState() => _EmailLoginFormState();
}

class _EmailLoginFormState extends State<EmailLoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pw = _password.text;
    if (email.isEmpty || pw.isEmpty) {
      setState(() => _error = L10n.of(context).acctEnterEmailPassword);
      return;
    }
    setState(() => _error = null);
    await widget.onSubmit(email, pw);
    // 성공 시 LoopStore._user 가 채워져 부모 sheet 가 signed-in 뷰로 재빌드.
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 4),
        _Field(controller: _email, hint: l.acctEmailHint, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 8),
        _Field(controller: _password, hint: l.acctPasswordHint, obscure: true),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(_error!, style: LTType.inter(size: 11, weight: FontWeight.w600, color: LT.danger)),
        ],
        const SizedBox(height: 10),
        GestureDetector(
          onTap: widget.busy ? null : _submit,
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: LT.lime,
              borderRadius: BorderRadius.circular(LTRadius.control),
            ),
            child: Text(widget.busy ? l.acctSigningIn : l.acctSignIn,
                style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.bg)),
          ),
        ),
        // Intentionally NO sign-up button — accounts are social-only / invite-only.
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
  });
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autocorrect: false,
      enableSuggestions: false,
      style: LTType.inter(size: 14, weight: FontWeight.w600, color: LT.t1),
      cursorColor: LT.lime,
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: LTType.inter(size: 14, color: LT.t3),
        filled: true,
        fillColor: LT.surface2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LTRadius.control),
          borderSide: const BorderSide(color: LT.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LTRadius.control),
          borderSide: const BorderSide(color: LT.lime),
        ),
      ),
    );
  }
}

/// busy / disabled 상태를 공식 브랜드 버튼 위에 입히는 얇은 wrapper.
class SocialButtonBusy extends StatelessWidget {
  const SocialButtonBusy({
    super.key,
    required this.child,
    this.busy = false,
    this.disabled = false,
  });
  final Widget child;
  final bool busy;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: busy || disabled,
      child: Opacity(
        opacity: disabled ? 0.45 : 1,
        child: Stack(
          alignment: Alignment.center,
          children: [
            child,
            if (busy)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: LT.bg),
              ),
          ],
        ),
      ),
    );
  }
}

/// ui-026 A: a row of the phone's account window (46 high; the whole row
/// takes the press). What is on the right: a spinner while [busy], [right]
/// (a switch, a mark), or an arrow.
class _PhoneAccRow extends StatelessWidget {
  const _PhoneAccRow({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
    this.subColor = LT.t3,
    this.right,
    this.onTap,
    this.busy = false,
  });
  final IconData icon;
  final String title;
  final String? sub;
  final Color subColor;
  final Widget? right;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final dim = onTap == null && !busy && right == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(LTRadius.control),
          child: Opacity(
            opacity: dim ? .55 : 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.fromLTRB(12, 1, 8, 1),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.control),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                children: [
                  Ms(icon, size: 20, color: LT.t2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                        ),
                        if (sub != null)
                          Text(
                            sub!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 11, color: subColor, height: 1.3),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: LT.lime),
                      ),
                    )
                  else if (right != null)
                    right!
                  else
                    const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Ms(LtIcons.chevronRight, size: 18, color: LT.t3),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccRow extends StatelessWidget {
  const _AccRow({
    required this.icon,
    required this.title,
    required this.sub,
    this.onTap,
    this.accent = false,
    this.busy = false,
  });
  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback? onTap;
  final bool accent;
  /// 진행 중 — trailing 에 spinner, 탭 비활성 (lock 아이콘 대신).
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null && !accent && !busy;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: disabled ? 0.55 : 1,
        child: Container(
          // at least 54; a longer note (the desktop Pro check) grows the row
          constraints: const BoxConstraints(minHeight: 54),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: accent ? LT.lime : LT.border),
          ),
          child: Row(
            children: [
              Ms(icon, size: 20, color: accent || onTap != null ? LT.lime : LT.t2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1)),
                    if (sub.isNotEmpty) Text(sub, style: LTType.inter(size: 11, color: LT.t3)),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: LT.lime),
                )
              else if (disabled)
                const Ms(LtIcons.lock, size: 16, color: LT.t3),
            ],
          ),
        ),
      ),
    );
  }
}
