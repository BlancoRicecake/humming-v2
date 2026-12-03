// ui-010 E-1 (desktop vocal screen): the big record button and the wide
// waveform box. The take itself is the record window's own component
// ([VocalTake]); while one runs, its state is drawn here (the count-in, the
// take growing from the left, saving, an error).
//
// ui-023 (PWO-04): a phone's vocal track has the same screen ([phone]: no
// margins of its own, no sentences in the empty box). The instrument
// recording track keeps VocalSurface and the record window on a phone.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../audio/headset.dart' show openAppSettings;
import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../beat_flash.dart';
import '../sheets/vocal_record_modal.dart';

/// A line of the waveform box's ruler: where (0..1 of the width), what it
/// says, and whether it is a bar / section line (brighter).
typedef VocalRulerMark = ({double at, String label, bool strong});

/// A take that is running, as the surface draws it: the vocal take's own
/// state ([RecordTakeView.vocal]) or the instrument board's (ui-010 E-3).
class RecordTakeView {
  const RecordTakeView({
    required this.phase,
    required this.stop,
    required this.leave,
    required this.retry,
    this.count = 0,
    this.recordedMs = 0,
    this.loopMs = 1,
    this.history = const [],
    this.everyMs = 70,
    this.errorText = '',
    this.permissionDenied = false,
  });

  factory RecordTakeView.vocal(VocalTakeState take, L10n l) => RecordTakeView(
    phase: take.phase,
    count: take.count,
    recordedMs: take.recordedMs,
    loopMs: take.loopMs,
    history: take.history,
    everyMs: VocalTakeState.levelEvery.inMilliseconds,
    errorText: take.errorText(l),
    permissionDenied: take.permissionDenied,
    stop: take.stop,
    leave: take.leave,
    retry: take.retry,
  );

  /// countin | listen | saving | done | error
  final String phase;

  /// Count-in beats still to come.
  final int count;

  /// How long the take is, and one pass of what is being recorded.
  final int recordedMs, loopMs;

  /// The level readings so far (0..1), one each [everyMs], oldest first.
  final List<double> history;
  final int everyMs;
  final String errorText;

  /// The error is "no microphone permission" ("open settings" is offered).
  final bool permissionDenied;

  /// Recording: stop here / give the take up / the error's "try again".
  final VoidCallback stop, leave, retry;
}

class VocalRecordSurface extends StatelessWidget {
  const VocalRecordSurface({
    super.key,
    required this.accent,
    required this.peaks,
    required this.marks,
    required this.take,
    required this.onRecord,
    this.playhead,
    this.note,
    this.span = 1,
    this.phone = false,
    this.beat,
    this.bpm = 120,
  });

  /// ui-023: the phone's look.
  final bool phone;

  /// ui-023 A: a take without the click (a phone on its speaker): the
  /// box's border lights up on every beat, and while the take records the
  /// beat's number is in its corner. Null: nothing of that.
  final ValueListenable<BeatTick?>? beat;
  final int bpm;

  /// How much of the box's width the recorded take covers (a take shorter
  /// than the section: an instrument take stopped early), 0..1.
  final double span;

  /// The track's colour (the recorded take is drawn in it).
  final Color accent;

  /// The recorded take of the range shown (null: nothing recorded).
  final List<double>? peaks;
  final List<VocalRulerMark> marks;

  /// The take that is running; null when none is.
  final RecordTakeView? take;

  /// Start a take (the count-in comes first).
  final VoidCallback onRecord;

  /// Where playback is, 0..1 of the width (null: not playing).
  final double? playhead;

  /// A line under the hint (recording without the backing).
  final String? note;

  static String _clock(int ms) =>
      '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}.${ms ~/ 100 % 10}';

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final phase = take?.phase;
    final busy = phase == 'saving' || phase == 'done';
    final has = peaks != null && peaks!.isNotEmpty;
    final label = switch (phase) {
      'countin' => l.cancel,
      'listen' => l.vocalRecStop,
      'saving' || 'done' => l.editSaveSaving,
      _ => has ? l.vocalRecAgain : l.vocalRec,
    };
    void press() {
      final t = take;
      switch (phase) {
        case null:
          onRecord();
        case 'countin':
          t!.leave();
        case 'listen':
          t!.stop();
        case 'error':
          t!.retry();
      }
    }

    final stopShape = phase == 'countin' || phase == 'listen';
    return Padding(
      padding: phone ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 140,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      enabled: !busy,
                      label: label,
                      child: GestureDetector(
                        key: const ValueKey('vocal-rec'),
                        behavior: HitTestBehavior.opaque,
                        onTap: busy ? null : press,
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: LT.danger, width: 3),
                          ),
                          child: Center(
                            child:
                                busy
                                    ? const SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(strokeWidth: 3, color: LT.danger),
                                    )
                                    : AnimatedContainer(
                                      duration: LTMotion.state,
                                      width: stopShape ? 30 : 62,
                                      height: stopShape ? 30 : 62,
                                      decoration: BoxDecoration(
                                        color: LT.danger,
                                        borderRadius: BorderRadius.circular(stopShape ? 7 : 31),
                                      ),
                                    ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ExcludeSemantics(
                      child: Text(
                        label,
                        key: const ValueKey('vocal-rec-label'),
                        style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
                      ),
                    ),
                    SizedBox(
                      height: 22,
                      child:
                          phase == 'listen'
                              ? Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  _clock(take!.recordedMs),
                                  key: const ValueKey('vocal-rec-time'),
                                  style: LTType.mono(size: 13, weight: FontWeight.w700, color: LT.danger),
                                ),
                              )
                              : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: _box(context, l, phase, has)),
        ],
      ),
    );
  }

  Widget _box(BuildContext context, L10n l, String? phase, bool has) {
    final beat = this.beat;
    final box = Container(
      key: const ValueKey('vocal-wave'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: LT.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LT.border),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              key: const ValueKey('vocal-wave-ruler'),
              painter: _RulerPainter(marks),
            ),
          ),
          Positioned.fill(top: _RulerPainter.height, child: _content(context, l, phase, has)),
          // (the count-in has its own big number)
          if (beat != null && phase == 'listen')
            Positioned(
              top: _RulerPainter.height + 6,
              right: 12,
              child: BeatCount(signal: beat, size: 40),
            ),
        ],
      ),
    );
    if (beat == null) return box;
    return BeatFlash(
      key: const ValueKey('vocal-beat-flash'),
      signal: beat,
      bpm: bpm,
      radius: 16,
      child: box,
    );
  }

  Widget _content(BuildContext context, L10n l, String? phase, bool has) {
    final t = take;
    switch (phase) {
      case 'countin':
        return Center(
          key: const ValueKey('vocal-countin'),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${t!.count}',
                  key: const ValueKey('vocal-countin-number'),
                  textScaler: TextScaler.noScaling,
                  style: LTType.mono(size: 96, weight: FontWeight.w800, color: accent),
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(l.humCountInHint, style: LTType.inter(size: 13, color: LT.t2)),
                ),
              ],
            ),
          ),
        );
      case 'listen':
        return CustomPaint(
          key: const ValueKey('vocal-live'),
          size: Size.infinite,
          painter: _LivePainter(
            levels: t!.history,
            everyMs: t.everyMs,
            ms: t.recordedMs,
            loopMs: math.max(1, t.loopMs),
          ),
        );
      case 'saving' || 'done':
        return Center(
          key: const ValueKey('vocal-saving'),
          child: Text(l.editSaveSaving, style: LTType.inter(size: 13, color: LT.t2)),
        );
      case 'error':
        Widget button(String key, String text, VoidCallback onTap, {bool primary = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child:
              primary
                  ? FilledButton(
                    key: ValueKey(key),
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: LT.lime,
                      foregroundColor: LT.bg,
                      minimumSize: const Size(0, 36),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(text),
                  )
                  : OutlinedButton(
                    key: ValueKey(key),
                    onPressed: onTap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LT.t1,
                      minimumSize: const Size(0, 36),
                      side: const BorderSide(color: LT.borderStrong),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(text),
                  ),
        );
        return Center(
          key: const ValueKey('vocal-error'),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Ms(LtIcons.error, size: 34, color: LT.amber),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    t!.errorText,
                    key: const ValueKey('vocal-error-text'),
                    textAlign: TextAlign.center,
                    style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.t1),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  runSpacing: 8,
                  children: [
                    button('vocal-error-close', l.close, t.leave),
                    if (t.permissionDenied) button('vocal-error-settings', l.editOpenSettings, () => openAppSettings()),
                    button('vocal-error-retry', l.retry, t.retry, primary: true),
                  ],
                ),
              ],
            ),
          ),
        );
    }
    if (!has) {
      return Stack(
        key: const ValueKey('vocal-empty'),
        children: [
          const Positioned.fill(child: CustomPaint(painter: _DashPainter())),
          // (the phone's screen says nothing here: the button is beside it)
          if (!phone)
          Align(
            alignment: const Alignment(0, .22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.vocalRecHint,
                    textAlign: TextAlign.center,
                    style: LTType.inter(size: 13, color: LT.t2),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      note!,
                      key: const ValueKey('vocal-note'),
                      textAlign: TextAlign.center,
                      style: LTType.inter(size: 12, color: LT.t3),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }
    final at = playhead;
    return Stack(
      children: [
        Positioned.fill(
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: span.clamp(0.02, 1.0),
            child: CustomPaint(
              key: const ValueKey('vocal-take'),
              painter: _TakePainter(peaks!, accent),
            ),
          ),
        ),
        if (at != null)
          Positioned.fill(
            child: CustomPaint(
              key: const ValueKey('vocal-playhead'),
              painter: _LinePainter(at.clamp(0.0, 1.0), LT.t1),
            ),
          ),
      ],
    );
  }
}

/// Bar / beat (or section) lines down the whole box, their labels on top.
class _RulerPainter extends CustomPainter {
  _RulerPainter(this.marks);
  final List<VocalRulerMark> marks;
  static const double height = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final strong = Paint()..color = LT.borderStrong;
    final weak = Paint()..color = LT.border;
    for (final m in marks) {
      final x = (m.at * size.width).roundToDouble();
      if (m.at > 0) canvas.drawLine(Offset(x, m.strong ? 0 : height), Offset(x, size.height), m.strong ? strong : weak);
      if (m.label.isEmpty) continue;
      final text = TextPainter(
        text: TextSpan(
          text: m.label,
          style: LTType.mono(size: 10, weight: m.strong ? FontWeight.w800 : FontWeight.w500, color: m.strong ? LT.t1 : LT.t3),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      text.paint(canvas, Offset(x + 6, (height - text.height) / 2));
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) => !listEquals(old.marks, marks);
}

/// The recorded take: one bar a peak, across the whole width.
class _TakePainter extends CustomPainter {
  _TakePainter(this.peaks, this.color);
  final List<double> peaks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty || size.width <= 0) return;
    // as many bars as fit 5 px apart (the peaks are resampled to them)
    final n = math.max(1, math.min(peaks.length, (size.width / 5).floor()));
    final slot = size.width / n;
    final width = math.max(1.5, math.min(4.0, slot * .6));
    final paint = Paint()..color = color;
    final room = size.height - 16;
    for (var i = 0; i < n; i++) {
      final from = i * peaks.length ~/ n, to = math.max(from + 1, (i + 1) * peaks.length ~/ n);
      var v = 0.0;
      for (var j = from; j < to && j < peaks.length; j++) {
        v = math.max(v, peaks[j].abs());
      }
      final h = math.max(2.0, v.clamp(0.0, 1.0) * room);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(slot * i + (slot - width) / 2, (size.height - h) / 2, width, h),
          Radius.circular(width / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TakePainter old) => !identical(old.peaks, peaks) || old.color != color;
}

/// The take being recorded: its level readings from the left, each at its
/// time, and a line where the recording is.
class _LivePainter extends CustomPainter {
  _LivePainter({required this.levels, required this.everyMs, required this.ms, required this.loopMs});
  final List<double> levels;
  final int everyMs, ms, loopMs;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = LT.danger;
    final slot = size.width * everyMs / loopMs;
    final width = math.max(1.5, math.min(4.0, slot * .6));
    final room = size.height - 16;
    for (var i = 0; i < levels.length; i++) {
      final x = slot * i + (slot - width) / 2;
      if (x > size.width) break;
      final h = math.max(2.0, levels[i].clamp(0.0, 1.0) * room);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, (size.height - h) / 2, width, h), Radius.circular(width / 2)),
        paint,
      );
    }
    final at = (ms / loopMs).clamp(0.0, 1.0) * size.width;
    canvas.drawLine(Offset(at, 0), Offset(at, size.height), paint..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.ms != ms || !identical(old.levels, levels);
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.at, this.color);
  final double at;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final x = at * size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = color
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.at != at || old.color != color;
}

/// The dashed middle line of an empty box.
class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = LT.borderStrong
          ..strokeWidth = 1.5;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 8, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}
