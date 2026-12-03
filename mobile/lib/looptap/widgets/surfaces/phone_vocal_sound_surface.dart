// ui-023 D (PWO-04): the phone's vocal "sound" side. What the desktop's
// sound screen is given ([VocalSoundSurface]: what is on the take, what a
// press does), laid out for a landscape phone: the eight presets four to a
// row, a row for autotune, a row for the effects and the amount, and at
// the bottom (always in view) listen, processed | original, "back to the
// original take" and "go and record". The screen only shows and asks; the
// editor renders the take.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/vocal_fx_catalog.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../phone_tool_row.dart';
import '../sheets/lt_modal.dart';
import 'vocal_sound_surface.dart';

class PhoneVocalSoundSurface extends StatelessWidget {
  const PhoneVocalSoundSurface({super.key, required this.data});

  /// The desktop's sound screen as the editor would build it: the same
  /// values and callbacks.
  final VocalSoundSurface data;

  static const double presetHeight = 52, rowHeight = 40, bottomHeight = 44;

  Widget _label(String text) => SizedBox(
    width: 64,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t1),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final d = data;
    final accent = d.accent;

    Widget preset(VocalEffectPreset p) {
      final on = p.id == d.presetId;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: ValueKey('vocal-preset-${p.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => d.onPreset(p),
          child: Container(
            height: presetHeight,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: on ? accent.withValues(alpha: .10) : LT.surface,
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: on ? accent : LT.border),
            ),
            child: Row(
              children: [
                Ms(VocalSoundSurface.presetIcons[p.id] ?? LtIcons.graphicEq, size: 18, color: on ? accent : LT.t2),
                const SizedBox(width: 8),
                Expanded(
                  // a narrow card: a long name is made smaller, not cut
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      p.label(l),
                      maxLines: 1,
                      style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget chip(int i, ({String type, String label}) fx) => Container(
      key: ValueKey('vocal-fx-$i'),
      height: 32,
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LTRadius.pill),
        border: Border.all(color: accent.withValues(alpha: .6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(fx.label, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1)),
          Semantics(
            button: true,
            label: l.vocalFxRemove(fx.label),
            child: GestureDetector(
              key: ValueKey('vocal-fx-remove-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => d.onRemoveEffect(i),
              // (the press reaches past the chip: the row is 40 high)
              child: const SizedBox(
                width: 36,
                height: 32,
                child: Center(child: Ms(LtIcons.close, size: 14, color: LT.t2)),
              ),
            ),
          ),
        ],
      ),
    );

    final add = Semantics(
      button: true,
      child: GestureDetector(
        key: const ValueKey('vocal-fx-add'),
        behavior: HitTestBehavior.opaque,
        onTap:
            () => showPhoneVocalEffects(
              context,
              taken: {for (final fx in d.effects) fx.type},
              onAdd: d.onAddEffect,
            ),
        child: SizedBox(
          height: rowHeight,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.borderStrong),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Ms(LtIcons.add, size: 15, color: LT.t1),
                  const SizedBox(width: 4),
                  Text(l.vocalFxAdd, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // (a narrow phone: the slider and its number alone; its name is said by
    // the slider's label)
    Widget amount(bool compact) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) Text(l.ltVocalFxAmount, maxLines: 1, style: LTType.inter(size: 12, color: LT.t2)),
        SizedBox(
          width: compact ? 96 : 120,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              thumbColor: accent,
              inactiveTrackColor: LT.surface3,
              trackHeight: 3,
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              key: const ValueKey('vocal-fx-amount'),
              value: d.amount.clamp(.1, 1.0),
              min: .1,
              max: 1,
              divisions: 9,
              label: '${(d.amount * 100).round()}%',
              semanticFormatterCallback: (v) => '${l.ltVocalFxAmount} ${(v * 100).round()}%',
              onChanged: d.onAmount,
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '${(d.amount * 100).round()}%',
            key: const ValueKey('vocal-fx-amount-value'),
            textAlign: TextAlign.right,
            style: LTType.mono(size: 11, color: LT.t2),
          ),
        ),
      ],
    );

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < vocalEffectPresets.length; row += 4) ...[
          if (row > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var i = row; i < row + 4; i++) ...[
                if (i > row) const SizedBox(width: 8),
                Expanded(child: i < vocalEffectPresets.length ? preset(vocalEffectPresets[i]) : const SizedBox.shrink()),
              ],
            ],
          ),
        ],
        const SizedBox(height: 6),
        SizedBox(
          height: rowHeight,
          child: Row(
            children: [
              _label(l.ltEditorAutotuneTitle),
              PhoneSegments<String>(
                id: 'vocal-autotune',
                height: rowHeight,
                color: accent,
                value: d.autotune,
                onChanged: d.onAutotune,
                options: [
                  PhoneSegment('off', 'off', label: l.vocalAutotuneOff),
                  PhoneSegment('natural', 'natural', label: l.ltEditorAutotuneNatural),
                  PhoneSegment('strong', 'strong', label: l.ltEditorAutotuneStrong),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          height: rowHeight,
          child: LayoutBuilder(
            builder:
                (context, box) => Row(
                  children: [
                    _label(l.vocalEffects),
                    // many effects: the chips scroll; "add" (right after
                    // them) and the amount (at the end) stay
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: SingleChildScrollView(
                              key: const ValueKey('vocal-fx-row'),
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final (i, fx) in d.effects.indexed) ...[chip(i, fx), const SizedBox(width: 6)],
                                ],
                              ),
                            ),
                          ),
                          add,
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    amount(box.maxWidth < 700),
                  ],
                ),
          ),
        ),
      ],
    );

    final canPreview = d.hasTake;
    final bottom = SizedBox(
      key: const ValueKey('vocal-sound-bottom'),
      height: bottomHeight,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Opacity(
                    opacity: canPreview ? 1 : .4,
                    child: Semantics(
                      button: true,
                      enabled: canPreview,
                      child: GestureDetector(
                        key: const ValueKey('vocal-preview'),
                        behavior: HitTestBehavior.opaque,
                        onTap: canPreview ? d.onPreview : null,
                        child: SizedBox(
                          height: bottomHeight,
                          child: Center(
                            widthFactor: 1,
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: LT.surface2,
                                borderRadius: BorderRadius.circular(LTRadius.control),
                                border: Border.all(color: LT.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Ms(d.previewing ? LtIcons.stop : LtIcons.playArrow, size: 18, color: LT.t1),
                                  const SizedBox(width: 6),
                                  Text(l.vocalPreview, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t1)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PhoneSegments<bool>(
                    id: 'vocal-preview',
                    height: bottomHeight,
                    color: accent,
                    enabled: canPreview,
                    value: d.previewDry && d.canPreviewDry,
                    onChanged: d.onPreviewDry,
                    options: [
                      PhoneSegment(false, 'fx', label: l.vocalPreviewFx),
                      PhoneSegment(true, 'dry', label: l.editTransportOriginal, enabled: d.canPreviewDry),
                    ],
                  ),
                  if (d.onReset != null) ...[
                    const SizedBox(width: 4),
                    TextButton(
                      key: const ValueKey('vocal-original'),
                      onPressed: d.onReset,
                      style: TextButton.styleFrom(
                        foregroundColor: LT.t2,
                        minimumSize: const Size(0, bottomHeight),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: Text(l.vocalFxReset, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2)),
                    ),
                  ],
                  // nothing recorded yet: why "listen" is off
                  if (!d.hasTake) ...[
                    const SizedBox(width: 10),
                    Text(
                      l.vocalSoundNextTake,
                      key: const ValueKey('vocal-presets-hint'),
                      maxLines: 1,
                      style: LTType.inter(size: 12, color: LT.t2),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const ValueKey('vocal-go-record'),
            onPressed: d.onGoRecord,
            style: FilledButton.styleFrom(
              backgroundColor: LT.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LTRadius.control)),
            ),
            icon: const Icon(Icons.radio_button_checked, size: 16),
            label: Text(l.vocalGoRecord, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            ignoring: d.busy,
            child: Opacity(
              opacity: d.busy ? .5 : 1,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(key: const ValueKey('vocal-sound'), child: top),
                  ),
                  bottom,
                ],
              ),
            ),
          ),
        ),
        if (d.busy)
          Positioned.fill(
            child: Center(
              child: Container(
                key: const ValueKey('vocal-sound-busy'),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: LT.surface3,
                  borderRadius: BorderRadius.circular(LTRadius.control),
                  border: Border.all(color: LT.borderStrong),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent)),
                    const SizedBox(width: 10),
                    Semantics(
                      liveRegion: true,
                      child: Text(l.vocalSoundBusy, style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Add effect": the twelve effects, four to a row. The ones already on the
/// take ([taken]) are dim. A press adds the effect and closes the window.
Future<void> showPhoneVocalEffects(
  BuildContext context, {
  required Set<String> taken,
  required ValueChanged<VocalEffectChoice> onAdd,
}) => showLtModal<void>(
  context,
  width: 600,
  child: Builder(
    builder: (context) {
      final l = L10n.of(context);
      Widget item(VocalEffectChoice fx) {
        final off = taken.contains(fx.type);
        return Opacity(
          opacity: off ? .35 : 1,
          child: Semantics(
            button: true,
            enabled: !off,
            child: GestureDetector(
              key: ValueKey('vocal-fx-add-${fx.type}'),
              behavior: HitTestBehavior.opaque,
              onTap:
                  off
                      ? null
                      : () {
                        Navigator.of(context).pop();
                        onAdd(fx);
                      },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.control),
                  border: Border.all(color: LT.border),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(fx.label(l), maxLines: 1, style: LTType.inter(size: 13, color: LT.t1)),
                ),
              ),
            ),
          ),
        );
      }

      return Column(
        key: const ValueKey('vocal-fx-add-list'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.vocalFxAdd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
                ),
              ),
              IconBtn(
                key: const ValueKey('vocal-fx-add-close'),
                icon: LtIcons.close,
                size: 32,
                tooltip: l.close,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var row = 0; row < localVocalEffects.length; row += 4) ...[
            if (row > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (var i = row; i < row + 4; i++) ...[
                  if (i > row) const SizedBox(width: 6),
                  Expanded(child: i < localVocalEffects.length ? item(localVocalEffects[i]) : const SizedBox.shrink()),
                ],
              ],
            ),
          ],
        ],
      );
    },
  ),
);
