// ui-030 A (PWO-10, docs/specs/ui/ui-030-phone-small-sheets.md): the
// phone's hum window inside the editor. The take, its count-in, the
// conversion and its retry are [HumTake]'s (hum_modal.dart: the screen
// look, which waits on a "ready" step); this file only draws them in the
// small window frame:
//   ready      the microphone's level, "start recording", how the beat comes
//   count-in   the big number and four marks
//   recording  the beat again, the time, "I'm done"
//   then       converting, "could not convert" (retry / record again), or
//              the microphone's own error
// Through the phone's speaker nothing sounds and the window's border shows
// the beat; with a headset the click and the section are heard (the editor
// decides and tells [heard]).
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../audio/headset.dart' show openAppSettings;
import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../beat_flash.dart';
import 'hum_modal.dart';
import 'phone_sheet.dart';

/// Opens the window; it closes by itself once the notes are in.
/// [beforeStart]: asked when "start recording" is pressed (false: no take;
/// the editor looks at the headset again, and asks where the phone cannot
/// say).
Future<void> showPhoneHumWindow(
  BuildContext context, {
  required String title,
  required String sub,
  required Color accent,
  required Future<HumConversionResult> Function(HumConversionRequest request) onConvert,
  required int bpm,
  required int bars,
  required ValueListenable<BeatTick?> beat,
  required ValueListenable<bool> heard,
  required Future<bool> Function() beforeStart,
  void Function(bool accent)? onClick,
  VoidCallback? startBacking,
  VoidCallback? stopBacking,
  ValueChanged<int>? onRecordedMs,
  bool beatbox = false,
}) => showPhoneSheet<void>(
  context,
  label: 'hum',
  builder:
      (_) => _PhoneHumWindow(
        title: title,
        sub: sub,
        accent: accent,
        onConvert: onConvert,
        bpm: bpm,
        bars: bars,
        beat: beat,
        heard: heard,
        beforeStart: beforeStart,
        onClick: onClick,
        startBacking: startBacking,
        stopBacking: stopBacking,
        onRecordedMs: onRecordedMs,
        beatbox: beatbox,
      ),
);

class _PhoneHumWindow extends StatefulWidget {
  const _PhoneHumWindow({
    required this.title,
    required this.sub,
    required this.accent,
    required this.onConvert,
    required this.bpm,
    required this.bars,
    required this.beat,
    required this.heard,
    required this.beforeStart,
    this.onClick,
    this.startBacking,
    this.stopBacking,
    this.onRecordedMs,
    this.beatbox = false,
  });
  final String title, sub;
  final Color accent;
  final Future<HumConversionResult> Function(HumConversionRequest request) onConvert;
  final int bpm, bars;
  final ValueListenable<BeatTick?> beat;
  final ValueListenable<bool> heard;
  final Future<bool> Function() beforeStart;
  final void Function(bool accent)? onClick;
  final VoidCallback? startBacking, stopBacking;
  final ValueChanged<int>? onRecordedMs;
  final bool beatbox;

  @override
  State<_PhoneHumWindow> createState() => _PhoneHumWindowState();
}

class _PhoneHumWindowState extends State<_PhoneHumWindow> {
  bool _closed = false;
  bool _starting = false;

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  Future<void> _start(HumTakeState take) async {
    if (_starting) return;
    _starting = true;
    try {
      if (!await widget.beforeStart() || !mounted) return;
      await take.startTake();
    } finally {
      _starting = false;
    }
  }

  static String _clock(int ms) => '0:${(ms ~/ 1000).toString().padLeft(2, '0')}';

  Widget _button(
    String key,
    String label, {
    required VoidCallback? onTap,
    IconData? icon,
    bool primary = false,
    Color? fill,
  }) {
    final bg = fill ?? (primary ? LT.lime : LT.surface2);
    final fg = fill != null ? Colors.white : (primary ? LT.bg : LT.t1);
    return Semantics(
      button: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: primary || fill != null ? bg : LT.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Ms(icon, size: 18, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 13.5, weight: FontWeight.w800, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String key, String text, {Color color = LT.t2}) => Text(
    text,
    key: ValueKey(key),
    textAlign: TextAlign.center,
    style: LTType.inter(size: 12.5, color: color, height: 1.35),
  );

  /// How the beat comes: by ear, or on the screen.
  Widget _how(L10n l) => ValueListenableBuilder<bool>(
    valueListenable: widget.heard,
    builder:
        (context, heard, _) => _line(
          'hum-how',
          heard ? l.humReadyTempo(widget.bpm) : l.humReadyTempoFlash(widget.bpm),
          color: LT.t3,
        ),
  );

  Widget _ready(L10n l, HumTakeState take) {
    // (null while the level cannot be read: an empty bar)
    final level = take.inputLevel ?? 0;
    final mic = take.mic;
    return Column(
      key: const ValueKey('hum-ready'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.beatbox) ...[
          // which three sounds a beatbox take understands
          _line('hum-beatbox-hint', l.beatboxHint, color: LT.t1),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              for (final text in [l.beatboxKick, l.beatboxSnare, l.beatboxHihat])
                Text(text, style: LTType.inter(size: 12.5, weight: FontWeight.w700, color: LT.t2)),
            ],
          ),
          const SizedBox(height: 10),
        ],
        // the microphone: its level, and whether anything comes in
        Container(
          key: const ValueKey('hum-mic'),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: LT.border),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              // (wide words, large text: the two labels get smaller, the
              // level keeps at least a quarter of the row)
              final room = math.max(0.0, box.maxWidth - 47);
              return Row(
                children: [
                  Ms(LtIcons.mic, size: 17, color: mic == HumMic.silent ? LT.t3 : LT.t2),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room * .3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l.vocalDeviceMic,
                        maxLines: 1,
                        softWrap: false,
                        style: LTType.inter(size: 12.5, weight: FontWeight.w700, color: LT.t1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(LTRadius.pill),
                      child: Container(
                        key: const ValueKey('hum-mic-level'),
                        height: 6,
                        color: LT.surface3,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: level.clamp(0.0, 1.0),
                          child: Container(color: LT.lime),
                        ),
                      ),
                    ),
                  ),
                  if (mic != HumMic.unknown) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: room * .45),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          mic == HumMic.ok ? l.humReadyMicOk : l.humReadyMicSilent,
                          key: const ValueKey('hum-mic-status'),
                          maxLines: 1,
                          softWrap: false,
                          style: LTType.inter(size: 11.5, color: mic == HumMic.ok ? LT.t2 : LT.amber),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        _button('hum-start', l.humReadyStart, icon: LtIcons.mic, primary: true, onTap: () => _start(take)),
        const SizedBox(height: 8),
        _how(l),
      ],
    );
  }

  Widget _countIn(L10n l, HumTakeState take) {
    final beats = take.widget.countInBeats;
    final gone = (beats - take.count + 1).clamp(0, beats);
    return Column(
      key: const ValueKey('hum-countin'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _line('hum-countin-hint', l.humCountInHint),
        Text(
          '${take.count}',
          key: const ValueKey('hum-countin-number'),
          style: LTType.inter(size: 64, weight: FontWeight.w900, color: LT.lime).copyWith(height: 1.1),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < beats; i++)
              Container(
                width: 28,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: i < gone ? LT.lime : LT.surface3,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _button('hum-cancel', l.cancel, onTap: take.backToReady),
      ],
    );
  }

  Widget _recording(L10n l, HumTakeState take) {
    final max = take.maxMs < 1 ? 1 : take.maxMs;
    return Column(
      key: const ValueKey('hum-recording'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(color: LT.danger, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              '${l.humRecording} · ${_clock(take.recordedMs)}',
              key: const ValueKey('hum-time'),
              style: LTType.inter(size: 12.5, weight: FontWeight.w800, color: LT.danger),
            ),
          ],
        ),
        // the beat of the take: the number and the four marks
        BeatCount(signal: widget.beat, size: 56),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(LTRadius.pill),
          child: Container(
            key: const ValueKey('hum-progress'),
            width: 220,
            height: 4,
            color: LT.surface3,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (take.recordedMs / max).clamp(0.0, 1.0),
              child: Container(color: LT.lime),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _button('hum-cancel', l.cancel, onTap: take.backToReady),
            _button('hum-done', l.humRecDone, icon: LtIcons.stop, fill: LT.danger, onTap: take.finishTake),
          ],
        ),
        const SizedBox(height: 8),
        _how(l),
      ],
    );
  }

  Widget _converting(L10n l, HumTakeState take) => Column(
    key: const ValueKey('hum-converting'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 6),
      const SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(strokeWidth: 3, color: LT.lime),
      ),
      const SizedBox(height: 12),
      _line('hum-converting-title', l.humConvertingTitle, color: LT.t1),
      const SizedBox(height: 12),
      _button('hum-cancel', l.cancel, onTap: take.backToReady),
    ],
  );

  Widget _failed(L10n l, HumTakeState take) => Column(
    key: const ValueKey('hum-failed'),
    mainAxisSize: MainAxisSize.min,
    children: [
      _line('hum-fail-title', l.humFailTitle, color: LT.t1),
      const SizedBox(height: 4),
      _line('hum-fail-why', take.conversionError ?? l.ltHumConversionFailed),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _button('hum-fail-retake', l.humReviewRetake, onTap: take.backToReady),
          _button('hum-fail-retry', l.humFailRetry, primary: true, onTap: take.retryConversion),
        ],
      ),
    ],
  );

  Widget _micError(L10n l, HumTakeState take) => Column(
    key: const ValueKey('hum-error'),
    mainAxisSize: MainAxisSize.min,
    children: [
      _line('hum-error-text', take.errorText(l), color: LT.t1),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (take.permissionDenied)
            _button('hum-error-settings', l.editOpenSettings, onTap: () => openAppSettings()),
          _button('hum-error-retry', l.retry, primary: true, onTap: take.backToReady),
        ],
      ),
    ],
  );

  Widget _done(L10n l) => Column(
    key: const ValueKey('hum-done-mark'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const Ms(LtIcons.checkCircle, size: 34, color: LT.lime),
      const SizedBox(height: 8),
      _line('hum-done-text', l.ltHumDone, color: LT.t1),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return HumTake(
      trackLabel: widget.title,
      accent: widget.accent,
      onConvert: widget.onConvert,
      bpm: widget.bpm,
      bars: widget.bars,
      onClick: widget.onClick,
      startBacking: widget.startBacking,
      stopBacking: widget.stopBacking,
      onRecordedMs: widget.onRecordedMs,
      beatbox: widget.beatbox,
      beat: widget.beat,
      onExit: _close,
      onDone: _close,
      screen: (context, take) {
        final beating = take.phase == 'countin' || take.phase == 'listen';
        final body = switch (take.phase) {
          'ready' => _ready(l, take),
          'countin' => _countIn(l, take),
          'listen' => _recording(l, take),
          'converting' => _converting(l, take),
          'conversionError' => _failed(l, take),
          'error' => _micError(l, take),
          _ => _done(l),
        };
        return PopScope(
          // "close" and "back" give the take up first (the recorder stops,
          // its file goes), then the window closes
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !_closed) take.leave();
          },
          child: PhoneSheet.small(
            key: const ValueKey('hum-window'),
            maxWidth: 560,
            leading: Ms(widget.beatbox ? LtIcons.drums : LtIcons.mic, size: 18, color: widget.accent),
            title: widget.title,
            sub: widget.sub,
            // through the speaker the border shows the beat
            wrap:
                (card) => ValueListenableBuilder<bool>(
                  valueListenable: widget.heard,
                  builder:
                      (context, heard, child) =>
                          heard || !beating
                              ? child!
                              : BeatFlash(
                                key: const ValueKey('hum-beat-flash'),
                                signal: widget.beat,
                                bpm: widget.bpm,
                                radius: LTRadius.card,
                                child: child!,
                              ),
                  child: card,
                ),
            body: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: SizedBox(width: double.infinity, child: body),
            ),
          ),
        );
      },
    );
  }
}
