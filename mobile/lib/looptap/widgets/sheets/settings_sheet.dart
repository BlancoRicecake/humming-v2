// LoopTap — Settings sheet (README §3). Metronome / Haptics toggles (persisted
// via LoopPrefs), Language segmented (ko/en via the shared LocaleService),
// Legal & Policies (privacy / terms / refund + open-source + contact), About.
//
// Only the Settings detail text + legal docs are localized (per product call);
// the rest of the LoopTap DAW UI stays English.
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:provider/provider.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../screens/legal_doc_screen.dart';
import '../../../services/iap_service.dart' show manageSubscriptionUri;
import '../../../services/locale_service.dart';
import '../../../services/product_analytics.dart';
import '../../app.dart' show rootMessengerKey;
import '../../state/loop_prefs.dart';
import '../../state/loop_store.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../../announcements/announcement_widgets.dart';
import '../policy_notice.dart';
import '../../screens/cloud_backup_screen.dart';
import '../../state/cloud_backup.dart' show kCloudBackupEnabled;
import '../project_backup_actions.dart';
import 'lt_modal.dart';
import 'export_library_screen.dart';
import '../../../services/app_update.dart';
import '../support_mail.dart';
import '../update_notice.dart';

/// Support contact — same address published in the legal docs.
/// [desktop] (ui-013 C): no haptics, no "Exported files", no "Open backup"
/// (that one is on the song list), and the five legal documents sit behind
/// one "Terms and policies" row.
Future<void> showSettingsSheet(BuildContext context, {bool desktop = false}) {
  return showLtModal(context, width: 400, child: _SettingsSheet(desktop: desktop));
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({this.desktop = false});
  final bool desktop;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late bool _metro = LoopPrefs.instance.metro.value;
  late bool _haptics = LoopPrefs.instance.haptics.value;
  late bool _analytics = LoopPrefs.instance.analyticsEnabled.value;
  late int _vocalLatencyMs = LoopPrefs.instance.vocalLatencyMs.value;

  /// ui-013 C (desktop): the list shows the legal documents.
  bool _legal = false;

  void _setMetro(bool v) {
    setState(() => _metro = v);
    LoopPrefs.instance.setMetro(v);
  }

  void _setHaptics(bool v) {
    setState(() => _haptics = v);
    LoopPrefs.instance.setHaptics(v);
  }

  void _setAnalytics(bool v) {
    setState(() => _analytics = v);
    LoopPrefs.instance.setAnalyticsEnabled(v);
    ProductAnalytics.instance.setConsent(v);
  }

  void _setVocalLatencyMs(int v) {
    final next = v.clamp(0, 250).toInt();
    setState(() => _vocalLatencyMs = next);
    LoopPrefs.instance.setVocalLatencyMs(next);
  }

  void _setLang(int i) {
    LocaleService.instance.setLocale(Locale(i == 0 ? 'ko' : 'en'));
  }

  Future<void> _contact() => openSupportMail(context);

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final desktop = widget.desktop;
    // null (system default) falls back to the Korean segment.
    final langIdx =
        LocaleService.instance.selected.value?.languageCode == 'en' ? 1 : 0;
    Widget heading(String text) => Expanded(
      child: Text(
        text,
        style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
      ),
    );
    final close = IconBtn(
      icon: LtIcons.close,
      tooltip: desktop ? l.close : 'Close',
      onTap: () => Navigator.of(context).pop(),
    );
    final metro = _Row(
      icon: LtIcons.straighten,
      title: l.ltSettingsMetronome,
      sub: l.ltSettingsMetronomeSub,
      right: _MiniSwitch(on: _metro, onChanged: _setMetro),
    );
    final haptics = _Row(
      icon: LtIcons.vibration,
      title: l.ltSettingsHaptics,
      sub: l.ltSettingsHapticsSub,
      right: _MiniSwitch(on: _haptics, onChanged: _setHaptics),
    );
    final analytics = _Row(
      icon: LtIcons.privacyTip,
      title: l.ltSettingsAnalytics,
      sub: l.ltSettingsAnalyticsSub,
      right: _MiniSwitch(on: _analytics, onChanged: _setAnalytics),
    );
    final vocalSync = _Row(
      icon: LtIcons.timer,
      title: l.ltSettingsVocalSync,
      sub: l.ltSettingsVocalSyncSub,
      right: _LatencyStepper(
        value: _vocalLatencyMs,
        onChanged: _setVocalLatencyMs,
      ),
    );
    final announcements = _Row(
      key: const ValueKey('settings-announcements'),
      icon: Icons.campaign_outlined,
      title: l.annTitle,
      sub: l.annSettingsSub,
      onTap: () => AnnouncementCenterScreen.open(context),
    );
    final files = _Row(
      icon: LtIcons.iosShare,
      title: l.ltFilesTitle,
      onTap: () => showExportLibrary(context),
    );
    final cloud =
        kCloudBackupEnabled
            ? _Row(
              key: const ValueKey('settings-cloud-backup'),
              icon: Icons.cloud_outlined,
              title: l.ltCloudTitle,
              sub: l.ltCloudSettingsSub,
              onTap: () => CloudBackupScreen.open(context),
            )
            : null;
    final openBackup = _Row(
      key: const ValueKey('settings-open-backup'),
      icon: LtIcons.openBackup,
      title: l.ltBackupOpen,
      sub: l.ltBackupOpenSub,
      onTap: () {
        // the sheet closes; the picker and its message belong to the
        // screen below (the navigator's context outlives the sheet)
        final host = Navigator.of(context).context;
        Navigator.of(context).pop();
        openBackupAsNewSong(host);
      },
    );
    final language = _Row(
      icon: LtIcons.translate,
      title: l.menuLanguage,
      right: _Segmented(
        options: const ['한국어', 'EN'],
        index: langIdx,
        onChanged: _setLang,
      ),
    );
    final legalDocs = <Widget>[
      _Row(
        key: const ValueKey('settings-legal-notice'),
        icon: LtIcons.info,
        title: l.policyNoticeTitle,
        sub: l.policyNoticeEffective(policyEffectiveDate),
        onTap: () => showPolicyNotice(context),
      ),
      _Row(
        key: const ValueKey('settings-legal-privacy'),
        icon: LtIcons.privacyTip,
        title: l.privacyTitle,
        onTap: () => LegalDocScreen.open(context, LegalDoc.privacy),
      ),
      _Row(
        key: const ValueKey('settings-legal-terms'),
        icon: LtIcons.description,
        title: l.termsTitle,
        onTap: () => LegalDocScreen.open(context, LegalDoc.terms),
      ),
      _Row(
        key: const ValueKey('settings-legal-refund'),
        icon: LtIcons.receiptLong,
        title: l.refundScreenTitle,
        onTap: () => LegalDocScreen.open(context, LegalDoc.refund),
      ),
      _Row(
        key: const ValueKey('settings-legal-licenses'),
        icon: LtIcons.code,
        title: l.ltSettingsOpenSource,
        onTap:
            () => showLicensePage(
              context: context,
              applicationName: 'HumTrack',
            ),
      ),
    ];
    final contact = _Row(
      icon: LtIcons.mail,
      title: l.ltSettingsContact,
      sub: kSupportEmail,
      onTap: _contact,
    );
    final about = _Row(
      icon: LtIcons.info,
      title: l.ltSettingsAbout,
      sub: l.ltSettingsAboutSub,
    );

    // ui-013 C: "Terms and policies" swaps the list for the five documents
    // (the same window; ← goes back)
    if (desktop && _legal) {
      return Column(
        key: const ValueKey('settings-legal-list'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconBtn(
                key: const ValueKey('settings-legal-back'),
                icon: LtIcons.arrowBack,
                tooltip: l.ltEditorBack,
                onTap: () => setState(() => _legal = false),
              ),
              const SizedBox(width: 8),
              heading(l.settingsLegal),
              close,
            ],
          ),
          const SizedBox(height: 16),
          ...legalDocs,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [heading(l.ltSettingsTitle), close],
        ),
        const SizedBox(height: 16),
        if (desktop) ...[
          metro,
          vocalSync,
          language,
          announcements,
          analytics,
          if (cloud != null) cloud,
          _Row(
            key: const ValueKey('settings-legal'),
            icon: LtIcons.description,
            title: l.settingsLegal,
            onTap: () => setState(() => _legal = true),
          ),
          contact,
          // ops-002: which version this is, and the update when there is one
          if (AppUpdate.supported(defaultTargetPlatform)) const _VersionRow(),
        ] else ...[
          metro,
          haptics,
          analytics,
          vocalSync,
          announcements,
          files,
          if (cloud != null) cloud,
          openBackup,
          language,
          const SizedBox(height: 6),
          _SectionLabel(l.ltSettingsLegalSection),
          ...legalDocs,
          contact,
        ],
        const SizedBox(height: 6),
        about,
        // 회원 탈퇴 — 로그인된 사용자에게만, 작게 + 차분하게 맨 아래.
        if (context.watch<LoopStore>().isSignedIn) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () => _confirmDelete(context),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
              ),
              child: Text(
                l.ltSettingsDeleteAccount,
                style: LTType.inter(
                  size: 11,
                  weight: FontWeight.w600,
                  color: LT.t3,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// App Store / Google Play 구독 관리 페이지 (M9). 계정 삭제는 스토어 구독을
  /// 해지하지 않으므로, 사용자가 직접 해지할 수 있게 링크를 연다.
  Future<void> _openManageSubscription(LoopStore store) async {
    final uri = manageSubscriptionUri(
      isIOS: Platform.isIOS || Platform.isMacOS,
      productId: store.proProductId,
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  String _deleteErrorText(L10n l, DeleteAccountError e) => switch (e.kind) {
    DeleteAccountFailure.notSignedIn => l.acctDeleteNotSignedIn,
    DeleteAccountFailure.rejected => l.acctDeleteRejected(e.code ?? 0),
    DeleteAccountFailure.network => l.acctDeleteNetwork,
  };

  Future<void> _confirmDelete(BuildContext context) async {
    final l = L10n.of(context);
    final store = context.read<LoopStore>();
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder:
          (dctx) => AlertDialog(
            backgroundColor: LT.surface,
            title: Text(
              l.ltSettingsDeleteAccountConfirmTitle,
              style: LTType.inter(
                size: 16,
                weight: FontWeight.w800,
                color: LT.danger,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.ltSettingsDeleteAccountConfirmBody,
                  style: LTType.inter(size: 13, color: LT.t1),
                ),
                const SizedBox(height: 10),
                // M9: 구독은 계정 삭제로 해지되지 않는다 — 스토어에서 별도 해지.
                Text(
                  l.withdrawHint,
                  style: LTType.inter(size: 12, color: LT.t2, height: 1.4),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openManageSubscription(store),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    icon: const Ms(
                      LtIcons.receiptLong,
                      size: 16,
                      color: LT.lime,
                    ),
                    label: Text(
                      l.accountMenuManage,
                      style: LTType.inter(
                        size: 13,
                        weight: FontWeight.w700,
                        color: LT.lime,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(false),
                child: Text(
                  l.cancel,
                  style: LTType.inter(
                    size: 14,
                    weight: FontWeight.w700,
                    color: LT.t3,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(true),
                child: Text(
                  l.delete,
                  style: LTType.inter(
                    size: 14,
                    weight: FontWeight.w800,
                    color: LT.danger,
                  ),
                ),
              ),
            ],
          ),
    );
    if (ok != true) return;
    final err = await store.deleteAccount();
    if (!mounted) return;
    final msg =
        err == null
            ? (store.accountDeletionPending
                ? l.ltSettingsDeleteAccountPending
                : l.ltSettingsDeleteAccountDone)
            : l.ltSettingsDeleteAccountFailed(_deleteErrorText(l, err));
    if (err == null) {
      Navigator.of(this.context).pop(); // settings sheet 닫기
    }
    rootMessengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: LT.surface2,
          content: Text(msg, style: LTType.inter(size: 13, color: LT.t1)),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }
}

/// ops-002 (Windows): the version, what the last check said, and the way to
/// check again or to update.
class _VersionRow extends StatefulWidget {
  const _VersionRow();

  @override
  State<_VersionRow> createState() => _VersionRowState();
}

class _VersionRowState extends State<_VersionRow> {
  late final Future<String> _version = appVersionText();

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final update = AppUpdate.instance;
    return FutureBuilder<String>(
      future: _version,
      builder: (context, snap) => ListenableBuilder(
        listenable: update,
        builder: (context, _) {
          final version = snap.data ?? '';
          final info = update.available;
          final sub =
              update.checking
                  ? l.updateChecking(version)
                  : info != null
                  ? l.updateAvailableSub(version, info.version)
                  : switch (update.lastCheckOk) {
                    true => l.updateUpToDate(version),
                    false => l.updateCheckFailed(version),
                    null => version,
                  };
          return _Row(
            key: const ValueKey('settings-version'),
            icon: LtIcons.info,
            title: l.settingsVersion,
            sub: sub,
            right: Text(
              info != null ? l.updateNow : l.updateCheck,
              key: const ValueKey('settings-version-action'),
              style: LTType.inter(
                size: 12,
                weight: FontWeight.w700,
                color: info != null ? LT.lime : LT.t2,
              ),
            ),
            onTap:
                update.checking
                    ? null
                    : info != null
                    ? () => showUpdateDialog(context, update: update)
                    : () => update.check(),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: LTType.mono(size: 10, weight: FontWeight.w700, color: LT.t3),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
    this.right,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String? sub;
  final Widget? right;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: LTType.inter(size: 13, weight: FontWeight.w700)),
        if (sub != null)
          Text(sub!, style: LTType.inter(size: 11, color: LT.t3)),
      ],
    );
    final row = Container(
      constraints: const BoxConstraints(minHeight: 52),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.control),
        border: Border.all(color: LT.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              right != null &&
              (constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(13) > 18);
          final heading = Row(
            children: [
              Ms(icon, size: 20, color: LT.t2),
              const SizedBox(width: 12),
              Expanded(child: words),
              if (!stacked && right != null) ...[
                const SizedBox(width: 8),
                right!,
              ],
              if (onTap != null && right == null)
                const Ms(LtIcons.chevronRight, size: 16, color: LT.t3),
            ],
          );
          return stacked
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: right!),
                ],
              )
              : heading;
        },
      ),
    );
    if (onTap == null) {
      return right is _MiniSwitch ? MergeSemantics(child: row) : row;
    }
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}

class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Switch(value: on, onChanged: onChanged);
}

class _LatencyStepper extends StatelessWidget {
  const _LatencyStepper({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconBtn(
          icon: LtIcons.remove,
          size: 28,
          tooltip: L10n.of(context).ltVocalEditorEarlier,
          onTap: () => onChanged(value - 10),
        ),
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(11) * 6,
          child: Text(
            '${value}ms',
            textAlign: TextAlign.center,
            style: LTType.mono(size: 11, weight: FontWeight.w700, color: LT.t2),
          ),
        ),
        IconBtn(
          icon: LtIcons.add,
          size: 28,
          tooltip: L10n.of(context).ltVocalEditorLater,
          onTap: () => onChanged(value + 10),
        ),
      ],
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.index,
    required this.onChanged,
  });
  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var i = 0; i < options.length; i++)
        ChoiceChip(
          label: Text(options[i]),
          selected: index == i,
          onSelected: (_) => onChanged(i),
        ),
    ],
  );
}
