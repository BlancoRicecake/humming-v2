// biz-001 D (WO-09): the automatic cloud backup's mark on a song card —
// backed up / uploading / could not be uploaded (click: try again) / changed
// on another device (click: a window that offers "get it as a new song").
// Nothing is shown while the automatic backup is not running (free account,
// signed out, switched off, a server without the cloud feature).
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../state/cloud_auto_backup.dart';
import '../state/cloud_backup.dart';
import '../state/loop_prefs.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'cloud_backup_actions.dart' show cloudErrorText;
import 'sheets/lt_modal.dart';

class SongCloudBadge extends StatelessWidget {
  const SongCloudBadge({super.key, required this.songId});
  final String songId;

  @override
  Widget build(BuildContext context) {
    final auto = CloudAutoBackup.instance;
    return ListenableBuilder(
      // (the switch too: off, the marks go at once)
      listenable: Listenable.merge([auto, LoopPrefs.instance.cloudAutoBackup]),
      builder: (context, _) {
        final state = auto.stateOf(songId);
        if (state == null) return const SizedBox.shrink();
        final l = L10n.of(context);
        final error = auto.errorOf(songId);
        final (IconData icon, Color color, String tip, VoidCallback? onTap) = switch (state) {
          CloudAutoState.done => (LtIcons.cloudDone, LT.lime, l.cloudBadgeDone, null),
          CloudAutoState.waiting => (LtIcons.cloudSync, LT.t2, l.cloudBadgeWaiting, null),
          CloudAutoState.uploading => (LtIcons.cloudSync, LT.t2, l.cloudBadgeUploading, null),
          CloudAutoState.failed => (
            LtIcons.cloudOff,
            LT.danger,
            '${error == null ? l.ltCloudFailed : cloudErrorText(l, error)}\n${l.cloudBadgeRetry}',
            () => auto.retry(songId),
          ),
          CloudAutoState.changedElsewhere => (
            LtIcons.syncProblem,
            LT.amber,
            l.cloudElsewhereTitle,
            () => showCloudElsewhereDialog(context, songId),
          ),
          // ui-026 D: its cloud copy was deleted
          CloudAutoState.notKept => (LtIcons.cloudOff, LT.t3, l.cloudBadgeNotKept, null),
          // ui-026 B (phones): "upload on Wi-Fi only" and no Wi-Fi
          CloudAutoState.waitingWifi => (LtIcons.wifi, LT.t2, l.cloudBadgeWifi, null),
        };
        final mark = Container(
          key: ValueKey('song-cloud-$songId-${state.name}'),
          width: 28,
          height: 28,
          alignment: Alignment.center,
          child: Ms(icon, size: 18, color: color),
        );
        return Tooltip(
          key: ValueKey('song-cloud-$songId'),
          message: tip,
          child: Semantics(
            label: tip,
            button: onTap != null,
            child:
                onTap == null
                    ? mark
                    : MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        key: ValueKey('song-cloud-$songId-tap'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onTap,
                        child: mark,
                      ),
                    ),
          ),
        );
      },
    );
  }
}

/// "This song was changed on another device": nothing is overwritten — the
/// other device's song can be taken as a new song, and this PC's song goes on
/// as a cloud copy of its own.
Future<void> showCloudElsewhereDialog(BuildContext context, String songId) =>
    showLtModal(context, width: 420, child: _ElsewhereDialog(songId: songId));

class _ElsewhereDialog extends StatefulWidget {
  const _ElsewhereDialog({required this.songId});
  final String songId;
  @override
  State<_ElsewhereDialog> createState() => _ElsewhereDialogState();
}

class _ElsewhereDialogState extends State<_ElsewhereDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _take() async {
    if (_busy) return;
    final l = L10n.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final song = await CloudAutoBackup.instance.takeElsewhere(widget.songId);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.ltCloudRestored(song.title))));
    } catch (e) {
      debugPrint('[cloud-auto] take failed: ${e.runtimeType}');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = cloudErrorText(l, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final CloudCopy? copy = CloudAutoBackup.instance.elsewhereOf(widget.songId);
    return Column(
      key: const ValueKey('cloud-elsewhere'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Ms(LtIcons.syncProblem, size: 22, color: LT.amber),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.cloudElsewhereTitle,
                key: const ValueKey('cloud-elsewhere-title'),
                style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l.cloudElsewhereBody,
          key: const ValueKey('cloud-elsewhere-body'),
          style: LTType.inter(size: 13, color: LT.t2, height: 1.45),
        ),
        if (copy != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: LT.border),
            ),
            child: Text(
              '${copy.title} · ${DateFormat.yMd(Localizations.localeOf(context).toLanguageTag()).add_Hm().format(copy.updatedAt.toLocal())}',
              key: const ValueKey('cloud-elsewhere-copy'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              key: const ValueKey('cloud-elsewhere-error'),
              style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.danger),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              key: const ValueKey('cloud-elsewhere-later'),
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: LT.t2),
              child: Text(l.cloudElsewhereLater),
            ),
            FilledButton(
              key: const ValueKey('cloud-elsewhere-get'),
              onPressed: _busy || copy == null ? null : _take,
              style: FilledButton.styleFrom(
                backgroundColor: LT.lime,
                foregroundColor: LT.bg,
                textStyle: LTType.inter(size: 13, weight: FontWeight.w800),
              ),
              child:
                  _busy
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: LT.bg),
                      )
                      : Text(l.cloudElsewhereGet),
            ),
          ],
        ),
      ],
    );
  }
}
