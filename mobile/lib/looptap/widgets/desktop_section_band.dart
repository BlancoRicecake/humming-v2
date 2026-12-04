// DesktopSoloHeader (ui-001 stage 2): the desktop Solo controls. It replaces
// AuditionBar's Solo part and SoloStatusNotice on desktop: shown only while a
// Solo is active, with the same compare / clear handlers and the quiet-Solo
// warning as an icon tooltip (click = 강약 보기).
//
// (The ui-001 DesktopSectionBand that lived here is gone: ui-008 gave the
// arrange view its own SongSectionBand, ui-009 made the edit view's track
// list a thin one without a band.)
import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../music/solo_status.dart';
import '../layout_mode.dart';
import '../theme/tokens.dart';
import 'touch_target.dart';

/// Solo controls for the desktop track header (only while a Solo is active).
class DesktopSoloHeader extends StatelessWidget {
  const DesktopSoloHeader({
    super.key,
    required this.soloCount,
    required this.bypassSolo,
    required this.issues,
    required this.enabled,
    required this.onCompare,
    required this.onClear,
    this.onOpenVelocity,
  });

  final int soloCount;
  final bool bypassSolo, enabled;
  final List<SoloStatus> issues;
  final VoidCallback onCompare, onClear;
  final ValueChanged<String>? onOpenVelocity;

  static String reason(L10n l, SoloStatus s) => switch (s.issue) {
    SoloIssue.muted => l.soloIssueMuted,
    SoloIssue.zeroVolume => l.soloIssueZeroVolume,
    SoloIssue.noNotes => l.soloIssueNoNotes,
    SoloIssue.veryQuiet => l.soloIssueVeryQuiet(
      s.minVelocity ?? 0,
      s.maxVelocity ?? 0,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final quiet =
        issues.where((s) => s.issue == SoloIssue.veryQuiet).firstOrNull;
    final message = issues.map((s) => '${s.label}: ${reason(l, s)}').join('\n');
    Widget link(String key, String text, VoidCallback? onTap, Color color) =>
        GestureDetector(
          key: ValueKey(key),
          // (ui-029 B: on a tablet the words take a finger: wider, and the
          // header's whole height)
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: LayoutMode.touch ? 8 : 0),
            child: Text(
              text,
              maxLines: 1,
              style: LTType.inter(
                size: 10,
                weight: FontWeight.w800,
                color: enabled ? color : LT.t3,
                height: 1,
              ),
            ),
          ),
        );
    return TouchBand(child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        key: const ValueKey('desktop-solo-header'),
        mainAxisSize: MainAxisSize.min,
        children: [
          link(
            'audition-compare',
            bypassSolo ? l.soloCompareBack : l.soloCompareFull(soloCount),
            onCompare,
            bypassSolo ? LT.t1 : LT.lime,
          ),
          const SizedBox(width: 8),
          link('audition-clear-solo', l.soloClear, onClear, LT.t2),
          if (issues.isNotEmpty) ...[
            const SizedBox(width: 6),
            Tooltip(
              message:
                  quiet != null && onOpenVelocity != null
                      ? '$message\n${l.soloIssueOpenHint}'
                      : message,
              child: GestureDetector(
                key: const ValueKey('solo-status-notice'),
                onTap:
                    quiet != null && onOpenVelocity != null
                        ? () => onOpenVelocity!(quiet.id)
                        : null,
                child: const Icon(
                  Icons.warning_amber_rounded,
                  size: 13,
                  color: LT.amber,
                ),
              ),
            ),
          ],
        ],
      ),
    ));
  }
}
