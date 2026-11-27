// biz-001 A.4 (WO-09, Windows): a strip over the song list while the
// account's Pro could not be checked. As long as the saved verdict stands in
// it says for how many more days; once a week has passed without the server
// it says why the app is on the free plan. "Check again" asks the server.
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/iap_types.dart' show usesWebCheckout;
import '../state/loop_store.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';

class ProOfflineBanner extends StatefulWidget {
  const ProOfflineBanner({super.key});

  @override
  State<ProOfflineBanner> createState() => _ProOfflineBannerState();
}

class _ProOfflineBannerState extends State<ProOfflineBanner> {
  bool _checking = false;

  Future<void> _retry(LoopStore store) async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await store.refreshSubscription();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!usesWebCheckout(defaultTargetPlatform)) return const SizedBox.shrink();
    final store = context.watch<LoopStore>();
    final days = store.proOfflineDaysLeft;
    final lapsed = store.proOfflineLapsed;
    if (days == null && !lapsed) return const SizedBox.shrink();
    final l = L10n.of(context);
    return Padding(
      key: const ValueKey('pro-offline-banner'),
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: LT.amber.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(LTRadius.control),
          border: Border.all(color: LT.amber.withValues(alpha: .7)),
        ),
        child: Row(
          children: [
            const Ms(LtIcons.wifi, size: 18, color: LT.amber),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                days != null ? l.proOfflineLeft(days) : l.proOfflineLapsed,
                key: const ValueKey('pro-offline-text'),
                style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1, height: 1.35),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('pro-offline-retry'),
              onPressed: _checking ? null : () => _retry(store),
              style: OutlinedButton.styleFrom(
                foregroundColor: LT.t1,
                backgroundColor: LT.surface2,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                side: const BorderSide(color: LT.border),
                textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
              ),
              child:
                  _checking
                      ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: LT.t2),
                      )
                      : Text(l.proOfflineRetry),
            ),
          ],
        ),
      ),
    );
  }
}
