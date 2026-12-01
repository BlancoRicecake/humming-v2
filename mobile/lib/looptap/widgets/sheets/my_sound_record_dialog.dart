// ui-010 D ("내 소리"): the recording window of a pad sound. It records at
// once (no count-in), shows what comes in, and stops by itself at five
// seconds. The whole take comes back as samples; cutting the quiet ends off
// is the next window's business.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../services/observability_service.dart';
import '../../music/pad_sounds.dart';
import '../../music/wav_codec.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';

/// Record a sound for a pad. The take (mono, [kMySoundRate]) or null when
/// the window was cancelled.
Future<Int16List?> showMySoundRecorder(BuildContext context) => showLtModal<Int16List>(
  context,
  width: 566,
  dismissible: false,
  child: const _Recorder(),
);

class _Recorder extends StatefulWidget {
  const _Recorder();

  @override
  State<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<_Recorder> {
  static const _tick = Duration(milliseconds: 50);
  final AudioRecorder _rec = AudioRecorder();

  /// starting | recording | saving | denied | failed
  String _phase = 'starting';
  int _ms = 0;
  final List<double> _levels = [];
  Timer? _clock;
  Timer? _meter;
  bool _started = false;
  bool _closed = false;
  String? _path;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _closed = true;
    _clock?.cancel();
    _meter?.cancel();
    if (_started) {
      // closed while recording: the take is dropped
      _rec.stop().then<void>(_delete, onError: (Object _) {});
    }
    _rec.dispose();
    super.dispose();
  }

  void _delete(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {
      /* a leftover take in the temp folder */
    }
  }

  Future<InputDevice?> _chosenDevice() async {
    final id = LoopPrefs.instance.humMicId.value;
    if (id.isEmpty) return null;
    try {
      for (final d in await _rec.listInputDevices()) {
        if (d.id == id) return d;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _start() async {
    setState(() {
      _phase = 'starting';
      _ms = 0;
      _levels.clear();
    });
    try {
      if (!await _rec.hasPermission()) {
        if (mounted && !_closed) setState(() => _phase = 'denied');
        return;
      }
      final dir = await getTemporaryDirectory();
      final device = await _chosenDevice();
      if (_closed || !mounted) return;
      final path = '${dir.path}/humtrack_padsound_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _rec.start(
        RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: kMySoundRate,
          numChannels: 1,
          device: device,
          audioInterruption: AudioInterruptionMode.none,
        ),
        path: path,
      );
      _path = path;
      _started = true;
      if (_closed || !mounted) return; // dispose stops and deletes it
      setState(() => _phase = 'recording');
      _clock = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (_phase != 'recording' || !mounted) return;
        setState(() => _ms += 100);
        if (_ms >= kMySoundMaxMs) _finish();
      });
      // the input level, twenty times a second
      _meter = Timer.periodic(_tick, (_) async {
        if (_phase != 'recording' || !mounted) return;
        try {
          final a = await _rec.getAmplitude();
          if (_phase != 'recording' || !mounted) return;
          setState(() => _levels.add(((a.current + 48) / 48).clamp(0.04, 1.0)));
        } catch (_) {
          /* no level this tick */
        }
      });
    } catch (e, st) {
      debugPrint('[mysound] record start failed: $e');
      // ops-001: a recording that would not start leaves a line
      ObservabilityService.instance.report('record', e, st, hint: 'my sound start');
      if (mounted && !_closed) setState(() => _phase = 'failed');
    }
  }

  Future<void> _finish() async {
    if (_phase != 'recording') return;
    setState(() => _phase = 'saving');
    _clock?.cancel();
    _meter?.cancel();
    String? path;
    try {
      path = await _rec.stop();
    } catch (e) {
      debugPrint('[mysound] record stop failed: $e');
    }
    _started = false;
    path ??= _path;
    Int16List? take;
    try {
      if (path != null) {
        final wav = parseWav(File(path).readAsBytesSync());
        if (wav != null && wav.samples.isNotEmpty) {
          final samples =
              wav.sampleRate == kMySoundRate
                  ? wav.samples
                  : resampleLinear(wav.samples, wav.sampleRate, kMySoundRate);
          final max = kMySoundRate * kMySoundMaxMs ~/ 1000;
          take = pcm16Of(samples.length > max ? Float32List.sublistView(samples, 0, max) : samples);
        }
      }
    } catch (e) {
      debugPrint('[mysound] take unreadable: $e');
    }
    _delete(path);
    if (!mounted || _closed) return;
    if (take == null) {
      setState(() => _phase = 'failed');
      return;
    }
    Navigator.of(context).pop(take);
  }

  String _clockText(int ms) => '0:${(ms ~/ 1000).toString().padLeft(2, '0')}.${ms % 1000 ~/ 100}';

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final problem = _phase == 'denied' || _phase == 'failed';
    final recording = _phase == 'recording';
    return Column(
      key: const ValueKey('my-sound-recorder'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: recording ? LT.danger : LT.t3,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                problem ? l.mySoundRecord : (recording || _phase == 'saving' ? l.mySoundRecording : l.mySoundStarting),
                key: const ValueKey('my-sound-recorder-title'),
                style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
            if (!problem)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _clockText(_ms),
                      style: LTType.mono(size: 13, weight: FontWeight.w700, color: LT.danger),
                    ),
                    TextSpan(
                      text: ' / 0:${(kMySoundMaxMs ~/ 1000).toString().padLeft(2, '0')}',
                      style: LTType.mono(size: 13, color: LT.t3),
                    ),
                  ],
                ),
                key: const ValueKey('my-sound-recorder-clock'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          switch (_phase) {
            'denied' => l.mySoundMicDenied,
            'failed' => l.mySoundMicFailed,
            _ => l.mySoundRecordHint,
          },
          key: const ValueKey('my-sound-recorder-hint'),
          style: LTType.inter(size: 13, color: problem ? LT.t1 : LT.t2, height: 1.4),
        ),
        if (!problem) ...[
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('my-sound-recorder-wave'),
            height: 90,
            decoration: BoxDecoration(
              color: LT.bg,
              borderRadius: BorderRadius.circular(LTRadius.card),
              border: Border.all(color: LT.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
              painter: _LevelPainter(_levels, kMySoundMaxMs ~/ _tick.inMilliseconds),
              size: Size.infinite,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const ValueKey('my-sound-recorder-cancel'),
              onPressed: _phase == 'saving' ? null : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: LT.t1,
                minimumSize: const Size(64, 40),
                side: const BorderSide(color: LT.borderStrong),
              ),
              child: Text(l.cancel),
            ),
            if (problem)
              FilledButton(
                key: const ValueKey('my-sound-recorder-retry'),
                onPressed: _start,
                style: FilledButton.styleFrom(
                  backgroundColor: LT.lime,
                  foregroundColor: LT.bg,
                  minimumSize: const Size(64, 40),
                ),
                child: Text(l.retry),
              )
            else
              FilledButton.icon(
                key: const ValueKey('my-sound-recorder-stop'),
                onPressed: recording ? _finish : null,
                style: FilledButton.styleFrom(
                  backgroundColor: LT.danger,
                  foregroundColor: LT.t1,
                  minimumSize: const Size(84, 40),
                ),
                icon: const Ms(LtIcons.stop, size: 16, color: LT.t1),
                label: Text(l.mySoundStop),
              ),
          ],
        ),
      ],
    );
  }
}

/// The level of every tick so far as bars, left to right; [slots] ticks fill
/// the width.
class _LevelPainter extends CustomPainter {
  _LevelPainter(List<double> levels, this.slots) : levels = List.of(levels);
  final List<double> levels;
  final int slots;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.width - 24) / slots;
    final mid = size.height / 2;
    final paint =
        Paint()
          ..color = LT.danger
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (step * .55).clamp(1.5, 4.0);
    for (var i = 0; i < levels.length && i < slots; i++) {
      final x = 12 + step * (i + .5);
      final h = (size.height - 24) * levels[i] / 2;
      canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
    }
  }

  @override
  bool shouldRepaint(_LevelPainter old) => !listEquals(old.levels, levels);
}
