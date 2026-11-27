// LoopTap — Hum-to-MIDI modal (README §9). Records the user's hum IN TIME with
// the loop: a count-in, then recording starts on the downbeat while the loop
// plays back, for exactly one loop length. Because capture starts at the
// downbeat, audio t=0 ≈ loop step 0, so the engine's grid snap lands cleanly.
// On Convert it passes the recorded file to [onConvert] (which sends it to the
// humming→MIDI engine and inserts the result). Falls back gracefully on failure.
import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/services.dart' show PlatformException;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../audio/container.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../audio/headset.dart';
import '../../../audio/synth.dart';
import '../../../services/product_analytics.dart';
import '../../music/hum_conversion.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';

export '../../music/hum_conversion.dart';

Future<void> showHumModal(
  BuildContext context, {
  required String trackLabel,
  required Color accent,
  required Future<HumConversionResult> Function(HumConversionRequest request)
  onConvert,
  required int bpm,
  required int bars,
  int countInBeats = 4,
  void Function(bool accent)? onClick,
  VoidCallback? startBacking,
  VoidCallback? stopBacking,
  int? maxMs,
  ValueChanged<int>? onRecordedMs,
  bool beatbox = false,
}) {
  return showLtModal(
    context,
    width: 440,
    dismissible: false,
    child: _HumModal(
      trackLabel: trackLabel,
      accent: accent,
      onConvert: onConvert,
      bpm: bpm,
      bars: bars,
      countInBeats: countInBeats,
      onClick: onClick,
      startBacking: startBacking,
      stopBacking: stopBacking,
      maxMs: maxMs,
      onRecordedMs: onRecordedMs,
      beatbox: beatbox,
    ),
  );
}

class _HumModal extends StatefulWidget {
  const _HumModal({
    required this.trackLabel,
    required this.accent,
    required this.onConvert,
    required this.bpm,
    required this.bars,
    this.countInBeats = 4,
    this.onClick,
    this.startBacking,
    this.stopBacking,
    this.maxMs,
    this.onRecordedMs,
    this.beatbox = false,
  });

  /// ui-010 B.5 (desktop drum track): the same take and conversion, named
  /// "beatbox", saying which three sounds are understood.
  final bool beatbox;
  final String trackLabel;
  final Color accent;
  final Future<HumConversionResult> Function(HumConversionRequest request)
  onConvert;
  final int bpm;
  final int bars;
  final int countInBeats;
  final void Function(bool accent)? onClick;
  final VoidCallback? startBacking;
  final VoidCallback? stopBacking;

  /// Longest take before an automatic stop (default: one loop pass). The
  /// guided start lets the user stop it (up to 20 s, 2026-11-02).
  final int? maxMs;

  /// How long the take was (ms), told just before conversion.
  final ValueChanged<int>? onRecordedMs;

  @override
  State<_HumModal> createState() => _HumModalState();
}

class _HumModalState extends State<_HumModal> with WidgetsBindingObserver {
  final AudioRecorder _rec = AudioRecorder();
  String _phase =
      'countin'; // countin | listen | converting | conversionError | done | error
  // Error CODE (not text) — the message is localized in build(), so _fail can
  // run after an await without touching context.
  String _errorCode = '';
  int _ms = 0;
  int _count = 0; // count-in beats remaining (overlay)
  bool _backingOn = false;
  // True once _rec.start() flipped the session to .playAndRecord (and we rebuilt
  // the synth output under it). Gates the restore-to-.playback rebuild on stop so
  // we don't reconfigure output when recording never actually started.
  bool _recStarted = false;
  bool _finishing =
      false; // _finish re-entrancy guard (auto-stop + Convert tap)
  bool _closed = false; // cancelled/disposed — in-flight awaits must bail
  bool _checkingPermission = false;
  bool _permissionDenied = false; // error phase offers "Open Settings"
  String? _recordingPath;
  String? _conversionError;
  HumConversionRequest? _activeRequest;
  bool _confirmingDiscard = false;
  BuildContext? _discardDialogContext;
  Timer? _doneTimer;
  // waveform driven by REAL mic amplitude — bars only move when you actually
  // make sound (silence stays flat), so it reflects the input.
  List<double> _levels = List.filled(40, 0.04);
  Timer? _msTimer;
  Timer? _autoStop;
  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<RecordState>? _stateSub;

  // One loop pass length (LoopTap is 4/4 → bars * 4 beats).
  int get _loopMs => (widget.bars * 4 * 60000 / widget.bpm).round();
  int get _beatMs => (60000 / widget.bpm).round();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _count = widget.countInBeats; // shown while the permission prompt is up
    _requestPermissionThenCountIn();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closed = true;
    _doneTimer?.cancel();
    _activeRequest?.cancel();
    _releaseRecording();
    _msTimer?.cancel();
    _autoStop?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _rec.dispose();
    widget.stopBacking?.call();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden) {
      return;
    }
    if (_checkingPermission) return; // the system permission sheet may pause us
    unawaited(_abortForLifecycle());
  }

  Future<void> _abortForLifecycle() async {
    if (_closed || _finishing || (_phase != 'countin' && _phase != 'listen')) {
      return;
    }
    _finishing = true;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    String? path;
    if (_recStarted) {
      try {
        path = await _rec.stop();
      } catch (_) {}
    }
    _deleteQuiet(path);
    await _restoreOutput();
    _finishing = false;
    if (_closed) return;
    ProductAnalytics.instance.track(
      ProductEvent.recordingInterrupted,
      properties: const {'feature': 'hum_recording', 'error_code': 'lifecycle'},
    );
    _fail('interrupted');
  }

  /// Mic permission BEFORE the count-in — the OS prompt would otherwise pop
  /// mid-count and the take would start while the user is still answering it.
  Future<void> _requestPermissionThenCountIn() async {
    if (_checkingPermission || _closed || !mounted) return;
    _checkingPermission = true;
    bool granted;
    try {
      granted = await _rec.hasPermission();
    } catch (_) {
      granted = false;
    } finally {
      _checkingPermission = false;
    }
    if (_closed || !mounted) return;
    if (!granted) {
      _permissionDenied = true;
      _fail('permission');
      return;
    }
    _permissionDenied = false;
    _startCountIn();
  }

  // dBFS (negative) → 0..1; below ~ -48 dB reads as silence (flat bars).
  double _norm(double dbfs) => ((dbfs + 48) / 48).clamp(0.04, 1.0);

  // Count the user in (accented downbeat, then plain clicks), then capture.
  void _startCountIn() {
    setState(() {
      _phase = 'countin';
      _count = widget.countInBeats;
    });
    widget.onClick?.call(true);
    void tick() {
      _autoStop = Timer(Duration(milliseconds: _beatMs), () {
        if (!mounted) return;
        _count -= 1;
        if (_count <= 0) {
          _beginCapture();
        } else {
          setState(() {});
          widget.onClick?.call(false);
          tick();
        }
      });
    }

    tick();
  }

  Future<void> _beginCapture() async {
    final platform = RecordingPlatform.current();
    RecordingChoice? choice;
    try {
      final dir = await getTemporaryDirectory();
      // Opus + 플랫폼별 컨테이너(.caf/.ogg) — AAC .m4a 는 stop() 직후 moov atom
      // finalize 가 안 끝나 partial file 로 업로드되던 회귀 fix. Android API 29
      // 미만은 Opus 인코더가 없어 AAC-LC(.m4a) 로 폴백 (audit A3). Windows 는
      // record_windows 에 Opus 출력이 없어 WAV (QA 2026-10-30 P1-01).
      choice = selectHumRecording(
        platform: platform,
        androidSdkInt: await androidSdkInt(),
      );
      // The plugin's own answer, once: an encoder it rejects falls back to WAV
      // (container + extension together), never a codec start() would refuse.
      if (!await _rec.isEncoderSupported(choice.encoder)) {
        const wav = RecordingChoice(RecordingCodec.wav, '.wav');
        if (choice != wav && await _rec.isEncoderSupported(wav.encoder)) {
          debugPrint(
            '[hum] ${platform.name}: ${choice.codec.name} unsupported -> wav',
          );
          choice = wav;
        } else {
          debugPrint('[hum] ${platform.name}: no supported recording codec');
          if (!_closed && _phase == 'countin') _fail('codec');
          return;
        }
      }
      if (_closed || _finishing || _phase != 'countin' || !mounted) return;
      final path =
          '${dir.path}/humtrack_hum_${DateTime.now().millisecondsSinceEpoch}${choice.extension}';
      // Record at the device's CURRENT output rate (iOS), not a fixed 16k. On
      // iOS record_ios pins the shared session to config.sampleRate and never
      // restores it; a lower rate (16k) drags the hardware down and the synth
      // output keeps crackling AFTER recording. Matching the live rate = no drag,
      // so output stays clean once recording stops. Fallback 16000 off iOS.
      final deviceRate = await outputSampleRate() ?? 16000;
      debugPrint('[hum] >>> rec start, recordRate=$deviceRate codec=$choice');
      await _rec.start(
        RecordConfig(
          encoder: choice.encoder,
          sampleRate: deviceRate,
          numChannels: 1,
          // see vocal_record_modal: keep the recorder off Bluetooth SCO so it
          // doesn't disconnect the synth's Oboe output stream on Android.
          androidConfig: const AndroidRecordConfig(manageBluetooth: false),
          // Never let the plugin pause the take on its own (phone call, Siri,
          // Android focus loss) — a silently paused take resumes with a hole
          // in it. We watch the state stream instead and fail loudly (A4).
          audioInterruption: AudioInterruptionMode.none,
        ),
        path: path,
      );
      _recStarted = true;
      if (_closed || _finishing || _phase != 'countin' || !mounted) {
        // cancelled while start() was in flight — stop what we just started
        String? stoppedPath;
        try {
          stoppedPath = await _rec.stop();
        } catch (_) {}
        _deleteQuiet(stoppedPath);
        await _restoreOutput();
        return;
      }
      _stateSub = _rec.onStateChanged().listen(_onRecordState);
      ProductAnalytics.instance.track(
        ProductEvent.recordingStarted,
        properties: const {'feature': 'hum_recording'},
      );
      // _rec.start just flipped the shared AVAudioSession to .playAndRecord,
      // which corrupts the synth's already-running output pipe (RemoteIO) →
      // crackle. Rebuild that pipe under .playAndRecord so the backing plays
      // cleanly during the hum. The rebuild's setCategory drops
      // .defaultToSpeaker, so with NO headset force the built-in speaker
      // (otherwise it'd play out the quiet receiver); with a headset leave the
      // route alone so the backing stays in the earphones (A11). iOS-only.
      await SynthEngine().rebuildOutput(forRecording: true);
      if (await headsetRoute() == HeadsetRoute.none) {
        await overrideOutputToSpeaker();
      }
      // Cancel / lifecycle abort may have landed during the awaits above —
      // starting the backing now would leave it playing with no modal.
      if (_closed || _finishing || _phase != 'countin' || !mounted) {
        String? p;
        try {
          p = await _rec.stop();
        } catch (_) {}
        _deleteQuiet(p);
        await _restoreOutput();
        return;
      }
      // Start the loop backing on the downbeat, right after recording opens, so
      // audio t≈0 lines up with loop step 0 (the engine absorbs the small
      // constant latency via its grid-phase estimate).
      widget.startBacking?.call();
      _backingOn = true;
      if (!mounted) return;
      setState(() {
        _phase = 'listen';
        _ms = 0;
      });
      _msTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (_phase == 'listen' && mounted) setState(() => _ms += 100);
      });
      _ampSub = _rec
          .onAmplitudeChanged(const Duration(milliseconds: 70))
          .listen((a) {
            if (_phase == 'listen' && mounted) {
              setState(
                () => _levels = [..._levels.sublist(1), _norm(a.current)],
              );
            }
          });
      // One loop pass (or the caller's maximum), then convert automatically;
      // the Convert button stops earlier.
      _autoStop = Timer(
        Duration(milliseconds: widget.maxMs ?? _loopMs),
        _finish,
      );
    } catch (e) {
      // Minimal diagnostics: platform, codec, error type / code. No paths, no
      // audio, no user data.
      debugPrint(
        '[hum] rec start failed: platform=${platform.name} codec=$choice '
        'error=${e.runtimeType}${e is PlatformException ? ' code=${e.code}' : ''}',
      );
      if (!_closed && _phase == 'countin') _fail('unavailable');
    }
  }

  void _stopBacking() {
    if (_backingOn) {
      widget.stopBacking?.call();
      _backingOn = false;
    }
  }

  void _fail(String code) {
    _stopBacking();
    if (!mounted) return;
    setState(() {
      _phase = 'error';
      _errorCode = code;
    });
  }

  String _errorText(L10n l) => switch (_errorCode) {
    'permission' => l.editMicPermNeededTitle,
    'unavailable' => l.ltRecErrUnavailable,
    'codec' => l.ltRecErrNoCodec,
    'interrupted' => l.ltRecErrInterrupted,
    _ => l.ltRecErrNoAudio,
  };

  /// record left the session in .playAndRecord; restore .playback and rebuild
  /// the output pipe so pad taps / playback are clean after the hum. Runs once
  /// per started take (guarded by [_recStarted]).
  Future<void> _restoreOutput() async {
    if (!_recStarted) return;
    _recStarted = false;
    await SynthEngine().rebuildOutput(forRecording: false);
  }

  // The recorder paused underneath us (system interruption the plugin could
  // not ignore). The take would have a hole in it — abort it with a clear
  // message instead of converting a truncated hum.
  Future<void> _onRecordState(RecordState s) async {
    if (s != RecordState.pause || _phase != 'listen' || _finishing) return;
    _finishing = true;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stopBacking();
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    _deleteQuiet(path);
    await _restoreOutput();
    _finishing = false;
    _fail('interrupted');
  }

  static void _deleteQuiet(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Future<void> _finish() async {
    if (_finishing || _phase != 'listen') {
      return; // auto-stop + Convert tap race
    }
    _finishing = true;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    _recordingPath = path;
    await _restoreOutput();
    if (_closed || !mounted) {
      _releaseRecording();
      return;
    }
    if (path == null) {
      _finishing = false;
      _fail('noaudio');
      return;
    }
    widget.onRecordedMs?.call(_ms);
    await _convertRecording();
  }

  /// The modal owns this file through all attempts. In particular, neither a
  /// timeout nor dismissing an error message transfers/deletes the recording.
  Future<void> _convertRecording() async {
    final path = _recordingPath;
    if (_closed || !mounted || path == null || _activeRequest != null) return;
    final request = HumConversionRequest(path);
    _activeRequest = request;
    setState(() {
      _phase = 'converting';
      _conversionError = null;
    });
    HumConversionResult result;
    try {
      result = await widget.onConvert(request);
    } catch (_) {
      result = const HumConversionResult.failure();
    } finally {
      _activeRequest = null;
      // Do not remove a file while the callback may still be reading it.
      if (_closed || request.cancelled) _releaseRecording();
    }
    if (_closed || !mounted) return;
    if (result.status != HumConversionStatus.failure) _closeDiscardPrompt();
    if (result.status == HumConversionStatus.cancelled) {
      await _cancel();
      return;
    }
    if (result.status == HumConversionStatus.failure) {
      setState(() {
        _phase = 'conversionError';
        _conversionError = result.message;
      });
      return;
    }
    _releaseRecording();
    setState(() => _phase = 'done');
    _doneTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted && !_closed) Navigator.of(context).pop();
    });
  }

  void _releaseRecording() {
    if (_activeRequest != null) return;
    final path = _recordingPath;
    _recordingPath = null;
    _deleteQuiet(path);
  }

  void _closeDiscardPrompt() {
    final dialogContext = _discardDialogContext;
    if (dialogContext != null &&
        dialogContext.mounted &&
        ModalRoute.of(dialogContext)?.isCurrent == true) {
      Navigator.of(dialogContext).pop(false);
    }
  }

  /// An accidental Escape/system back must not silently discard a failed take.
  Future<void> _requestClose() async {
    if (_closed || _confirmingDiscard) return;
    if (_recordingPath == null || _phase == 'done') {
      await _cancel();
      return;
    }
    _confirmingDiscard = true;
    final l = L10n.of(context);
    bool? discard;
    try {
      discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          _discardDialogContext = dialogContext;
          return AlertDialog(
            title: Text(l.ltHumDiscardTitle),
            content: Text(l.ltHumDiscardBody),
            actions: [
              TextButton(
                autofocus: true,
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l.ltHumKeepRecording),
              ),
              TextButton(
                key: const ValueKey('hum-confirm-discard'),
                onPressed: () {
                  _activeRequest?.cancel();
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(l.ltHumDiscardRecording),
              ),
            ],
          );
        },
      );
    } finally {
      _confirmingDiscard = false;
      _discardDialogContext = null;
    }
    if (discard == true && mounted && !_closed) await _cancel();
  }

  Future<void> _cancel() async {
    if (_closed) return; // Close + Cancel double-tap → single pop
    _closed = true;
    _doneTimer?.cancel();
    _activeRequest?.cancel();
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    String? path;
    if (!_finishing) {
      try {
        path = await _rec.stop();
      } catch (_) {}
    }
    _deleteQuiet(path);
    _releaseRecording();
    await _restoreOutput();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final time = '0:${(_ms ~/ 1000).toString().padLeft(2, '0')}';
    final subtitle = switch (_phase) {
      'countin' || 'listen' when widget.beatbox => l.beatboxHint,
      'countin' => l.ltHumCountIn,
      'listen' => l.ltHumListen,
      'converting' => l.ltHumConverting,
      'conversionError' => _conversionError ?? l.ltHumConversionFailed,
      'error' => _errorText(l),
      _ => l.ltHumDone,
    };
    // System back must run _cancel (stop recorder, delete temp file,
    // restore the output session) like vocal_record_modal does.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Ms(widget.beatbox ? LtIcons.mic : LtIcons.graphicEq, size: 18, color: widget.accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.beatbox ? l.beatboxTitle : l.ltHumModalTitle(widget.trackLabel),
                  textAlign: TextAlign.center,
                  style: LTType.inter(
                    size: 16,
                    weight: FontWeight.w800,
                    color: LT.t1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: _phase == 'error' || _phase == 'conversionError',
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: LTType.inter(
                size: 12,
                color:
                    _phase == 'error' || _phase == 'conversionError'
                        ? LT.danger
                        : LT.t2,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 70,
            child: Center(
              child:
                  _phase == 'done'
                      ? Ms(
                        LtIcons.checkCircle,
                        size: 48,
                        color: widget.accent,
                        fill: 1,
                      )
                      : _phase == 'error' || _phase == 'conversionError'
                      ? Ms(LtIcons.info, size: 44, color: LT.danger)
                      : _phase == 'countin'
                      ? Text(
                        '$_count',
                        textScaler: TextScaler.noScaling,
                        style: LTType.mono(
                          size: 48,
                          weight: FontWeight.w800,
                          color: widget.accent,
                        ),
                      )
                      : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final l in _levels)
                              Container(
                                width: 5,
                                height: (l * (_phase == 'listen' ? 64 : 24))
                                    .clamp(6, 64),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      _phase == 'listen'
                                          ? widget.accent
                                          : LT.t3,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                      ),
            ),
          ),
          if (widget.beatbox && (_phase == 'countin' || _phase == 'listen')) ...[
            const SizedBox(height: 14),
            Wrap(
              key: const ValueKey('beatbox-sounds'),
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (text, color) in [
                  (l.beatboxKick, LT.amber),
                  (l.beatboxSnare, LT.lime),
                  (l.beatboxHihat, LT.blue),
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: color),
                    ),
                    child: Text(text, style: LTType.inter(size: 12, color: LT.t1)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l.beatboxOnly, textAlign: TextAlign.center, style: LTType.inter(size: 11, color: LT.t3)),
          ],
          const SizedBox(height: 22),
          if (_phase == 'listen')
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: LT.danger,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  time,
                  style: LTType.mono(
                    size: 14,
                    weight: FontWeight.w700,
                    color: LT.danger,
                  ),
                ),
                const SizedBox(width: 14),
                _solidBtn(l.ltHumConvert, _finish),
                const SizedBox(width: 14),
                _ghostBtn(l.cancel, _cancel),
              ],
            )
          else if (_phase == 'countin')
            _ghostBtn(l.cancel, _cancel)
          else if (_phase == 'converting')
            TextButton(
              key: const ValueKey('hum-cancel-conversion'),
              autofocus: true,
              style: TextButton.styleFrom(
                foregroundColor: LT.t2,
                minimumSize: const Size(0, 48),
              ),
              onPressed: _requestClose,
              child: Text(l.cancel),
            )
          else if (_phase == 'conversionError') ...[
            Text(
              l.ltHumRecordingKept,
              textAlign: TextAlign.center,
              style: LTType.inter(size: 13, color: LT.t1, height: 1.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('hum-retry-recording'),
                  autofocus: true,
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.accent,
                    foregroundColor: LT.bg,
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _convertRecording,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(l.ltHumRetryRecording),
                ),
                TextButton(
                  key: const ValueKey('hum-discard-recording'),
                  style: TextButton.styleFrom(
                    foregroundColor: LT.t2,
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _requestClose,
                  child: Text(l.ltHumDiscardRecording),
                ),
              ],
            ),
          ] else if (_phase == 'error')
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_permissionDenied) ...[
                  _solidBtn(l.retry, _requestPermissionThenCountIn),
                  const SizedBox(width: 8),
                  _ghostBtn(l.editOpenSettings, () => openAppSettings()),
                  const SizedBox(width: 8),
                ],
                _ghostBtn(l.close, _cancel),
              ],
            ),
        ],
      ),
    );
  }

  Widget _ghostBtn(String label, VoidCallback onTap) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
    child: Text(
      label,
      style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t2),
    ),
  );

  Widget _solidBtn(String label, VoidCallback onTap) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      backgroundColor: widget.accent,
      foregroundColor: LT.bg,
    ),
    child: Text(
      label,
      style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.bg),
    ),
  );
}
