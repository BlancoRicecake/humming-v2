// ops-002 (docs/specs/ops/ops-002-update-notice.md), Windows: the line over
// the song list that says a new version is out, and the window that downloads
// and starts it. A build the feed says must update gets that window at once,
// and it cannot be closed.
//
// Both live on the song list only: the installer is never started while a
// song is open. The window of a build that must update waits until the list
// is what is on the screen: it never opens over an open song or another
// window (closing the program from there would lose what was not saved yet).
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/app_update.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'sheets/account_sheet.dart' show AccountHost;

class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  bool _requiredShown = false;
  AppUpdate? _watched;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AppUpdate.supported(defaultTargetPlatform)) return;
    // Depending on the route brings us back here when something goes over
    // this screen or comes off it: the song (or the window) that was over
    // the list is gone, now is the time.
    ModalRoute.of(context);
    final update = AppUpdate.instance;
    if (!identical(update, _watched)) {
      _watched?.removeListener(_changed);
      // (asking the website is started with the program, in main.dart)
      _watched = update..addListener(_changed);
      _changed();
    } else {
      _showRequired();
    }
  }

  @override
  void dispose() {
    _watched?.removeListener(_changed);
    super.dispose();
  }

  void _showRequired() {
    final update = _watched;
    if (!mounted || update == null || !update.required || _requiredShown) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _requiredShown || !update.required) return;
      // only over the list itself, never over an open song or another window
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      _requiredShown = true;
      showUpdateDialog(context, update: update).whenComplete(() {
        // closed after a failed update ("later"): it may be asked again
        _requiredShown = false;
      });
    });
  }

  void _changed() {
    if (!mounted) return;
    _showRequired();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final update = _watched;
    final info = update?.available;
    if (update == null || info == null || !update.showBanner) return const SizedBox.shrink();
    final l = L10n.of(context);
    final notes = info.notes(Localizations.localeOf(context).languageCode);
    return Padding(
      key: const ValueKey('update-banner'),
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: LT.surface,
          borderRadius: BorderRadius.circular(LTRadius.control),
          border: Border.all(color: LT.borderStrong),
        ),
        child: Row(
          children: [
            const Ms(Symbols.system_update_alt, size: 18, color: LT.lime),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: l.updateBannerTitle(info.version),
                      style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1, height: 1.35),
                    ),
                    if (notes != null)
                      TextSpan(
                        text: '  $notes',
                        style: LTType.inter(size: 13, color: LT.t2, height: 1.35),
                      ),
                  ],
                ),
                key: const ValueKey('update-banner-text'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('update-banner-later'),
              onPressed: update.later,
              style: TextButton.styleFrom(
                foregroundColor: LT.t2,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
              ),
              child: Text(l.updateLater),
            ),
            const SizedBox(width: 4),
            FilledButton(
              key: const ValueKey('update-banner-now'),
              onPressed: () => showUpdateDialog(context, update: update),
              style: FilledButton.styleFrom(
                backgroundColor: LT.lime,
                foregroundColor: LT.bg,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                textStyle: LTType.inter(size: 12, weight: FontWeight.w800),
              ),
              child: Text(l.updateNow),
            ),
          ],
        ),
      ),
    );
  }
}

/// The update window. It cannot be closed while this build must update, nor
/// while the installer is being fetched or started.
Future<void> showUpdateDialog(BuildContext context, {AppUpdate? update}) {
  final service = update ?? AppUpdate.instance;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'update',
    barrierColor: Colors.black.withValues(alpha: 0.65),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (_, __, ___) => _UpdateDialog(update: service),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.update});
  final AppUpdate update;

  String _megabytes(int bytes) => (bytes / (1024 * 1024)).round().toString();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: update,
      builder: (context, _) {
        final l = L10n.of(context);
        final info = update.available;
        final must = update.required;
        final stage = update.stage;
        void close() => Navigator.of(context).pop();
        final String title = must ? l.updateRequiredTitle : l.updateTitle;
        final children = <Widget>[
          Text(
            title,
            key: const ValueKey('update-title'),
            style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
          ),
          const SizedBox(height: 6),
          if (info != null)
            Text(
              l.updateSize(info.version, _megabytes(info.size)),
              key: const ValueKey('update-version'),
              style: LTType.mono(size: 12, color: LT.t2),
            ),
          const SizedBox(height: 14),
        ];
        final actions = <Widget>[];
        Widget quiet(String key, String label, VoidCallback onTap) => TextButton(
          key: ValueKey(key),
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: LT.t2,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            textStyle: LTType.inter(size: 13, weight: FontWeight.w700),
          ),
          child: Text(label),
        );
        Widget primary(String key, String label, VoidCallback onTap) => FilledButton(
          key: ValueKey(key),
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: LT.lime,
            foregroundColor: LT.bg,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            textStyle: LTType.inter(size: 13, weight: FontWeight.w800),
          ),
          child: Text(label),
        );
        Widget body(String key, String text, {Color color = LT.t2}) => Text(
          text,
          key: ValueKey(key),
          style: LTType.inter(size: 13, color: color, height: 1.5),
        );

        switch (stage) {
          case UpdateStage.idle:
            final notes = info?.notes(Localizations.localeOf(context).languageCode);
            if (must) children.addAll([body('update-required-body', l.updateRequiredBody), const SizedBox(height: 8)]);
            if (notes != null) children.addAll([body('update-notes', notes, color: LT.t1), const SizedBox(height: 8)]);
            children.add(body('update-body', l.updateDialogBody));
            actions.addAll([
              if (must)
                quiet('update-quit', l.updateQuit, () => update.quitProgram())
              else
                quiet('update-later', l.updateLater, close),
              if (info != null) primary('update-start', l.updateNow, update.install),
            ]);
          case UpdateStage.downloading:
            final percent = (update.progress * 100).floor();
            children.addAll([
              ClipRRect(
                borderRadius: BorderRadius.circular(LTRadius.pill),
                child: LinearProgressIndicator(
                  key: const ValueKey('update-progress'),
                  value: update.progress,
                  minHeight: 6,
                  color: LT.lime,
                  backgroundColor: LT.surface3,
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: body('update-status', l.updateDownloading(percent)),
              ),
            ]);
            actions.add(quiet('update-cancel', l.cancel, update.cancel));
          case UpdateStage.verifying:
            children.add(body('update-status', l.updateVerifying));
          case UpdateStage.starting:
            children.add(body('update-status', l.updateStarting, color: LT.t1));
          case UpdateStage.failed:
            children.add(
              Semantics(
                liveRegion: true,
                child: body(
                  'update-failed',
                  switch (update.failure) {
                    UpdateFailure.damaged => l.updateFailDamaged,
                    UpdateFailure.start => l.updateFailStart,
                    _ => l.updateFailDownload,
                  },
                  color: LT.t1,
                ),
              ),
            );
            // the way out by hand, on a line of its own under the words
            children.addAll([
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('update-web'),
                  onPressed: () => AccountHost.openUrl(kDownloadPageUri),
                  style: TextButton.styleFrom(
                    foregroundColor: LT.lime,
                    minimumSize: const Size(0, 36),
                    padding: EdgeInsets.zero,
                    textStyle: LTType.inter(size: 13, weight: FontWeight.w700),
                  ),
                  child: Text(l.updateFromWeb),
                ),
              ),
            ]);
            actions.addAll([
              if (must) ...[
                quiet('update-quit', l.updateQuit, () => update.quitProgram()),
                // an update that cannot be had must not keep anyone out
                quiet('update-waive', l.updateLater, () {
                  update.waive();
                  close();
                }),
              ] else
                quiet('update-close', l.close, () {
                  update.reset();
                  close();
                }),
              primary('update-retry', l.retry, () {
                update.reset();
                update.install();
              }),
            ]);
        }

        return PopScope(
          // Esc / back closes it only when "later" would
          canPop: !must && !update.busy,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Material(
                key: const ValueKey('update-dialog'),
                color: LT.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LTRadius.sheet),
                  side: const BorderSide(color: LT.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...children,
                      if (actions.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        // long words (other languages, large text) wrap
                        Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: actions,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
