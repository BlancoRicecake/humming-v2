import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/auth_service.dart' show signInFirst;
import '../../services/product_analytics.dart';
import '../theme/tokens.dart';

/// Shown before the demos until the library contains the user's own work.
/// The line under the title. Where the program starts signed in (biz-002,
/// Windows) it does not say "no sign-in needed".
String firstSongHint(L10n l) =>
    signInFirst(defaultTargetPlatform) ? l.ltFirstSongHintSignedIn : l.ltFirstSongHint;

class FirstSongCard extends StatefulWidget {
  const FirstSongCard({super.key, required this.onStart, this.desktop = false, this.compact = false});
  final VoidCallback onStart;

  /// ui-024 A: the phone's card is as high as a song card (150): the title
  /// and the button, no lines between them.
  final bool compact;

  /// ui-006 A: on desktop the button opens the three-way "new song" window,
  /// so it says "start a new song" (the phone goes straight to humming).
  final bool desktop;

  @override
  State<FirstSongCard> createState() => _FirstSongCardState();
}

class _FirstSongCardState extends State<FirstSongCard> {
  @override
  void initState() {
    super.initState();
    ProductAnalytics.instance.track(ProductEvent.firstSongPromptViewed);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Container(
      key: const ValueKey('first-song-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LT.lime.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(LTRadius.card),
        border: Border.all(color: LT.lime),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.ltFirstSongTitle,
            maxLines: widget.compact ? 2 : null,
            overflow: widget.compact ? TextOverflow.ellipsis : null,
            style: const TextStyle(
              color: LT.t1,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (!widget.compact) ...[
            const SizedBox(height: 8),
            Text(
              firstSongHint(l),
              style: const TextStyle(color: LT.t2, fontSize: 11, height: 1.4),
            ),
          ],
          const Spacer(),
          FilledButton.icon(
            key: const ValueKey('first-song-start'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // (a bare TextStyle here would drop the typeface)
              textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
            ),
            onPressed: widget.onStart,
            icon: Icon(widget.desktop ? Icons.add : Icons.mic, size: 18),
            label: Text(widget.desktop ? l.firstSongCardCta : l.ltGuidedStart),
          ),
        ],
      ),
    );
  }
}
