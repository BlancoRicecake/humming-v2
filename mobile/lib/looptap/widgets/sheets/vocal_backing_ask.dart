// ui-010 E (2026-12-01, after the design review): where the program cannot
// tell whether headphones are on (Windows), the first vocal take asks how the
// singer listens. On headphones the backing and the click play while
// recording; through speakers they would get into the recording, so the take
// is recorded without them. The answer is kept, and the record screen's
// "listening on headphones" switch changes it.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';

/// true: headphones, false: speakers, null: closed without an answer.
///
/// [phone] (ui-023 B, where a phone cannot ask its device): a wide, low
/// window with the two answers side by side, so that it fits a landscape
/// phone in every language.
Future<bool?> showVocalBackingAsk(BuildContext context, {bool phone = false}) => showLtModal<bool>(
  context,
  width: phone ? 620 : 460,
  child: _VocalBackingAsk(phone: phone),
);

class _VocalBackingAsk extends StatelessWidget {
  const _VocalBackingAsk({this.phone = false});
  final bool phone;

  Widget _choice(BuildContext context, String key, IconData icon, String title, String sub, bool answer, {bool primary = false}) => Semantics(
    button: true,
    child: InkWell(
      key: ValueKey(key),
      borderRadius: BorderRadius.circular(LTRadius.control),
      onTap: () => Navigator.of(context).pop(answer),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.control),
          border: Border.all(color: primary ? LT.lime.withValues(alpha: .7) : LT.border),
        ),
        child: Row(
          children: [
            Ms(icon, size: 22, color: primary ? LT.lime : LT.t1),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1)),
                  const SizedBox(height: 3),
                  Text(sub, style: LTType.inter(size: 12, color: LT.t2, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      key: const ValueKey('vocal-ask'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.vocalAskTitle,
                key: const ValueKey('vocal-ask-title'),
                style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
            IconBtn(
              key: const ValueKey('vocal-ask-close'),
              icon: LtIcons.close,
              size: 30,
              tooltip: l.close,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(l.vocalAskBody, style: LTType.inter(size: 12.5, color: LT.t2, height: 1.45)),
        const SizedBox(height: 14),
        if (phone)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _choice(context, 'vocal-ask-earphones', LtIcons.headphones, l.vocalAskEarphones, l.vocalAskEarphonesSub, true, primary: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _choice(context, 'vocal-ask-speakers', LtIcons.headsetOff, l.vocalAskSpeakers, l.vocalAskSpeakersSub, false),
                ),
              ],
            ),
          )
        else ...[
          _choice(context, 'vocal-ask-earphones', LtIcons.headphones, l.vocalAskEarphones, l.vocalAskEarphonesSub, true, primary: true),
          const SizedBox(height: 8),
          _choice(context, 'vocal-ask-speakers', LtIcons.headsetOff, l.vocalAskSpeakers, l.vocalAskSpeakersSub, false),
          const SizedBox(height: 12),
          Text(l.vocalAskLater, style: LTType.inter(size: 11.5, color: LT.t3, height: 1.4)),
        ],
      ],
    );
  }
}
