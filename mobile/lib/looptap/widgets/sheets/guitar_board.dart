import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../audio/guitar_engine.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/vocal_record_surface.dart' show RecordTakeView;
import 'guitar_amp_face.dart';

/// ui-010 E-3: what the tool row shows of the board (the connected
/// instrument, whether it is being listened to, the input level 0..1).
class GuitarStatus {
  const GuitarStatus({this.input, this.active = false, this.peak = 0});
  final String? input;
  final bool active;
  final double peak;
}

/// ui-010 E-3: the desktop instrument recording screen. With it the board
/// has two sides ("sound": the pedals, the selected one's controls and the
/// amp, with the library and the output sound on the right; "record": the
/// same frame as the vocal screen, drawn by [recordSurface]), the take is
/// started from the record side (a count-in, then one section with the
/// backing, then into the song without asking), and the settings window has
/// the devices only.
class GuitarDesk {
  const GuitarDesk({
    required this.view,
    required this.status,
    required this.recordSurface,
    required this.onGoRecord,
    required this.beatMs,
    this.countInBeats = 4,
    this.recordRequest,
    this.listenRequest,
    this.onClick,
    this.startBacking,
    this.stopBacking,
    this.onTaking,
  });

  /// 'sound' | 'record'
  final String view;
  final ValueNotifier<GuitarStatus> status;

  /// The record side: the running take (null: none) and "start a take".
  final Widget Function(BuildContext context, RecordTakeView? take, VoidCallback onRecord) recordSurface;
  final VoidCallback onGoRecord;

  /// A change = the record button elsewhere (the top bar, R): start, or
  /// cancel / stop the take that is running.
  final Listenable? recordRequest;

  /// A change = the tool row's "listen": the engine on / off.
  final Listenable? listenRequest;
  final int beatMs, countInBeats;
  final void Function(bool accent)? onClick;
  final VoidCallback? startBacking, stopBacking;

  /// A take started (true: the count-in began) / is over.
  final ValueChanged<bool>? onTaking;
}

class GuitarPedalSettings {
  final installed = <GuitarEffect>{
    GuitarEffect.overdrive,
    GuitarEffect.distortion,
    GuitarEffect.delay,
  };
  GuitarEffect selected = GuitarEffect.overdrive;
  final details = {for (final p in GuitarDetail.values) p: p.initial};
  final enabled = <GuitarEffect>{};
  final amounts = <GuitarEffect, double>{
    GuitarEffect.overdrive: .5,
    GuitarEffect.distortion: .5,
    GuitarEffect.delay: .28,
  };

  GuitarPedalSettings();

  GuitarPedalSettings.fromJson(Map<String, dynamic> data) {
    if (data['installed'] case final List names) {
      installed.clear();
      installed.addAll(
        GuitarEffect.values.where(
          (e) => e != GuitarEffect.amp && names.contains(e.name),
        ),
      );
    }
    if (data['enabled'] case final List names) {
      enabled.addAll(
        [...installed, GuitarEffect.amp].where((e) => names.contains(e.name)),
      );
    }
    if (data['amounts'] case final Map values) {
      for (final e in amounts.keys.toList()) {
        if (values[e.name] case final num v when v.isFinite) {
          amounts[e] = v.clamp(0, 1).toDouble();
        }
      }
    }
    if (data['details'] case final Map values) {
      for (final p in GuitarDetail.values) {
        if (values[p.name] case final num v when v.isFinite) {
          details[p] = v.clamp(p.min, p.max).toDouble();
        }
      }
    }
    selected = installed.firstOrNull ?? GuitarEffect.amp;
  }

  Map<String, dynamic> toJson() => {
    'installed': installed.map((e) => e.name).toList(),
    'enabled': enabled.map((e) => e.name).toList(),
    'amounts': {for (final e in amounts.entries) e.key.name: e.value},
    'details': {for (final e in details.entries) e.key.name: e.value},
  };
}

class GuitarBoard extends StatefulWidget {
  const GuitarBoard({
    super.key,
    required this.maxFrames,
    required this.save,
    this.settingsRequest,
    this.onInstrument,
    this.pedals,
    this.onBoardChanged,
    this.clipEditor,
    this.createEngine = GuitarEngine.new,
    this.desk,
  });

  /// ui-010 E-3 (see [GuitarDesk]); null: the board as it was.
  final GuitarDesk? desk;
  final ValueNotifier<int>? settingsRequest;
  final VoidCallback? onInstrument;
  final GuitarPedalSettings? pedals;
  final VoidCallback? onBoardChanged;
  final Widget? clipEditor;
  final GuitarEngine Function() createEngine;
  final int maxFrames;
  final Future<bool> Function(Float32List dry, Float32List wet) save;

  @override
  State<GuitarBoard> createState() => _GuitarBoardState();
}

class _GuitarBoardState extends State<GuitarBoard> with WidgetsBindingObserver {
  GuitarEngine? engine;
  List<String> inputs = [], outputs = [];
  int? input, output;
  late final pedals = widget.pedals ?? GuitarPedalSettings();
  final settingsPanel = OverlayPortalController();
  final settingsFocus = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  FocusNode? returnFocus;
  bool get canLeaveSettings => !saving && !recording && dry == null;
  bool active = false, listening = false, recording = false, saving = false;
  static const muteDb = LoopPrefs.guitarMonitorMuteDb;
  double volumeDb = LoopPrefs.guitarMonitorDefaultDb, peak = 0, outputPeak = 0;
  double get monitorGain =>
      volumeDb == muteDb ? 0 : math.pow(10, volumeDb / 20).toDouble();
  String get levelLabel =>
      volumeDb == muteDb
          ? tr('음소거', 'Mute')
          : '${volumeDb > 0 ? '+' : ''}${volumeDb.round()} dB';
  int frames = 0;
  String error = '';
  bool interrupted = false;
  bool libraryOpen = false;
  Float32List? dry, wet;
  Timer? meter;

  String tr(String ko, String en) =>
      Localizations.localeOf(context).languageCode == 'ko' ? ko : en;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.settingsRequest?.addListener(showSettings);
    final desk = widget.desk;
    if (desk != null) {
      desk.recordRequest?.addListener(toggleTake);
      desk.listenRequest?.addListener(toggleListen);
      // the devices (their names only: nothing is opened) for the tool row
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && engine == null) refresh();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.settingsRequest?.removeListener(showSettings);
    widget.desk?.recordRequest?.removeListener(toggleTake);
    widget.desk?.listenRequest?.removeListener(toggleListen);
    countTimer?.cancel();
    if (backingOn) widget.desk?.stopBacking?.call();
    settingsFocus.dispose();
    meter?.cancel();
    engine?.close();
    super.dispose();
  }

  // ── ui-010 E-3: the desk ─────────────────────────────────────────────
  /// countin | listen | saving | error; null: no take is running.
  String? takePhase;
  int takeCount = 0;
  List<double> takeHistory = const [];
  String takeError = '';
  Timer? countTimer;
  bool backingOn = false;
  static const tickMs = 80;

  void publish() {
    final desk = widget.desk;
    if (desk == null) return;
    final next = GuitarStatus(
      input: input == null || input! >= inputs.length ? null : inputs[input!],
      active: active,
      peak: peak,
    );
    final now = desk.status.value;
    if (now.input != next.input || now.active != next.active || now.peak != next.peak) desk.status.value = next;
  }

  void stopBacking() {
    if (!backingOn) return;
    backingOn = false;
    widget.desk?.stopBacking?.call();
  }

  /// The tool row's "listen": the engine on (to the output, when one is
  /// chosen) or off.
  void toggleListen() {
    if (!mounted || takePhase != null || saving) return;
    if (active) {
      finish();
      publish();
      return;
    }
    if (engine == null) refresh();
    if (input == null) {
      showSettings();
      return;
    }
    open(listen: output != null);
    publish();
  }

  void toggleTake() {
    switch (takePhase) {
      case null || 'error':
        startTake();
      case 'countin':
        cancelTake();
      case 'listen':
        finishTake();
    }
  }

  void failTake(String message) {
    countTimer?.cancel();
    stopBacking();
    if (!mounted) return;
    setState(() {
      takePhase = 'error';
      takeError = message;
      dry = wet = null;
      frames = 0;
    });
    widget.desk?.onTaking?.call(false);
  }

  /// The record button: the engine on, a count-in, then the take.
  void startTake() {
    final desk = widget.desk;
    if (desk == null || saving || (takePhase != null && takePhase != 'error')) return;
    if (engine == null) refresh();
    if (input == null) {
      setState(() {
        takePhase = null;
        error = L10n.of(context).guitarPickFirst;
      });
      showSettings();
      return;
    }
    if (settingsPanel.isShowing) returnToBoard();
    if (!active) {
      open(listen: output != null);
      if (!active) {
        failTake(error);
        return;
      }
    }
    setState(() {
      takePhase = 'countin';
      takeCount = desk.countInBeats;
      takeHistory = const [];
      takeError = '';
      dry = wet = null;
      frames = 0;
    });
    desk.onTaking?.call(true);
    desk.onClick?.call(true);
    void beat() {
      countTimer = Timer(Duration(milliseconds: desk.beatMs), () {
        if (!mounted || takePhase != 'countin') return;
        takeCount -= 1;
        if (takeCount <= 0) {
          beginTake();
        } else {
          setState(() {});
          desk.onClick?.call(false);
          beat();
        }
      });
    }

    beat();
  }

  void beginTake() {
    try {
      engine!.record(widget.maxFrames);
    } catch (e) {
      failTake(e.toString());
      return;
    }
    // the backing starts with the take: its first beat is the take's start
    widget.desk?.startBacking?.call();
    backingOn = widget.desk?.startBacking != null;
    setState(() {
      recording = true;
      frames = 0;
      error = '';
      takePhase = 'listen';
    });
  }

  void cancelTake() {
    if (takePhase != 'countin' && takePhase != 'error') return;
    countTimer?.cancel();
    setState(() => takePhase = null);
    widget.desk?.onTaking?.call(false);
  }

  /// "Stop" (or the section's end): the take goes into the song at once,
  /// and what was being listened to plays on.
  Future<void> finishTake() async {
    if (takePhase != 'listen') return;
    final listened = listening;
    stopBacking();
    finish();
    if (dry == null) {
      failTake(L10n.of(context).guitarNothingRecorded);
      return;
    }
    setState(() => takePhase = 'saving');
    await save();
    if (!mounted) return;
    if (dry != null) {
      // not saved: the board's own message says why
      failTake(error);
      setState(() => error = '');
      return;
    }
    setState(() => takePhase = null);
    widget.desk?.onTaking?.call(false);
    if (input != null && !active) open(listen: listened && output != null);
    publish();
  }

  RecordTakeView? takeView() {
    final phase = takePhase;
    if (phase == null) return null;
    return RecordTakeView(
      phase: phase,
      count: takeCount,
      recordedMs: (frames * 1000 / GuitarEngine.rate).round(),
      loopMs: math.max(1, (widget.maxFrames * 1000 / GuitarEngine.rate).round()),
      history: takeHistory,
      everyMs: tickMs,
      errorText: takeError,
      stop: finishTake,
      leave: cancelTake,
      retry: startTake,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      final taking = takePhase == 'countin' || takePhase == 'listen';
      if (active) finish(interrupt: true);
      if (taking) failTake(L10n.of(context).guitarAudioLost);
      publish();
    }
  }

  void showSettings() {
    if (settingsPanel.isShowing) return;
    if (engine == null) refresh();
    returnFocus = FocusManager.instance.primaryFocus;
    setState(settingsPanel.show);
    settingsFocus.requestFocus();
  }

  void returnToBoard() {
    if (!settingsPanel.isShowing || !canLeaveSettings) return;
    setState(settingsPanel.hide);
    if (returnFocus?.context != null) returnFocus!.requestFocus();
    returnFocus = null;
  }

  // Keep the live editor on its route. Popping an instrument dialog while
  // meters updated could crash the Windows Flutter accessibility bridge.
  Widget settingsOverlay(BuildContext overlayContext) => Stack(
    children: [
      const Positioned.fill(
        child: ModalBarrier(dismissible: false, color: Color(0xa6000000)),
      ),
      Center(
        child: FocusScope(
          node: settingsFocus,
          autofocus: true,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): returnToBoard,
            },
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  maxHeight: MediaQuery.sizeOf(overlayContext).height * .88,
                ),
                child: Material(
                  color: LT.surface,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(LTRadius.sheet),
                    side: const BorderSide(color: LT.border),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: buildSettings(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  void refresh() {
    setState(() {
      error = '';
      input = output = null;
      inputs = [];
      outputs = [];
      try {
        final e = engine ??= widget.createEngine();
        e.refresh();
        inputs = e.devices(output: false);
        outputs = e.devices(output: true);
        if (widget.desk != null) {
          // ui-010 E-3: the devices chosen last time, when they are there
          final prefs = LoopPrefs.instance;
          final i = inputs.indexOf(prefs.guitarInputName), o = outputs.indexOf(prefs.guitarOutputName);
          if (i >= 0) input = i;
          if (o >= 0) output = o;
        }
      } catch (e) {
        error = e.toString();
      }
    });
    publish();
  }

  void open({required bool listen}) {
    if (input == null || (listen && output == null)) return;
    meter?.cancel();
    setState(() {
      error = '';
      interrupted = active = listening = false;
      peak = outputPeak = 0;
      try {
        final e = engine!;
        e.setEffects(pedals.enabled);
        for (final param in pedals.amounts.entries) {
          e.setAmount(param.key, param.value);
        }
        for (final entry in pedals.details.entries) {
          e.setDetail(entry.key, entry.value);
        }
        e.open(input!, listen ? output : null);
        active = true;
        listening = listen;
        if (listen) {
          volumeDb = LoopPrefs.instance.guitarMonitorDb(outputs[output!]);
          e.volume(monitorGain);
        }
        meter = Timer.periodic(const Duration(milliseconds: tickMs), (_) => tick());
      } catch (e) {
        error = e.toString();
      }
    });
    publish();
  }

  void tick() {
    final e = engine!;
    if (e.lost() != 0) {
      final taking = takePhase == 'countin' || takePhase == 'listen';
      finish(interrupt: true);
      if (taking) failTake(L10n.of(context).guitarAudioLost);
      publish();
      return;
    }
    if (recording && e.frames() >= widget.maxFrames) {
      if (takePhase == 'listen') {
        finishTake();
      } else {
        finish();
      }
      return;
    }
    setState(() {
      peak = math.max(e.peak(), peak * .85);
      outputPeak = listening ? math.max(e.outputPeak(), outputPeak * .85) : 0;
      if (recording) {
        frames = e.frames();
        // (the amplitude's root: quiet playing still shows)
        if (takePhase == 'listen') takeHistory = [...takeHistory, math.sqrt(e.peak().clamp(0.0, 1.0)).clamp(0.03, 1.0)];
      }
    });
    publish();
  }

  void finish({bool interrupt = false}) {
    meter?.cancel();
    final e = engine!;
    e.stop();
    setState(() {
      if (recording) {
        dry = e.take(wet: false);
        wet = e.take(wet: true);
        frames = dry!.length;
        if (frames == 0) {
          dry = wet = null;
        }
      }
      interrupted = interrupt;
      active = listening = recording = false;
      peak = outputPeak = 0;
    });
  }

  void startRecording() {
    try {
      engine!.record(widget.maxFrames);
      setState(() {
        recording = true;
        frames = 0;
        error = '';
      });
    } catch (e) {
      setState(() => error = e.toString());
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      if (!await widget.save(dry!, wet!)) {
        throw StateError(
          tr('저장에 실패했습니다. 다시 시도하세요.', 'Could not save. Try again.'),
        );
      }
      if (mounted) {
        setState(() {
          saving = false;
          dry = wet = null;
          frames = 0;
        });
        returnToBoard();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e.toString();
        });
      }
    }
  }

  Widget levelMeter(String label, double amplitude) {
    final db =
        amplitude > 0 ? 20 * math.log(amplitude) / math.ln10 : -double.infinity;
    final reading = db < -60 ? '≤ −60 dBFS' : '${db.toStringAsFixed(1)} dBFS';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(reading, style: LTType.mono(size: 12))],
        ),
        LinearProgressIndicator(
          semanticsLabel: label,
          value: ((db + 60) / 60).clamp(0, 1),
          color: amplitude >= .99 ? LT.danger : LT.lime,
        ),
      ],
    );
  }

  Widget devicePicker(bool isOutput) {
    final names = isOutput ? outputs : inputs;
    final label =
        isOutput ? tr('출력 장치', 'Output device') : tr('기타 입력', 'Guitar input');
    return DropdownButtonFormField<int>(
      key: ValueKey((isOutput, isOutput ? output : input)),
      initialValue: isOutput ? output : input,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      hint: Text(
        names.isEmpty
            ? tr('장치 없음', 'No devices')
            : tr('장치 선택', 'Select device'),
      ),
      items: [
        for (var i = 0; i < names.length; i++)
          DropdownMenuItem(
            value: i,
            child: Text(names[i], overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged:
          (isOutput ? listening || recording : active) || dry != null
              ? null
              : (v) {
                setState(() {
                  if (isOutput) {
                    output = v;
                  } else {
                    input = v;
                  }
                });
                if (widget.desk != null && v != null) {
                  // ui-010 E-3: remembered for the next time
                  LoopPrefs.instance.setGuitarDevices(
                    input: isOutput ? null : inputs[v],
                    output: isOutput ? outputs[v] : null,
                  );
                }
                publish();
              },
    );
  }

  Widget buildSettings() {
    // ui-010 E-3: on the desk this is "device settings": the devices,
    // listening, the levels and the monitor gain. The take is the record
    // side's.
    final deskMode = widget.desk != null;
    final ready = dry != null && !deskMode;
    final seconds = (frames / GuitarEngine.rate).toStringAsFixed(1);
    return Column(
      key: const ValueKey('guitar-settings'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                deskMode ? L10n.of(context).guitarDevice : tr('악기', 'Instrument'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton.icon(
              key: const ValueKey('return-guitar-board'),
              onPressed: canLeaveSettings ? returnToBoard : null,
              icon: Icon(deskMode ? Icons.close : Icons.arrow_back),
              label: Text(deskMode ? L10n.of(context).close : tr('페달보드로 돌아가기', 'Back to pedalboard')),
            ),
          ],
        ),
        devicePicker(false),
        devicePicker(true),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            if (!active && !ready)
              TextButton(
                onPressed: refresh,
                child: Text(tr('장치 새로고침', 'Refresh devices')),
              ),
            if (!active && !ready)
              OutlinedButton(
                onPressed: input == null ? null : () => open(listen: false),
                child: Text(tr('입력 확인', 'Check input')),
              ),
            if (!listening && !recording && !ready)
              FilledButton(
                onPressed:
                    input == null || output == null
                        ? null
                        : () => open(listen: true),
                child: Text(tr('선택한 출력으로 듣기', 'Listen on selected output')),
              ),
            if (active && !recording)
              OutlinedButton(
                onPressed: finish,
                child: Text(tr('입출력 정지', 'Stop audio')),
              ),
          ],
        ),
        const SizedBox(height: 12),
        levelMeter(tr('기타 입력 레벨', 'Guitar input level'), peak),
        if (listening) ...[
          const SizedBox(height: 8),
          levelMeter(tr('앱 출력 레벨', 'App output level'), outputPeak),
        ],
        const SizedBox(height: 8),
        if (listening) monitorVolume(),
        if (interrupted)
          Text(
            tr(
              '오디오 연결이 중단됐습니다. 다시 들으려면 장치를 확인하세요.',
              'Audio stopped. Check your devices before listening again.',
            ),
          ),
        if (error.isNotEmpty)
          Text(error, style: const TextStyle(color: LT.danger)),
        const SizedBox(height: 12),
        if (!ready && !deskMode)
          FilledButton(
            onPressed:
                recording
                    ? finish
                    : active
                    ? startRecording
                    : null,
            child: Text(
              recording
                  ? tr('녹음 마치기  ${seconds}s', 'Finish recording  ${seconds}s')
                  : tr('이 구간 녹음', 'Record this section'),
            ),
          ),
        if (ready)
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(
                  tr('곡에 저장  ${seconds}s', 'Save to song  ${seconds}s'),
                ),
              ),
              TextButton(
                onPressed:
                    saving
                        ? null
                        : () => setState(() {
                          dry = wet = null;
                          frames = 0;
                        }),
                child: Text(tr('테이크 버리기', 'Discard take')),
              ),
            ],
          ),
      ],
    );
  }

  Widget monitorVolume() => Row(
    children: [
      Text(tr('출력 음량', 'Monitor gain')),
      Expanded(
        child: Slider(
          min: muteDb,
          max: LoopPrefs.guitarMonitorMaxDb,
          divisions: 72,
          label: levelLabel,
          value: volumeDb,
          onChanged:
              (v) => setState(() {
                volumeDb = v.roundToDouble();
                engine!.volume(monitorGain);
              }),
          onChangeEnd:
              (v) => LoopPrefs.instance.saveGuitarMonitorDb(
                outputs[output!],
                v.roundToDouble(),
              ),
        ),
      ),
      Text(levelLabel),
    ],
  );

  String pedalName(GuitarEffect effect) => switch (effect) {
    GuitarEffect.overdrive => tr('오버드라이브', 'Overdrive'),
    GuitarEffect.distortion => tr('디스토션', 'Distortion'),
    GuitarEffect.delay => tr('딜레이', 'Delay'),
    GuitarEffect.noiseGate => tr('노이즈 게이트', 'Noise gate'),
    GuitarEffect.amp => tr('앰프', 'Amp'),
    GuitarEffect.chorus => tr('코러스', 'Chorus'),
    GuitarEffect.reverb => tr('리버브', 'Reverb'),
  };

  String parameterName(GuitarEffect effect) =>
      effect == GuitarEffect.delay
          ? tr('반복음 비율', 'Echo mix')
          : tr('강도', 'Drive');

  void changeAmount(GuitarEffect effect, double amount) => setState(() {
    pedals.selected = effect;
    final value = (amount.clamp(0.0, 1.0) * 100).round() / 100;
    pedals.amounts[effect] = value;
    if (active) engine!.setAmount(effect, value);
    widget.onBoardChanged?.call();
  });

  void togglePedal(GuitarEffect effect) => setState(() {
    if (!pedals.enabled.remove(effect)) pedals.enabled.add(effect);
    if (active) engine!.setEffects(pedals.enabled);
    widget.onBoardChanged?.call();
  });

  void select(GuitarEffect effect) => setState(() => pedals.selected = effect);

  void changeInstalled(GuitarEffect effect) => setState(() {
    if (pedals.installed.remove(effect)) {
      if (pedals.enabled.remove(effect) && active)
        engine!.setEffects(pedals.enabled);
      if (pedals.selected == effect)
        pedals.selected = pedals.installed.firstOrNull ?? GuitarEffect.amp;
    } else {
      pedals.installed.add(effect);
      pedals.selected = effect;
    }
    widget.onBoardChanged?.call();
  });

  void changeDetail(GuitarDetail p, double value) => setState(() {
    pedals.details[p] = value;
    if (active) engine!.setDetail(p, value);
    widget.onBoardChanged?.call();
  });

  String detailLabel(GuitarDetail p) => switch (p) {
    GuitarDetail.driveTone || GuitarDetail.distortionTone => tr('톤', 'Tone'),
    GuitarDetail.driveLevel ||
    GuitarDetail.distortionLevel => tr('페달 음량', 'Level'),
    GuitarDetail.delayTime => tr('반복 간격', 'Delay time'),
    GuitarDetail.feedback => tr('피드백', 'Feedback'),
    GuitarDetail.gateThreshold => tr('문턱값', 'Threshold'),
    GuitarDetail.gateRelease => tr('닫히는 시간', 'Release'),
    GuitarDetail.ampGain => tr('게인', 'Gain'),
    GuitarDetail.bass => tr('저음', 'Bass'),
    GuitarDetail.middle => tr('중음', 'Middle'),
    GuitarDetail.treble => tr('고음', 'Treble'),
    GuitarDetail.master => tr('마스터', 'Master'),
    GuitarDetail.gateHold => tr('유지 시간', 'Hold'),
    GuitarDetail.chorusRate => tr('흔들림 속도', 'Rate'),
    GuitarDetail.chorusDepth => tr('흔들림 깊이', 'Depth'),
    GuitarDetail.chorusMix || GuitarDetail.reverbMix => tr('효과음 비율', 'Mix'),
    GuitarDetail.reverbDecay => tr('잔향 길이', 'Decay'),
    GuitarDetail.reverbDamping => tr('고음 감쇠', 'Damping'),
  };

  String detailValue(GuitarDetail p, double v) => switch (p) {
    GuitarDetail.chorusRate => '${v.toStringAsFixed(1)} Hz',
    GuitarDetail.reverbDecay => '${v.toStringAsFixed(1)} s',
    GuitarDetail.delayTime ||
    GuitarDetail.gateRelease ||
    GuitarDetail.gateHold => '${v.round()} ms',
    GuitarDetail.gateThreshold => '${v.round()} dBFS',
    GuitarDetail.ampGain ||
    GuitarDetail.bass ||
    GuitarDetail.middle ||
    GuitarDetail.treble ||
    GuitarDetail.master ||
    GuitarDetail.driveLevel ||
    GuitarDetail.distortionLevel => '${v > 0 ? '+' : ''}${v.round()} dB',
    _ => '${(v * 100).round()}%',
  };
  Widget detailControl(GuitarDetail p, bool enabled) {
    final label = detailLabel(p);
    String format(double v) => detailValue(p, v);
    final value = pedals.details[p]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label  ${format(value)}',
          style: const TextStyle(fontSize: 12, color: LT.t2),
        ),
        Semantics(
          label: '${pedalName(p.effect)} $label',
          child: Slider(
            key: ValueKey('detail-${p.name}'),
            min: p.min,
            max: p.max,
            divisions: p.steps,
            value: value,
            semanticFormatterCallback: format,
            activeColor: enabled ? LT.lime : LT.t2,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 3),
            onChanged: (v) => changeDetail(p, v),
          ),
        ),
      ],
    );
  }

  static const _art = 'assets/guitar/pedalboard.png';
  static const hardwarePositions = {
    GuitarEffect.overdrive: (432, 151, 102, 429, 487, 429, 593),
    GuitarEffect.distortion: (1087, 154, 104, 1089, 487, 1088, 595),
    GuitarEffect.delay: (1758, 155, 103, 1755, 486, 1754, 594),
  };
  Widget pedalHardware(GuitarEffect effect, double scale) {
    final (cx, cy, radius, lampX, lampY, switchX, switchY) =
        hardwarePositions[effect]!;
    final amount = pedals.amounts[effect]!;
    final enabled = pedals.enabled.contains(effect);
    // Sample the cap inside its rim so rotating it never rotates the casing.
    const faceZoom = 1.22;
    final diameter = radius * 2 * scale;
    final target = math.max(40.0, 150 * scale);
    final light = 36 * scale;
    final knobHint =
        '${pedalName(effect)} · ${parameterName(effect)} ${(amount * 100).round()}%';
    return Stack(
      children: [
        Positioned(
          left: cx * scale - diameter / 2,
          top: cy * scale - diameter / 2,
          width: diameter,
          height: diameter,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeUpDown,
            child: Tooltip(
              message: knobHint,
              excludeFromSemantics: true,
              child: GestureDetector(
                key: ValueKey('knob-${effect.name}'),
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate:
                    (details) => changeAmount(
                      effect,
                      pedals.amounts[effect]! - details.delta.dy / 150,
                    ),
                child: Transform.rotate(
                  angle: (amount - .5) * math.pi * 1.5,
                  child: ClipOval(
                    child: Stack(
                      children: [
                        Positioned(
                          left: (radius - cx * faceZoom) * scale,
                          top: (radius - cy * faceZoom) * scale,
                          width: 2172 * scale * faceZoom,
                          height: 724 * scale * faceZoom,
                          child: Image.asset(_art, excludeFromSemantics: true),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (enabled)
          Positioned(
            left: lampX * scale - light / 2,
            top: lampY * scale - light / 2,
            width: light,
            height: light,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Color(0xfffff2b3),
                    Color(0xffffb53d),
                    Color(0xffdc7720),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xffffab2e).withValues(alpha: .85),
                    blurRadius: light * .8,
                  ),
                ],
              ),
            ),
          ),
        Positioned(
          left: switchX * scale - target / 2,
          top: switchY * scale - target / 2,
          width: target,
          height: target,
          child: IconButton(
            key: ValueKey('pedal-${effect.name}'),
            isSelected: enabled,
            tooltip:
                '${pedalName(effect)} · ${enabled ? tr('끄기', 'Turn off') : tr('켜기', 'Turn on')}',
            style: IconButton.styleFrom(
              padding: EdgeInsets.zero,
              focusColor: LT.lime.withValues(alpha: .4),
              hoverColor: Colors.white12,
            ),
            onPressed: () => togglePedal(effect),
            icon: const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  static const newFaces = {
    GuitarEffect.noiseGate: (
      'gate',
      [
        GuitarDetail.gateThreshold,
        GuitarDetail.gateHold,
        GuitarDetail.gateRelease,
      ],
      ['THRESH', 'HOLD', 'DECAY'],
    ),
    GuitarEffect.chorus: (
      'chorus',
      [
        GuitarDetail.chorusRate,
        GuitarDetail.chorusDepth,
        GuitarDetail.chorusMix,
      ],
      ['RATE', 'DEPTH', 'MIX'],
    ),
    GuitarEffect.reverb: (
      'reverb',
      [
        GuitarDetail.reverbDecay,
        GuitarDetail.reverbDamping,
        GuitarDetail.reverbMix,
      ],
      ['DECAY', 'DAMP', 'MIX'],
    ),
  };
  static const catalog = [
    GuitarEffect.noiseGate,
    GuitarEffect.overdrive,
    GuitarEffect.distortion,
    GuitarEffect.chorus,
    GuitarEffect.delay,
    GuitarEffect.reverb,
  ];

  Widget faceArt(GuitarEffect e) {
    final spec = newFaces[e];
    if (spec != null)
      return Image.asset(
        'assets/guitar/${spec.$1}.png',
        fit: BoxFit.fill,
        excludeFromSemantics: true,
      );
    final cx = hardwarePositions[e]!.$1;
    return LayoutBuilder(
      builder: (_, box) {
        final scale = box.maxHeight / 724;
        return ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: box.maxWidth / 2 - cx * scale,
                top: 0,
                width: 2172 * scale,
                height: box.maxHeight,
                child: Image.asset(
                  _art,
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget pedalFace(GuitarEffect e, double height) {
    final spec = newFaces[e];
    final classicCenter = hardwarePositions[e]?.$1;
    final scale = height / 724;
    final width = height * .67;
    final selected = pedals.selected == e;
    final enabled = pedals.enabled.contains(e);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: faceArt(e)),
          Positioned.fill(
            child: TextButton(
              key: ValueKey('select-${e.name}'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                  side: BorderSide(
                    color: selected ? LT.lime : Colors.transparent,
                    width: 1.4,
                  ),
                ),
              ),
              onPressed: () => select(e),
              child: Semantics(
                selected: selected,
                label: '${pedalName(e)} ${tr('조절', 'controls')}',
                child: const SizedBox.expand(),
              ),
            ),
          ),
          if (classicCenter != null)
            Positioned(
              left: width / 2 - classicCenter * scale,
              top: 0,
              width: 2172 * scale,
              height: height,
              child: pedalHardware(e, scale),
            ),
          if (spec != null) ...[
            Positioned(
              left: width * .085,
              right: width * .085,
              top: height * .075,
              height: height * .25,
              child: Row(
                children: [
                  for (var i = 0; i < spec.$2.length; i++)
                    Expanded(
                      flex:
                          e == GuitarEffect.noiseGate && i == 0
                              ? 17
                              : e == GuitarEffect.chorus && i < 2
                              ? 13
                              : 10,
                      child: Builder(
                        builder: (_) {
                          final p = spec.$2[i];
                          final v = pedals.details[p]!;
                          return GuitarKnob(
                            key: ValueKey('pedal-knob-${p.name}'),
                            capColors: switch (e) {
                              GuitarEffect.chorus => const [
                                Color(0xffffeac4),
                                Color(0xffdfc298),
                                Color(0xff876943),
                              ],
                              GuitarEffect.reverb => const [
                                Color(0xffc9bdcf),
                                Color(0xff74647e),
                                Color(0xff352e3a),
                              ],
                              _ => const [
                                Color(0xff555651),
                                Color(0xff282925),
                                Color(0xff10110f),
                              ],
                            },
                            pointerColor:
                                e == GuitarEffect.chorus
                                    ? const Color(0xff332e26)
                                    : const Color(0xfff0ead7),
                            dialMarks: e == GuitarEffect.reverb,
                            min: p.min,
                            max: p.max,
                            steps: p.steps,
                            value: v,
                            legend: spec.$3[i],
                            valueText: detailValue(p, v),
                            onChanged: (v) {
                              pedals.selected = e;
                              changeDetail(p, v);
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (enabled)
              Positioned(
                left: width * .5 - height * .015,
                top: height * .652 - height * .015,
                width: height * .030,
                height: height * .030,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: LT.lime,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: LT.lime, blurRadius: 5)],
                  ),
                ),
              ),
            Align(
              alignment: const Alignment(0, .81),
              child: IconButton(
                key: ValueKey('pedal-${e.name}'),
                isSelected: enabled,
                tooltip:
                    '${pedalName(e)} · ${enabled ? tr('끄기', 'Turn off') : tr('켜기', 'Turn on')}',
                style: IconButton.styleFrom(
                  fixedSize: Size.square(math.max(36, height * .29)),
                ),
                icon: const SizedBox.shrink(),
                onPressed: () => togglePedal(e),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget library() => DecoratedBox(
    decoration: BoxDecoration(
      color: LT.surface,
      border: Border.all(color: LT.border),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              tr('페달 보관함', 'Pedal library'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: LT.t1),
            ),
          ),
          for (final e in catalog)
            Row(
              children: [
                Draggable<GuitarEffect>(
                  key: ValueKey('library-face-${e.name}'),
                  data: e,
                  maxSimultaneousDrags: pedals.installed.contains(e) ? 0 : 1,
                  feedback: SizedBox(width: 52, height: 78, child: faceArt(e)),
                  child: SizedBox(width: 24, height: 36, child: faceArt(e)),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    pedalName(e),
                    style: const TextStyle(fontSize: 12, color: LT.t1),
                  ),
                ),
                IconButton(
                  key: ValueKey('library-${e.name}'),
                  tooltip:
                      '${pedalName(e)} · ${pedals.installed.contains(e) ? tr('보드에서 빼기', 'Remove from board') : tr('보드에 추가', 'Add to board')}',
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    pedals.installed.contains(e)
                        ? Icons.remove_circle_outline
                        : Icons.add_circle_outline,
                  ),
                  onPressed: () => changeInstalled(e),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget selectedControls() {
    final e = pedals.selected;
    final enabled = pedals.enabled.contains(e);
    final controls = <Widget>[
      if (pedals.amounts.containsKey(e))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${parameterName(e)}  ${(pedals.amounts[e]! * 100).round()}%',
              style: const TextStyle(fontSize: 12, color: LT.t2),
            ),
            Semantics(
              label: '${pedalName(e)} ${parameterName(e)}',
              child: Slider(
                key: ValueKey('amount-${e.name}'),
                value: pedals.amounts[e]!,
                divisions: 100,
                padding: const EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 14,
                ),
                activeColor: enabled ? LT.lime : LT.t2,
                onChanged: (v) => changeAmount(e, v),
              ),
            ),
          ],
        ),
      for (final p
          in newFaces[e]?.$2 ?? GuitarDetail.values.where((p) => p.effect == e))
        detailControl(p, enabled),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: BoxDecoration(
        color: LT.surface,
        border: Border.all(color: LT.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pedalName(e),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: LT.t1,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => togglePedal(e),
                style: TextButton.styleFrom(
                  foregroundColor: enabled ? LT.lime : LT.t2,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.power_settings_new, size: 15),
                label: Text(enabled ? tr('켜짐', 'On') : tr('꺼짐', 'Off')),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (_, box) {
              final columns = math.max(
                1,
                math.min(controls.length, (box.maxWidth / 96).floor()),
              );
              return Wrap(
                children: [
                  for (final control in controls)
                    SizedBox(
                      width: box.maxWidth / columns,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 9),
                        child: control,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget rig(double pedalHeight) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      pedalRow(pedalHeight),
      const SizedBox(height: 8),
      if (pedals.selected != GuitarEffect.amp) selectedControls(),
      const SizedBox(height: 8),
      ampFace(),
      if (pedals.selected == GuitarEffect.amp) selectedControls(),
    ],
  );

  Widget ampFace() => Semantics(
    button: true,
    selected: pedals.selected == GuitarEffect.amp,
    label: tr('앰프 조절', 'Amp controls'),
    child: InkWell(
      key: const ValueKey('select-amp'),
      onTap: () => select(GuitarEffect.amp),
      child: GuitarAmpFace(
        enabled: pedals.enabled.contains(GuitarEffect.amp),
        values: pedals.details,
        onToggle: () => togglePedal(GuitarEffect.amp),
        onChanged: (p, v) {
          pedals.selected = GuitarEffect.amp;
          changeDetail(p, v);
        },
        powerLabel: tr('앰프 전원', 'Amp power'),
      ),
    ),
  );

  // ── ui-010 E-3: the sound side of the desk ──
  /// The pedals, the selected one's controls and the amp on the left (the
  /// amp takes the height that is left); the library, the output sound and
  /// "go and record" on the right. Too low a window: the left side scrolls.
  Widget deskSound(GuitarDesk desk) {
    final l = L10n.of(context);
    Widget soon(String name) => Opacity(
      opacity: .45,
      child: SizedBox(
        height: 34,
        child: Row(
          children: [
            const Icon(Icons.music_note, size: 16, color: LT.t2),
            const SizedBox(width: 8),
            Expanded(child: Text(name, style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1))),
            Text(l.guitarOutputSoon, style: LTType.inter(size: 11, color: LT.t2)),
          ],
        ),
      ),
    );
    final output = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: LT.surface,
        border: Border.all(color: LT.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(l.guitarOutputSound, style: const TextStyle(fontWeight: FontWeight.w700, color: LT.t1)),
          ),
          MenuAnchor(
            alignmentOffset: const Offset(0, 4),
            style: const MenuStyle(
              backgroundColor: WidgetStatePropertyAll(LT.surface),
              side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
              padding: WidgetStatePropertyAll(EdgeInsets.fromLTRB(12, 10, 12, 10)),
            ),
            menuChildren: [
              SizedBox(
                key: const ValueKey('guitar-output-list'),
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.guitarOutputSound, style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 36,
                      child: Row(
                        children: [
                          const Ms(LtIcons.check, size: 16, color: LT.lime),
                          const SizedBox(width: 8),
                          Text(l.guitarOutputAmp, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(l.guitarOutputAmpSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: LTType.inter(size: 11, color: LT.t2)),
                          ),
                        ],
                      ),
                    ),
                    soon(l.guitarOutputBass),
                    soon(l.guitarOutputViolin),
                    soon(l.guitarOutputCello),
                  ],
                ),
              ),
            ],
            builder:
                (context, menu, _) => Semantics(
                  button: true,
                  child: InkWell(
                    key: const ValueKey('guitar-output-sound'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => menu.isOpen ? menu.close() : menu.open(),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: LT.border),
                      ),
                      child: Row(
                        children: [
                          const Ms(LtIcons.graphicEq, size: 16, color: LT.t2),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(l.guitarOutputAmp, maxLines: 1, overflow: TextOverflow.ellipsis, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                          ),
                          const Ms(LtIcons.expandMore, size: 16, color: LT.t2),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
          const SizedBox(height: 8),
          Text(l.guitarOutputHint, style: LTType.inter(size: 11, color: LT.t2, height: 1.4)),
        ],
      ),
    );
    return Padding(
      key: const ValueKey('guitar-sound'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                final pedalHeight = (box.maxHeight * .34).clamp(90.0, 180.0).toDouble();
                // the pedals, the controls and at least a strip of the amp
                if (box.maxHeight < pedalHeight + 250) {
                  return SingleChildScrollView(child: rig(pedalHeight));
                }
                return Column(
                  key: const ValueKey('guitar-rig'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    pedalRow(pedalHeight),
                    const SizedBox(height: 8),
                    selectedControls(),
                    const SizedBox(height: 8),
                    Expanded(child: Align(alignment: Alignment.topCenter, child: ampFace())),
                  ],
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 200,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              // the button at the bottom; the library takes the room it
              // needs (it scrolls only in a low window)
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: SingleChildScrollView(child: library())),
                      const SizedBox(height: 10),
                      output,
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const ValueKey('guitar-go-record'),
                  onPressed: desk.onGoRecord,
                  style: FilledButton.styleFrom(
                    backgroundColor: LT.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.radio_button_unchecked, size: 16),
                  label: Text(l.guitarGoRecord, style: LTType.inter(size: 13, weight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget pedalRow(double pedalHeight) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      DragTarget<GuitarEffect>(
        key: const ValueKey('board-drop'),
        onWillAcceptWithDetails:
            (d) =>
                catalog.contains(d.data) && !pedals.installed.contains(d.data),
        onAcceptWithDetails: (d) => changeInstalled(d.data),
        builder:
            (_, hovering, __) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xff161718),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hovering.isEmpty ? LT.border : LT.lime,
                ),
              ),
              child: LayoutBuilder(
                builder: (_, box) {
                  final count = math.max(1, pedals.installed.length);
                  final capacity = math.max(
                    1,
                    ((box.maxWidth + 5) / 98).floor(),
                  );
                  final rows = (count / capacity).ceil();
                  final columns = (count / rows).ceil();
                  final height = math.min(
                    pedalHeight,
                    (box.maxWidth - 5 * (columns - 1) - .5) / columns / .67,
                  );
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    runSpacing: 8,
                    children: [
                      if (pedals.installed.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            tr(
                              '보관함에서 페달을 추가하세요.',
                              'Add a pedal from the library.',
                            ),
                          ),
                        ),
                      for (final e in catalog.where(pedals.installed.contains))
                        pedalFace(e, height),
                    ],
                  );
                },
              ),
            ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final desk = widget.desk;
    if (desk != null) {
      return PopScope(
        canPop: !settingsPanel.isShowing,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && settingsPanel.isShowing) returnToBoard();
        },
        child: OverlayPortal(
          controller: settingsPanel,
          overlayChildBuilder: settingsOverlay,
          child:
              desk.view == 'sound' && takePhase == null
                  ? deskSound(desk)
                  : desk.recordSurface(context, takeView(), startTake),
        ),
      );
    }
    return PopScope(
      canPop: !settingsPanel.isShowing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && settingsPanel.isShowing) returnToBoard();
      },
      child: OverlayPortal(
        controller: settingsPanel,
        overlayChildBuilder: settingsOverlay,
        child: LayoutBuilder(
          builder: (_, viewport) {
            final wide = viewport.maxWidth >= 650;
            final pedalHeight =
                viewport.hasBoundedHeight
                    ? (viewport.maxHeight * .43).clamp(90.0, 190.0).toDouble()
                    : 180.0;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        tr('기타 페달보드', 'Guitar pedalboard'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (!wide)
                        TextButton.icon(
                          key: const ValueKey('library-toggle'),
                          icon: const Icon(
                            Icons.inventory_2_outlined,
                            size: 17,
                          ),
                          label: Text(tr('보관함', 'Library')),
                          onPressed:
                              () => setState(() => libraryOpen = !libraryOpen),
                        ),
                      OutlinedButton.icon(
                        key: const ValueKey('guitar-instrument'),
                        onPressed: widget.onInstrument ?? showSettings,
                        icon: const Icon(Icons.tune),
                        label: Text(tr('악기', 'Instrument')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: rig(pedalHeight)),
                        const SizedBox(width: 12),
                        SizedBox(width: 188, child: library()),
                      ],
                    )
                  else ...[
                    if (libraryOpen) ...[library(), const SizedBox(height: 8)],
                    rig(pedalHeight),
                  ],
                  if (listening) ...[
                    const SizedBox(height: 12),
                    monitorVolume(),
                    levelMeter(tr('앱 출력 레벨', 'App output level'), outputPeak),
                  ],
                  if (active)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton(
                        onPressed: finish,
                        child: Text(tr('입출력 정지', 'Stop audio')),
                      ),
                    ),
                  if (interrupted)
                    Text(
                      tr(
                        '오디오 연결이 중단됐습니다. 악기에서 장치를 확인하세요.',
                        'Audio stopped. Check devices in Instrument.',
                      ),
                    ),
                  if (widget.clipEditor != null) widget.clipEditor!,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
