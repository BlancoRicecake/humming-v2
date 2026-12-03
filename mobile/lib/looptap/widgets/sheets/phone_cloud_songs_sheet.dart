// ui-026 C (PWO-07, docs/specs/ui/ui-026-phone-account-cloud.md): the
// phone's "get songs from the cloud". What screens/cloud_backup_screen.dart
// does (the account's cloud copies; a copy always comes as a NEW song; a
// copy can be deleted from the cloud), drawn in the landscape frame: two
// columns of songs, "Get" on the ones this device does not have, "On this
// device" on the ones it has. Opening it reads; it never uploads.
//
// The desktop keeps the screen.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../models/loop_models.dart';
import '../../state/cloud_backup.dart';
import '../../state/loop_store.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../cloud_backup_actions.dart';
import 'paywall_sheet.dart';
import 'phone_sheet.dart';

/// Opens the window. [api] (tests): the cloud for the signed-in account;
/// otherwise the app's own ([cloudApi]).
Future<void> showPhoneCloudSongs(BuildContext context, {CloudBackupApi? api}) =>
    showPhoneSheet<void>(context, label: 'cloud songs', builder: (_) => PhoneCloudSongsSheet(api: api));

class PhoneCloudSongsSheet extends StatefulWidget {
  const PhoneCloudSongsSheet({super.key, this.api});
  final CloudBackupApi? api;

  @override
  State<PhoneCloudSongsSheet> createState() => _PhoneCloudSongsSheetState();
}

typedef _Data =
    ({
      int used,
      int quota,
      List<CloudCopy> copies,
      Set<String> here, // the cloud project ids a song on this device is linked to
    });

class _PhoneCloudSongsSheetState extends State<PhoneCloudSongsSheet> {
  // bound to the account signed in when the window opened: another account
  // only gets the "account changed" notice, never this account's list
  CloudBackupApi? _api;
  Future<_Data>? _data;
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? cloudApi();
    if (_api != null) _data = _start();
  }

  // (the FutureBuilder shows a failure; marked handled here so one that
  // fails before the next frame is not an uncaught error)
  Future<_Data> _start() => _load(context.read<LoopStore>().songs)..ignore();

  Future<_Data> _load(List<Song> songs) async {
    final api = _api!;
    final u = await api.usage();
    final copies = await api.list();
    final links = await CloudLinks.load(api.owner);
    final ids = {for (final s in songs) s.id};
    return (
      used: u.used,
      quota: u.quota,
      copies: copies,
      here: {
        for (final e in links.entries)
          if (ids.contains(e.key)) e.value.projectId,
      },
    );
  }

  void _reload() {
    if (_api == null) return;
    final next = _start();
    setState(() {
      _data = next;
    });
  }

  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    String message;
    try {
      message = await action();
    } catch (e) {
      message = mounted ? cloudErrorText(L10n.of(context), e) : '';
    }
    if (!mounted) return;
    final next = _start();
    setState(() {
      _busy = false;
      _status = message;
      _data = next;
    });
  }

  Future<void> _get(CloudCopy copy) => _run(() async {
    final l = L10n.of(context);
    final res = await restoreCopy(_api!, context.read<LoopStore>(), copy);
    return [l.ltCloudRestored(res.song.title), if (!copy.audioIncluded) l.ltCloudRestoredNoAudio].join('\n');
  });

  /// A song this device already has: once more only when asked for.
  Future<void> _getAgain(CloudCopy copy) async {
    final l = L10n.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            key: const ValueKey('cloud-again-confirm'),
            backgroundColor: LT.surface,
            title: Text(copy.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            content: Text(l.cloudSongsAgain),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
              TextButton(
                key: const ValueKey('cloud-again-yes'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.cloudSongsGet),
              ),
            ],
          ),
    );
    if (ok == true && mounted) await _get(copy);
  }

  Future<void> _delete(CloudCopy copy) async {
    final l = L10n.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            key: const ValueKey('cloud-delete-confirm'),
            backgroundColor: LT.surface,
            title: Text(l.ltCloudDeleteTitle(copy.title)),
            content: Text(l.ltCloudDeleteBody),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
              TextButton(
                key: const ValueKey('cloud-delete-yes'),
                style: TextButton.styleFrom(foregroundColor: LT.danger),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.ltCloudDeleteYes),
              ),
            ],
          ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await deleteCopy(_api!, copy.projectId);
      return l.ltCloudDeleted;
    });
  }

  static String _mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  /// One thing to say in the middle of the window, with one button under it.
  Widget _message(String key, String text, {String? action, String? actionKey, VoidCallback? onAction}) => Padding(
    key: ValueKey(key),
    padding: const EdgeInsets.fromLTRB(24, 36, 24, 12),
    child: Column(
      children: [
        Text(text, textAlign: TextAlign.center, style: LTType.inter(size: 13, color: LT.t1, height: 1.4)),
        if (action != null) ...[
          const SizedBox(height: 12),
          FilledButton(
            key: ValueKey(actionKey!),
            onPressed: onAction,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(action),
          ),
        ],
      ],
    ),
  );

  /// [width]: the row's (the button takes at most 45 % of it).
  Widget _song(L10n l, CloudCopy c, bool here, String locale, double width) {
    final actionMax = width * .45;
    final meta = [
      DateFormat.MMMd(locale).add_Hm().format(c.updatedAt.toLocal()),
      _mb(c.sizeBytes),
      if (c.audioIncluded && c.takes > 0) l.cloudSongsTakes(c.takes),
    ].join(' · ');
    // on this device already: once more only when asked for
    Widget hereButton() => TextButton.icon(
      key: ValueKey('cloud-here-${c.projectId}'),
      onPressed: _busy ? null : () => _getAgain(c),
      style: TextButton.styleFrom(
        foregroundColor: LT.t2,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: LTType.inter(size: 11.5, weight: FontWeight.w700),
      ),
      icon: const Ms(LtIcons.check, size: 15, color: LT.t2),
      label: Text(l.cloudSongsHere),
    );
    Widget getButton() => FilledButton.icon(
      key: ValueKey('cloud-get-${c.projectId}'),
      onPressed: _busy ? null : () => _get(c),
      style: FilledButton.styleFrom(
        backgroundColor: LT.lime,
        foregroundColor: LT.bg,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: LTType.inter(size: 12.5, weight: FontWeight.w800),
      ),
      icon: const Ms(LtIcons.download, size: 16, color: LT.bg),
      label: Text(l.cloudSongsGet),
    );
    return Container(
      key: ValueKey('cloud-copy-${c.projectId}'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.control),
        border: Border.all(color: LT.border),
      ),
      child: Row(
        children: [
          const Ms(LtIcons.musicNote, size: 18, color: LT.lime),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                ),
                Text(
                  meta,
                  key: ValueKey('cloud-meta-${c.projectId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 11, color: LT.t3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // (at the right end; in a narrow column the button gets smaller
          // rather than push the name out)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: actionMax),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: here ? hereButton() : getButton(),
            ),
          ),
          PhoneSheetIcon(
            key: ValueKey('cloud-delete-${c.projectId}'),
            icon: LtIcons.delete,
            tooltip: l.ltCloudDelete,
            onTap: _busy ? null : () => _delete(c),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final store = context.watch<LoopStore>();
    final locale = Localizations.localeOf(context).toString();
    final api = _api;
    final switched = api?.ownerChanged ?? false;
    return FutureBuilder<_Data>(
      future: api == null || switched ? null : _data,
      builder: (context, snap) {
        final d = snap.data;
        final Widget body;
        if (switched) {
          body = _message('cloud-account-changed', l.ltCloudAccountChanged);
        } else if (api == null) {
          body = _message('cloud-signed-out', l.ltCloudSignIn);
        } else if (snap.hasError) {
          body = _message(
            'cloud-failed',
            cloudErrorText(l, snap.error!),
            action: l.ltCloudRetry,
            actionKey: 'cloud-retry',
            onAction: _reload,
          );
        } else if (d == null) {
          body = const Padding(
            key: ValueKey('cloud-loading'),
            padding: EdgeInsets.only(top: 60),
            child: Center(child: CircularProgressIndicator(color: LT.lime)),
          );
        } else {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // without Pro: nothing new goes up; getting and deleting work
              if (!store.proActive)
                Container(
                  key: const ValueKey('cloud-pro-note'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                  decoration: BoxDecoration(
                    color: LT.lime.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(LTRadius.control),
                    border: Border.all(color: LT.lime.withValues(alpha: .4)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(l.ltCloudProNote, style: LTType.inter(size: 12, color: LT.t1, height: 1.35)),
                      ),
                      TextButton(
                        key: const ValueKey('cloud-pro-action'),
                        onPressed: () => showPaywallSheet(context, trigger: PaywallTrigger.upgrade),
                        style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                        child: Text(l.ltCloudProAction),
                      ),
                    ],
                  ),
                ),
              if (d.copies.isEmpty)
                _message('cloud-empty', l.ltCloudEmpty)
              else
                // two columns of songs, filled row by row
                LayoutBuilder(
                  builder: (context, box) {
                    const gap = 8.0;
                    final width = (box.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final c in d.copies)
                          SizedBox(width: width, child: _song(l, c, d.here.contains(c.projectId), locale, width)),
                      ],
                    );
                  },
                ),
            ],
          );
        }
        return PhoneSheet.single(
          key: const ValueKey('cloud-songs'),
          title: l.acctCloudSongs,
          sub:
              d == null
                  ? null
                  : '${l.acctCloudSongsCount(d.copies.length)} · ${l.ltCloudUsage(_mb(d.used), _mb(d.quota))}',
          onBack: () => Navigator.of(context).maybePop(),
          under:
              _busy
                  ? const LinearProgressIndicator(key: ValueKey('cloud-busy'), minHeight: 2, color: LT.lime)
                  : _status == null
                  ? null
                  : Semantics(
                    liveRegion: true,
                    child: Text(
                      _status!,
                      key: const ValueKey('cloud-status'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12, weight: FontWeight.w600, color: LT.t1, height: 1.35),
                    ),
                  ),
          body: body,
        );
      },
    );
  }
}
