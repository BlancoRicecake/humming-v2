// ui-023 (PWO-04): the phone's vocal screen, the parts around the record
// button and the waveform box. The row under the box (record again, trim,
// to MIDI, the sound on the take, delete) is there when something is
// recorded.
import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';

/// The row under the waveform box. A null callback draws its button dim.
/// The buttons are 38 high in a row that takes a 44 px press.
class PhoneVocalActions extends StatelessWidget {
  const PhoneVocalActions({
    super.key,
    required this.accent,
    required this.onAgain,
    required this.onCut,
    required this.onConvert,
    required this.onDelete,
    this.soundLabel,
    this.onSound,
  });

  /// The track's colour (the sound's name is drawn in it).
  final Color accent;
  final VoidCallback? onAgain, onCut, onConvert, onDelete;

  /// What is on the take ("Warm vocal"); a press goes to the sound side.
  /// Null: no such button.
  final String? soundLabel;
  final VoidCallback? onSound;

  static const double height = 44, buttonHeight = 38;

  Widget _button(String key, IconData icon, String? label, VoidCallback? onTap, {Color? color, String? tooltip}) {
    final button = Opacity(
      opacity: onTap == null ? .4 : 1,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label == null ? tooltip : null,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          // the whole height of the row takes the press
          child: SizedBox(
            height: height,
            child: Center(
              widthFactor: 1,
              child: Container(
                height: buttonHeight,
                constraints: const BoxConstraints(minWidth: 44),
                padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
                alignment: label == null ? Alignment.center : null,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.control),
                  border: Border.all(color: color == null ? LT.border : color.withValues(alpha: .5)),
                ),
                child:
                    label == null
                        ? Ms(icon, size: 18, color: color ?? LT.t2)
                        : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Ms(icon, size: 16, color: color ?? LT.t2),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              maxLines: 1,
                              style: LTType.inter(size: 12, weight: FontWeight.w700, color: color ?? LT.t1),
                            ),
                          ],
                        ),
              ),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final sound = soundLabel;
    return SizedBox(
      key: const ValueKey('phone-vocal-actions'),
      height: height,
      child: Row(
        children: [
          Expanded(
            // a narrow phone, longer words: the buttons scroll, delete stays
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _button('phone-vocal-again', LtIcons.restart, l.vocalRecAgain, onAgain),
                  const SizedBox(width: 6),
                  _button('phone-vocal-cut', LtIcons.cut, l.ltVocalEditorTrim, onCut),
                  const SizedBox(width: 6),
                  _button('phone-vocal-convert', LtIcons.piano, l.ltMidiTitle, onConvert),
                  if (sound != null) ...[
                    const SizedBox(width: 6),
                    _button('phone-vocal-sound', LtIcons.graphicEq, sound, onSound, color: accent),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          _button('phone-vocal-delete', LtIcons.delete, null, onDelete, color: LT.danger, tooltip: l.ltVocalClear),
        ],
      ),
    );
  }
}

/// ui-023 B: how the singer listens, at the right end of the vocal tool
/// row. "Listening on earphones" (a take plays the backing and the click)
/// or "speaker" (a take is silent and the beat is on screen). A phone knows
/// which: the chip only says so ([onTap] null). Where it does not, a press
/// asks.
class PhoneListenChip extends StatelessWidget {
  const PhoneListenChip({
    super.key,
    required this.earphones,
    required this.height,
    this.onTap,
    this.compact = false,
  });

  final bool earphones;

  /// The row's height (the whole of it takes the press).
  final double height;
  final VoidCallback? onTap;

  /// A narrow phone: the icon alone (its words are the tooltip).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final label = earphones ? l.vocalBackingToggle : l.phoneListenSpeaker;
    final fg = earphones ? LT.lime : LT.t2;
    final chip = Semantics(
      label: label,
      button: onTap != null,
      child: GestureDetector(
        key: const ValueKey('phone-listen'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Center(
            widthFactor: 1,
            child: Container(
              key: ValueKey(earphones ? 'phone-listen-earphones' : 'phone-listen-speaker'),
              height: 32,
              constraints: const BoxConstraints(minWidth: 44),
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
              alignment: compact ? Alignment.center : null,
              decoration: BoxDecoration(
                color: earphones ? LT.lime.withValues(alpha: .08) : LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: earphones ? LT.lime.withValues(alpha: .6) : LT.border),
              ),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Ms(earphones ? LtIcons.headphones : LtIcons.headsetOff, size: 16, color: fg),
                    if (!compact) ...[
                      const SizedBox(width: 6),
                      Text(label, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: fg)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return compact ? Tooltip(message: label, child: chip) : chip;
  }
}
