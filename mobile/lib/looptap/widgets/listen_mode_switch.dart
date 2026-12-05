// ui-028 (WO-11): "listening on headphones", one switch for every screen
// that records while something plays: the vocal screen (ui-010 E, where it
// was drawn before), "start with a hum" and the hum window. One value
// (LoopPrefs.vocalBackingOn): changing it in one place changes the others.
//
// On: the backing and the click are heard while recording. Off (speakers):
// they would get into the recording, so the take is recorded without them
// and the beat is shown on the screen.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../state/loop_prefs.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'sheets/vocal_backing_ask.dart';

/// "How are you listening?" (where the program cannot tell). The answer is
/// kept. true: headphones, false: speakers, null: closed without an answer
/// (nothing is kept, and nothing should be recorded).
Future<bool?> askListenMode(BuildContext context, {bool phone = false}) async {
  final earphones = await showVocalBackingAsk(context, phone: phone);
  if (earphones == null) return null;
  final prefs = LoopPrefs.instance;
  unawaited(prefs.setVocalBackingOn(earphones));
  unawaited(prefs.setVocalBackingAsked(true));
  return earphones;
}

/// ui-029 H: how a take will be recorded where the device knows it (a
/// tablet's desktop record screen): the switch's look, nothing to press.
class ListenModeStatus extends StatelessWidget {
  const ListenModeStatus({super.key, required this.earphones});
  final bool earphones;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final color = earphones ? LT.lime : null;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('vocal-listen-status'),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.pill),
          border: Border.all(color: color == null ? LT.border : color.withValues(alpha: .5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Ms(earphones ? LtIcons.headphones : LtIcons.headsetOff, size: 16, color: color ?? LT.t2),
            const SizedBox(width: 6),
            Text(
              earphones ? l.vocalBackingToggle : l.phoneListenSpeaker,
              maxLines: 1,
              style: LTType.inter(size: 12, weight: FontWeight.w700, color: color ?? LT.t1),
            ),
          ],
        ),
      ),
    );
  }
}

/// The switch: an icon and "listening on headphones", lime when on, with a
/// tooltip that says what on and off do.
class ListenModeSwitch extends StatelessWidget {
  const ListenModeSwitch({
    super.key,
    required this.id,
    this.enabled = true,
    this.onChanged,
  });

  /// The key of the part that takes the press.
  final String id;
  final bool enabled;

  /// After the value changed.
  final VoidCallback? onChanged;

  void _toggle() {
    final prefs = LoopPrefs.instance;
    unawaited(prefs.setVocalBackingOn(!prefs.vocalBackingOn.value));
    // using the switch is an answer to "how are you listening?"
    unawaited(prefs.setVocalBackingAsked(true));
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: LoopPrefs.instance.vocalBackingOn,
      builder: (context, on, _) {
        final color = on ? LT.lime : null;
        return Tooltip(
          message: on ? l.vocalBackingTipOn : l.vocalBackingTipOff,
          child: Opacity(
            opacity: enabled ? 1 : .4,
            child: Semantics(
              button: true,
              toggled: on,
              enabled: enabled,
              child: GestureDetector(
                key: ValueKey(id),
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? _toggle : null,
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: LT.surface2,
                    borderRadius: BorderRadius.circular(LTRadius.pill),
                    border: Border.all(
                      color: color == null ? LT.border : color.withValues(alpha: .5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Ms(
                        on ? LtIcons.headphones : LtIcons.headsetOff,
                        size: 16,
                        color: color ?? LT.t2,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        // (QA 2026-12-05: off said "listening on
                        // headphones" too, in grey)
                        on ? l.vocalBackingToggle : l.vocalBackingToggleOff,
                        maxLines: 1,
                        style: LTType.inter(
                          size: 12,
                          weight: FontWeight.w700,
                          color: color ?? LT.t1,
                        ),
                      ),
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
