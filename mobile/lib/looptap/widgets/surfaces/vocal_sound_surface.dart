// ui-010 E-2 (desktop vocal screen, the "sound" side): what is on the
// section's vocal take. Eight preset cards, autotune (off / natural /
// strong), the effects as chips with "add effect", the amount for the next
// effect, and at the bottom a preview (processed | original) and "go and
// record". The screen only shows and asks; the editor renders the take.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/vocal_fx_catalog.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';

/// 'off' | 'natural' | 'strong'
typedef VocalAutotune = String;

class VocalSoundSurface extends StatelessWidget {
  const VocalSoundSurface({
    super.key,
    required this.accent,
    required this.presetId,
    required this.autotune,
    required this.effects,
    required this.amount,
    required this.hasTake,
    required this.busy,
    required this.peaks,
    required this.previewing,
    required this.previewDry,
    required this.canPreviewDry,
    required this.onPreset,
    required this.onAutotune,
    required this.onAddEffect,
    required this.onRemoveEffect,
    required this.onAmount,
    required this.onReset,
    required this.onPreview,
    required this.onPreviewDry,
    required this.onGoRecord,
  });

  final Color accent;

  /// The preset the effects are (null: none of them).
  final String? presetId;
  final VocalAutotune autotune;

  /// The effects on the take, in order: their type and name.
  final List<({String type, String label})> effects;

  /// The amount the next added effect gets (0..1).
  final double amount;

  /// Something is recorded / the take is being rendered again.
  final bool hasTake, busy;
  final List<double>? peaks;

  /// The preview plays / it plays the original / there is an original that
  /// differs from the processed take.
  final bool previewing, previewDry, canPreviewDry;

  final ValueChanged<VocalEffectPreset> onPreset;
  final ValueChanged<VocalAutotune> onAutotune;
  final ValueChanged<VocalEffectChoice> onAddEffect;
  final ValueChanged<int> onRemoveEffect;
  final ValueChanged<double> onAmount;

  /// "Take every effect off" (null: nothing to take off).
  final VoidCallback? onReset;
  final VoidCallback onPreview;
  final ValueChanged<bool> onPreviewDry;
  final VoidCallback onGoRecord;

  static const _presetIcons = <String, IconData>{
    'clean': Symbols.auto_awesome,
    'warm': Symbols.local_fire_department,
    'double': Symbols.layers,
    'choral': Symbols.groups,
    'phone': Symbols.call,
    'cassette': Symbols.album,
    'robot': Symbols.smart_toy,
    'underwater': Symbols.waves,
  };

  Widget _box(Widget child) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      color: LT.surface,
      borderRadius: BorderRadius.circular(LTRadius.card),
      border: Border.all(color: LT.border),
    ),
    child: child,
  );

  Widget _segment<T>(String keyPrefix, List<(T, String, String)> items, T value, ValueChanged<T>? onPick) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: LT.surface2,
      borderRadius: BorderRadius.circular(LTRadius.pill),
      border: Border.all(color: LT.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (v, id, label) in items)
          Semantics(
            button: true,
            selected: v == value,
            enabled: onPick != null,
            child: GestureDetector(
              key: ValueKey('$keyPrefix-$id'),
              behavior: HitTestBehavior.opaque,
              onTap: onPick == null ? null : () => onPick(v),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: v == value ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  style: LTType.inter(size: 12, weight: FontWeight.w800, color: v == value ? LT.bg : LT.t2),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final ko = Localizations.localeOf(context).languageCode == 'ko';
    Widget preset(VocalEffectPreset p) {
      final on = p.id == presetId;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: ValueKey('vocal-preset-${p.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onPreset(p),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? accent.withValues(alpha: .10) : LT.surface,
              borderRadius: BorderRadius.circular(LTRadius.card),
              border: Border.all(color: on ? accent : LT.border),
            ),
            child: Row(
              children: [
                Ms(_presetIcons[p.id] ?? LtIcons.graphicEq, size: 20, color: on ? accent : LT.t2),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.label(ko),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
                  ),
                ),
                if (on) Ms(LtIcons.checkCircle, size: 16, color: accent),
              ],
            ),
          ),
        ),
      );
    }

    final tuneHint = switch (autotune) {
      'natural' => l.ltEditorAutotuneNaturalSub,
      'strong' => l.ltEditorAutotuneStrongSub,
      _ => l.vocalAutotuneOffSub,
    };
    final wave = peaks;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(l.vocalPresets, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                hasTake ? l.vocalPresetsHint : l.vocalSoundNextTake,
                key: const ValueKey('vocal-presets-hint'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 12, color: LT.t2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 12),
        _box(
          Row(
            children: [
              SizedBox(
                width: 132,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.ltEditorAutotuneTitle, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                    const SizedBox(height: 2),
                    Text(l.vocalAutotuneSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: LTType.inter(size: 11, color: LT.t2)),
                  ],
                ),
              ),
              _segment<String>('vocal-autotune', [
                ('off', 'off', l.vocalAutotuneOff),
                ('natural', 'natural', l.ltEditorAutotuneNatural),
                ('strong', 'strong', l.ltEditorAutotuneStrong),
              ], autotune, onAutotune),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '$tuneHint · ${l.vocalNeedsInternet}',
                  key: const ValueKey('vocal-autotune-hint'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 12, color: LT.t2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _box(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 132,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Text(l.vocalEffects, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final (i, fx) in effects.indexed)
                          Container(
                            key: ValueKey('vocal-fx-$i'),
                            height: 32,
                            padding: const EdgeInsets.only(left: 12, right: 4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(LTRadius.pill),
                              border: Border.all(color: accent.withValues(alpha: .6)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(fx.label, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1)),
                                Semantics(
                                  button: true,
                                  label: l.vocalFxRemove(fx.label),
                                  child: GestureDetector(
                                    key: ValueKey('vocal-fx-remove-$i'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => onRemoveEffect(i),
                                    child: const SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: Center(child: Ms(LtIcons.close, size: 14, color: LT.t2)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        _AddEffect(taken: {for (final fx in effects) fx.type}, onAdd: onAddEffect, ko: ko),
                        if (onReset != null)
                          TextButton(
                            key: const ValueKey('vocal-original'),
                            onPressed: onReset,
                            style: TextButton.styleFrom(
                              foregroundColor: LT.t2,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            child: Text(l.vocalFxReset, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    width: 132,
                    child: Text(l.ltVocalFxAmount, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                  ),
                  SizedBox(
                    width: 280,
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
                        value: amount.clamp(.1, 1.0),
                        min: .1,
                        max: 1,
                        divisions: 9,
                        label: '${(amount * 100).round()}%',
                        onChanged: onAmount,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 40,
                    child: Text('${(amount * 100).round()}%', style: LTType.mono(size: 11, color: LT.t2)),
                  ),
                  Expanded(
                    child: Text(
                      l.vocalFxAmountHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12, color: LT.t3),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _box(
          Row(
            children: [
              Opacity(
                opacity: hasTake ? 1 : .4,
                child: Semantics(
                  button: true,
                  enabled: hasTake,
                  child: GestureDetector(
                    key: const ValueKey('vocal-preview'),
                    behavior: HitTestBehavior.opaque,
                    onTap: hasTake ? onPreview : null,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: LT.surface2,
                        borderRadius: BorderRadius.circular(LTRadius.pill),
                        border: Border.all(color: LT.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Ms(previewing ? LtIcons.stop : LtIcons.playArrow, size: 18, color: LT.t1),
                          const SizedBox(width: 6),
                          Text(l.vocalPreview, style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t1)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Opacity(
                opacity: hasTake ? 1 : .4,
                child: _segment<bool>(
                  'vocal-preview',
                  [(false, 'fx', l.vocalPreviewFx), if (canPreviewDry || !hasTake) (true, 'dry', l.editTransportOriginal)],
                  previewDry && canPreviewDry,
                  hasTake ? onPreviewDry : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child:
                      wave == null || wave.isEmpty
                          ? const SizedBox.shrink()
                          : CustomPaint(
                            key: const ValueKey('vocal-preview-wave'),
                            painter: _MiniWavePainter(wave, accent),
                          ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                key: const ValueKey('vocal-go-record'),
                onPressed: onGoRecord,
                style: FilledButton.styleFrom(
                  backgroundColor: LT.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 36),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.radio_button_unchecked, size: 16),
                label: Text(l.vocalGoRecord, style: LTType.inter(size: 12, weight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
        ),
      ],
    );
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            ignoring: busy,
            child: Opacity(
              opacity: busy ? .5 : 1,
              child: SingleChildScrollView(
                key: const ValueKey('vocal-sound'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: body,
              ),
            ),
          ),
        ),
        if (busy)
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
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    ),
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

/// "+ add effect": the ten effects in two columns; the ones already on the
/// take are dimmed.
class _AddEffect extends StatefulWidget {
  const _AddEffect({required this.taken, required this.onAdd, required this.ko});
  final Set<String> taken;
  final ValueChanged<VocalEffectChoice> onAdd;
  final bool ko;

  @override
  State<_AddEffect> createState() => _AddEffectState();
}

class _AddEffectState extends State<_AddEffect> {
  final MenuController _menu = MenuController();

  Widget _item(VocalEffectChoice fx) {
    final taken = widget.taken.contains(fx.type);
    return Opacity(
      opacity: taken ? .35 : 1,
      child: Semantics(
        button: true,
        enabled: !taken,
        child: GestureDetector(
          key: ValueKey('vocal-fx-add-${fx.type}'),
          behavior: HitTestBehavior.opaque,
          onTap:
              taken
                  ? null
                  : () {
                    _menu.close();
                    widget.onAdd(fx);
                  },
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: LT.border),
            ),
            child: Text(
              fx.label(widget.ko),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 13, color: LT.t1),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(0, 6),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(LT.surface),
        side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
        padding: WidgetStatePropertyAll(EdgeInsets.fromLTRB(14, 12, 14, 12)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(LTRadius.card))),
        ),
      ),
      menuChildren: [
        SizedBox(
          key: const ValueKey('vocal-fx-add-list'),
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.vocalFxAdd, style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1)),
              const SizedBox(height: 10),
              for (var row = 0; row < localVocalEffects.length; row += 2) ...[
                if (row > 0) const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: _item(localVocalEffects[row])),
                    const SizedBox(width: 6),
                    Expanded(child: row + 1 < localVocalEffects.length ? _item(localVocalEffects[row + 1]) : const SizedBox.shrink()),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Text(l.vocalFxAddTaken, style: LTType.inter(size: 11, color: LT.t3)),
            ],
          ),
        ),
      ],
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('vocal-fx-add'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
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
                Text(l.vocalFxAdd, style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.t1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniWavePainter extends CustomPainter {
  _MiniWavePainter(this.peaks, this.color);
  final List<double> peaks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty || size.width <= 0) return;
    final n = math.max(1, math.min(peaks.length, (size.width / 4).floor()));
    final slot = size.width / n;
    final paint = Paint()..color = color;
    for (var i = 0; i < n; i++) {
      final v = peaks[i * peaks.length ~/ n].abs().clamp(0.0, 1.0);
      final h = math.max(2.0, v * size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(slot * i + slot * .2, (size.height - h) / 2, slot * .6, h), const Radius.circular(1.5)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniWavePainter old) => !identical(old.peaks, peaks) || old.color != color;
}
