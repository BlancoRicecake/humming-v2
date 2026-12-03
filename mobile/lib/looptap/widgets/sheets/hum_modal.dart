// LoopTap — Hum-to-MIDI modal (README §9). Records the user's hum IN TIME with
// the loop: a count-in, then recording starts on the downbeat while the loop
// plays back, for exactly one loop length. Because capture starts at the
// downbeat, audio t=0 ≈ loop step 0, so the engine's grid snap lands cleanly.
// On Convert it passes the recorded file to [onConvert] (which sends it to the
// humming→MIDI engine and inserts the result). Falls back gracefully on failure.
import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:flutter/services.dart' show PlatformException;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../audio/container.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../audio/headset.dart';
import '../../../audio/synth.dart';
import '../../../services/product_analytics.dart';
import '../../music/hum_conversion.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../beat_flash.dart';
import '../listen_mode_switch.dart';
import 'lt_modal.dart';
import '../../../services/observability_service.dart';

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
  ValueListenable<BeatTick?>? beat,
  bool listenSwitch = false,
}) {
  return showLtModal(
    context,
    width: 440,
    dismissible: false,
    // ui-028: through speakers the window's border shows the beat
    frame:
        beat == null
            ? null
            : (card) => BeatFlash(
              key: const ValueKey('hum-beat-flash'),
              signal: beat,
              bpm: bpm,
              radius: LTRadius.sheet,
              child: card,
            ),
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
      beat: beat,
      listenSwitch: listenSwitch,
    ),
  );
}

/// What the full-screen look draws: the take's state, and what its buttons
/// do (ui-006 B).
typedef HumTakeScreenBuilder =
    Widget Function(BuildContext context, HumTakeState take);

/// The ready screen's microphone: nothing to say yet (or the level cannot be
/// read here), sound is coming in, or it has been quiet for a while.
enum HumMic { unknown, ok, silent }

/// One hum take: the count-in, the recording in time with the loop, the
/// conversion and its retry. Two looks share it: the 440 px window
/// ([showHumModal]) and the full screen of "start with a hum" ([screen]).
class HumTake extends StatefulWidget {
  const HumTake({
    super.key,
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
    this.beat,
    this.listenSwitch = false,
    this.screen,
    this.onExit,
    this.onDone,
  });

  /// ui-028 (desktop): the beats of a take that is not heard (through
  /// speakers the click would be recorded). The caller's [onClick] and
  /// backing tell it instead of sounding; the window look shows it.
  final ValueListenable<BeatTick?>? beat;

  /// The window look: the "listening on headphones" switch under the title
  /// (count-in and recording; a change is followed from the next beat).
  final bool listenSwitch;

  /// ui-006 B: the full-screen look. It starts on a "ready" screen (the
  /// count-in waits for [HumTakeState.startTake]), nothing closes by itself
  /// ([onExit], [onDone]) and "cancel" goes back to the ready screen.
  final HumTakeScreenBuilder? screen;

  /// The take was left ([HumTakeState.leave]). The window look pops its
  /// route instead.
  final VoidCallback? onExit;

  /// The conversion put its notes in (screen look; the window look shows a
  /// check mark and closes).
  final VoidCallback? onDone;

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
  State<HumTake> createState() => HumTakeState();
}

/// The window look ([showHumModal]).
class _HumModal extends HumTake {
  const _HumModal({
    required super.trackLabel,
    required super.accent,
    required super.onConvert,
    required super.bpm,
    required super.bars,
    super.countInBeats,
    super.onClick,
    super.startBacking,
    super.stopBacking,
    super.maxMs,
    super.onRecordedMs,
    super.beatbox,
    super.beat,
    super.listenSwitch,
  });
}

class HumTakeState extends State<HumTake> with WidgetsBindingObserver {
  final AudioRecorder _rec = AudioRecorder();
  // ready (screen look only) | countin | listen | converting |
  // conversionError | done | error
  String _phase = 'countin';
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
    if (_screen) {
      _phase = 'ready';
      _levels = List.filled(72, 0.04);
      _queue(_startMonitor);
    } else {
      _requestPermissionThenCountIn();
    }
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
    _monitorTimer?.cancel();
    _monitorSub?.cancel();
    if (_monitorOn) {
      // the level-only recording: stop it, then take its file away
      final path = _monitorPath;
      unawaited(
        _rec.stop().then<void>(
          (stopped) => _deleteQuiet(stopped ?? path),
          onError: (Object _) {},
        ),
      );
    }
    _rec.dispose();
    widget.stopBacking?.call();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // the ready screen's level meter comes back with the window
      if (_screen && _phase == 'ready') _queue(_startMonitor);
      return;
    }
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden) {
      return;
    }
    if (_checkingPermission) return; // the system permission sheet may pause us
    if (_phase == 'ready') {
      _queue(_stopMonitor); // no microphone held open behind a hidden window
      return;
    }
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

  // ── the full-screen look (ui-006 B) ──────────────────────────────────
  bool get _screen => widget.screen != null;

  /// Bumped whenever the take in flight is given up ("cancel", "start
  /// over"): what was still waiting on the recorder knows it is stale.
  int _takeSerial = 0;
  bool _stale(int take) =>
      _closed ||
      _finishing ||
      _phase != 'countin' ||
      take != _takeSerial ||
      !mounted;

  /// ready | countin | listen | converting | conversionError | done | error
  String get phase => _phase;

  /// Count-in beats still to come, of [HumTake.countInBeats].
  int get count => _count;
  int get recordedMs => _ms;
  int get maxMs => widget.maxMs ?? _loopMs;
  List<double> get levels => _levels;
  bool get permissionDenied => _permissionDenied;
  bool get hasRecording => _recordingPath != null;
  String? get conversionError => _conversionError;
  String errorText(L10n l) => _errorText(l);

  // Recorder work of the screen look runs one after the other: the level
  // meter's start / stop, giving a take up, the next start.
  Future<void> _ops = Future<void>.value();
  Future<void> _queue(Future<void> Function() op) =>
      _ops = _ops.then((_) => op()).catchError((Object _) {});

  // The ready screen's microphone row. Reading the input level needs an
  // open microphone: a recording nobody keeps runs while that screen is up.
  List<InputDevice> _devices = const [];
  bool _monitorOn = false;
  String? _monitorPath;
  StreamSubscription<Amplitude>? _monitorSub;
  Timer? _monitorTimer;
  double _inputLevel = 0;
  int _quietTicks = 0;
  bool _heard = false;
  bool _starting = false;
  static const _levelEvery = Duration(milliseconds: 70);
  static const _quietAfter = 43; // 3 s of level readings

  List<InputDevice> get devices => _devices;

  /// The microphone chosen for humming, or null = the system default (also
  /// when the saved one is not there any more).
  InputDevice? get device {
    final id = LoopPrefs.instance.humMicId.value;
    if (id.isEmpty) return null;
    for (final d in _devices) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// 0..1, or null when the level cannot be read here (no meter then).
  double? get inputLevel => _monitorOn ? _inputLevel : null;

  HumMic get mic {
    if (!_monitorOn) return HumMic.unknown;
    if (_quietTicks >= _quietAfter) return HumMic.silent;
    return _heard ? HumMic.ok : HumMic.unknown;
  }

  /// The saved microphone as the recorder wants it; null = the default.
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

  Future<void> _startMonitor() async {
    if (_closed || !mounted || _phase != 'ready' || _monitorOn) return;
    try {
      _checkingPermission = true;
      bool granted;
      try {
        granted = await _rec.hasPermission();
      } finally {
        _checkingPermission = false;
      }
      if (!granted || _closed || !mounted || _phase != 'ready') return;
      var devices = const <InputDevice>[];
      try {
        devices = await _rec.listInputDevices();
      } catch (_) {}
      if (_closed || !mounted) return;
      setState(() => _devices = devices);
      if (_phase != 'ready') return;
      if (!await _rec.isEncoderSupported(AudioEncoder.wav)) return;
      final dir = await getTemporaryDirectory();
      if (_closed || !mounted || _phase != 'ready') return;
      _sweepLevelFiles(dir.path);
      final path =
          '${dir.path}/$_levelFile${DateTime.now().millisecondsSinceEpoch}.wav';
      await _rec.start(
        RecordConfig(
          encoder: AudioEncoder.wav,
          numChannels: 1,
          device: device,
          androidConfig: const AndroidRecordConfig(manageBluetooth: false),
          audioInterruption: AudioInterruptionMode.none,
        ),
        path: path,
      );
      if (_closed || !mounted || _phase != 'ready') {
        String? stopped;
        try {
          stopped = await _rec.stop();
        } catch (_) {}
        _deleteQuiet(stopped ?? path);
        return;
      }
      _monitorPath = path;
      _monitorOn = true;
      _inputLevel = 0;
      _quietTicks = 0;
      _heard = false;
      _monitorSub = _rec.onAmplitudeChanged(_levelEvery).listen(_onLevel);
      // nobody keeps this file: start a new one now and then
      _monitorTimer = Timer(const Duration(seconds: 30), () {
        _queue(_stopMonitor);
        _queue(_startMonitor);
      });
      setState(() {});
    } catch (e) {
      // no meter on this machine: the row shows the device name only
      debugPrint('[hum] input level unavailable: ${e.runtimeType}');
    }
  }

  void _onLevel(Amplitude a) {
    if (!_monitorOn || !mounted || _phase != 'ready') return;
    final level = ((a.current + 60) / 60).clamp(0.0, 1.0);
    setState(() {
      // falls back slowly, so the bar is readable
      _inputLevel = level > _inputLevel ? level : _inputLevel * .8;
      if (a.current > -42) {
        _heard = true;
        _quietTicks = 0;
      } else {
        _quietTicks++;
      }
    });
  }

  Future<void> _stopMonitor() async {
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _monitorSub?.cancel();
    _monitorSub = null;
    if (!_monitorOn) return;
    _monitorOn = false;
    final path = _monitorPath;
    _monitorPath = null;
    String? stopped;
    try {
      stopped = await _rec.stop();
    } catch (_) {}
    _deleteQuiet(stopped ?? path);
    if (mounted && !_closed) setState(() {});
  }

  static const _levelFile = 'humtrack_hum_level_';

  /// Level files a closed window left behind.
  static void _sweepLevelFiles(String dir) {
    try {
      for (final f in Directory(dir).listSync()) {
        if (f is File && f.uri.pathSegments.last.startsWith(_levelFile)) {
          _deleteQuiet(f.path);
        }
      }
    } catch (_) {}
  }

  /// Ready screen: another microphone (null = the system default). Saved,
  /// and the meter moves to it.
  Future<void> pickDevice(InputDevice? d) async {
    await LoopPrefs.instance.setHumMic(d?.id ?? '', d?.label ?? '');
    if (_closed || !mounted) return;
    setState(() {});
    if (_phase == 'ready') {
      _queue(_stopMonitor);
      _queue(_startMonitor);
    }
  }

  /// Ready screen: the count-in starts (after the microphone permission).
  Future<void> startTake() async {
    if (_closed || !_screen || _phase != 'ready' || _starting) return;
    _starting = true;
    try {
      await _queue(_stopMonitor);
    } finally {
      _starting = false;
    }
    if (_closed || !mounted || _phase != 'ready') return;
    await _requestPermissionThenCountIn();
  }

  /// Recording: "I'm done" (the conversion follows).
  Future<void> finishTake() => _finish();

  /// Recording: throw this take away and count in again.
  Future<void> restartTake() async {
    if (_closed || !_screen || _finishing || _phase != 'listen') return;
    final take = ++_takeSerial;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    setState(() {
      _phase = 'countin';
      _count = widget.countInBeats;
      _ms = 0;
      _levels = List.filled(_levels.length, 0.04);
    });
    await _queue(_dropTake);
    if (_closed || !mounted || _phase != 'countin' || take != _takeSerial) {
      return;
    }
    _startCountIn();
  }

  /// Stop the recorder and throw away what it wrote.
  Future<void> _dropTake() async {
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    _deleteQuiet(path);
    await _restoreOutput();
  }

  /// "Cancel" of the screen look: whatever is going on (count-in, take,
  /// conversion, an error) is given up, its recording is thrown away, and
  /// the ready screen is back.
  Future<void> backToReady() async {
    if (_closed || !_screen || _phase == 'ready' || _phase == 'done') return;
    _takeSerial++;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    // a conversion in flight deletes its own file once its callback is back
    final active = _activeRequest;
    if (active != null) {
      active.cancel();
      _activeRequest = null;
      _recordingPath = null;
    } else {
      _releaseRecording();
    }
    setState(() {
      _phase = 'ready';
      _errorCode = '';
      _conversionError = null;
      _permissionDenied = false;
      _ms = 0;
      _levels = List.filled(_levels.length, 0.04);
    });
    await _queue(() async {
      await _dropTake();
      _finishing = false;
    });
    _queue(_startMonitor);
  }

  /// Same recording, another try (the "could not convert" screen).
  Future<void> retryConversion() => _convertRecording();

  /// Leave the take: everything stops, the recording is thrown away, then
  /// [HumTake.onExit] (the window look closes).
  Future<void> leave() => _cancel();

  void _exit() {
    final onExit = widget.onExit;
    if (onExit != null) {
      onExit();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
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
    final take = _takeSerial;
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
          if (!_stale(take)) _fail('codec');
          return;
        }
      }
      if (_stale(take)) return;
      final path =
          '${dir.path}/humtrack_hum_${DateTime.now().millisecondsSinceEpoch}${choice.extension}';
      // Record at the device's CURRENT output rate (iOS), not a fixed 16k. On
      // iOS record_ios pins the shared session to config.sampleRate and never
      // restores it; a lower rate (16k) drags the hardware down and the synth
      // output keeps crackling AFTER recording. Matching the live rate = no drag,
      // so output stays clean once recording stops. Fallback 16000 off iOS.
      final deviceRate = await outputSampleRate() ?? 16000;
      // ui-006 B: the microphone chosen for humming (null = the default)
      final device = await _chosenDevice();
      debugPrint('[hum] >>> rec start, recordRate=$deviceRate codec=$choice');
      await _rec.start(
        RecordConfig(
          encoder: choice.encoder,
          sampleRate: deviceRate,
          numChannels: 1,
          device: device,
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
      if (_stale(take)) {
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
      if (_stale(take)) {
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
      ObservabilityService.instance.report(
        'record',
        e,
        null,
        hint: 'hum start · ${platform.name} · $choice${e is PlatformException ? ' · ${e.code}' : ''}',
      );
      if (!_stale(take)) _fail('unavailable');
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
    final take = _takeSerial;
    _autoStop?.cancel();
    _msTimer?.cancel();
    _ampSub?.cancel();
    _stateSub?.cancel();
    _stopBacking();
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    if (take != _takeSerial) {
      // "cancel" landed while the recorder was stopping (screen look): the
      // ready screen is already back, and it resets _finishing
      _deleteQuiet(path);
      return;
    }
    _recordingPath = path;
    await _restoreOutput();
    if (_closed || !mounted) {
      _releaseRecording();
      return;
    }
    if (take != _takeSerial) {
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
    final take = _takeSerial;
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
      if (identical(_activeRequest, request)) _activeRequest = null;
      // Do not remove a file while the callback may still be reading it.
      if (_closed || request.cancelled) {
        if (_recordingPath == path) {
          _releaseRecording();
        } else {
          // given up meanwhile (screen look): this file is nobody's now
          _deleteQuiet(path);
        }
      }
    }
    if (_closed || !mounted) return;
    if (result.status != HumConversionStatus.failure) _closeDiscardPrompt();
    if (_screen) {
      // "Cancel" may have gone back to the ready screen meanwhile; notes
      // that were put in after all still count.
      final stale = take != _takeSerial;
      if (result.status == HumConversionStatus.success) {
        _takeSerial++;
        if (!stale) _releaseRecording();
        setState(() => _phase = 'done');
        widget.onDone?.call();
      } else if (stale) {
        // nothing to show: the ready screen is up
      } else if (result.status == HumConversionStatus.cancelled) {
        await backToReady();
      } else {
        setState(() {
          _phase = 'conversionError';
          _conversionError = result.message;
        });
      }
      return;
    }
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
    _monitorTimer?.cancel();
    _monitorSub?.cancel();
    _monitorOn = false;
    final levelFile = _monitorPath;
    _monitorPath = null;
    _stopBacking();
    String? path;
    if (!_finishing) {
      try {
        path = await _rec.stop();
      } catch (_) {}
    }
    _deleteQuiet(path);
    _deleteQuiet(levelFile);
    _releaseRecording();
    await _restoreOutput();
    _exit();
  }

  @override
  Widget build(BuildContext context) {
    final screen = widget.screen;
    if (screen != null) return screen(context, this);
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
                  // (ui-027 B: "허밍 · {track}", as the phone's window)
                  widget.beatbox ? l.beatboxTitle : l.humWindowTitle(widget.trackLabel),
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
          if (widget.listenSwitch && (_phase == 'countin' || _phase == 'listen')) ...[
            const SizedBox(height: 12),
            const ListenModeSwitch(id: 'hum-listen-mode'),
          ],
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
          if (widget.beat != null && _phase == 'listen')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BeatCount(signal: widget.beat!, size: 32, color: widget.accent),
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
