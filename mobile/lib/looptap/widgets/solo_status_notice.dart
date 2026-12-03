import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../music/solo_status.dart';
import '../theme/tokens.dart';

class SoloStatusNotice extends StatelessWidget {
  const SoloStatusNotice({
    super.key,
    required this.issues,
    this.onOpenVelocity,
  });
  final List<SoloStatus> issues;
  final ValueChanged<String>? onOpenVelocity;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    String reason(SoloStatus s) => switch (s.issue) {
      SoloIssue.muted => L10n.of(context).soloIssueMuted,
      SoloIssue.zeroVolume => L10n.of(context).soloIssueZeroVolume,
      SoloIssue.noNotes =>
        L10n.of(context).soloIssueNoNotes,
      SoloIssue.veryQuiet =>
        // (ui-027 A: the desktop's words: "강약", not "세기")
        L10n.of(context).soloIssueVeryQuiet(s.minVelocity ?? 0, s.maxVelocity ?? 0),
    };
    final message = issues.map((s) => '${s.label}: ${reason(s)}').join('\n');
    final quiet =
        issues.where((s) => s.issue == SoloIssue.veryQuiet).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Tooltip(
        message: message,
        child: Container(
          key: const ValueKey('solo-status-notice'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: LT.t2),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: LT.t2),
                ),
              ),
              if (quiet != null && onOpenVelocity != null)
                TextButton(
                  key: const ValueKey('solo-open-velocity'),
                  onPressed: () => onOpenVelocity!(quiet.id),
                  child: Text(
                    L10n.of(context).soloOpenVelocity,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
