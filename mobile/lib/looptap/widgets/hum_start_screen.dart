// ui-006 B (desktop): "start with a hum" as three steps on the whole screen:
// record (ready → count-in → recording → converting, or "could not"), listen
// (the converted melody, with instrument chips and the key), then the editor.
//
// The recording is the hum window's own component ([HumTake]) with another
// look; this file only draws it. Phones and tablets keep GuidedHumPanel.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart' show InputDevice;

import '../../audio/headset.dart' show openAppSettings;
import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';
import '../music/instruments.dart' show instrumentLabel;
import '../input_kind.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'beat_flash.dart';
import 'guided_hum_panel.dart' show MelodyRollPainter;
import 'listen_mode_switch.dart';
import 'sheets/hum_modal.dart';
import 'sheets/lt_modal.dart';

/// The six sounds of the listen screen: a GM program each, in chip order.
enum HumStartInstrument {
  piano(0),
  acoustic(25),
  electric(27),
  synth(81),
  organ(16),
  strings(48);

  const HumStartInstrument(this.program);
  final int program;

  String label(L10n l) => switch (this) {
    HumStartInstrument.piano => l.humInstPiano,
    HumStartInstrument.acoustic => l.humInstAcoustic,
    HumStartInstrument.electric => l.humInstElectric,
    HumStartInstrument.synth => l.humInstSynth,
    HumStartInstrument.organ => l.humInstOrgan,
    HumStartInstrument.strings => l.humInstStrings,
  };
}

/// Korean "로 / 으로" after [word]: "로" after a vowel or ㄹ.
String koWithRo(String word) {
  if (word.isEmpty) return word;
  final c = word.runes.last;
  if (c < 0xAC00 || c > 0xD7A3) return '$word로';
  final last = (c - 0xAC00) % 28;
  return last == 0 || last == 8 ? '$word로' : '$word으로';
}

/// "Discard this recording?" True = discard and leave.
Future<bool> showHumDiscardDialog(BuildContext context) async {
  final leave = await showLtModal<bool>(
    context,
    width: 420,
    child: Builder(
      builder: (context) {
        final l = L10n.of(context);
        return Column(
          key: const ValueKey('hum-discard'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.humDiscardTitle,
              style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1),
            ),
            const SizedBox(height: 8),
            Text(
              l.humDiscardBody,
              style: LTType.inter(size: 13, color: LT.t2, height: 1.45),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 8,
              children: [
                TextButton(
                  key: const ValueKey('hum-discard-stay'),
                  autofocus: true,
                  onPressed: () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(minimumSize: const Size(64, 40)),
                  child: Text(l.humDiscardStay),
                ),
                FilledButton(
                  key: const ValueKey('hum-discard-leave'),
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 40),
                    backgroundColor: LT.danger,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(l.humDiscardLeave),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
  return leave ?? false;
}

class HumStartScreen extends StatefulWidget {
  const HumStartScreen({
    super.key,
    required this.bpm,
    required this.bars,
    required this.notes,
    required this.steps,
    required this.playhead,
    required this.playing,
    required this.playingTake,
    required this.hasTake,
    required this.keyLabel,
    required this.program,
    required this.onConvert,
    required this.onListen,
    required this.onPlayTake,
    required this.onKey,
    required this.onInstrument,
    required this.onApply,
    required this.onLeave,
    required this.onStopSound,
    this.onClick,
    this.startBacking,
    this.stopBacking,
    this.onRecordedMs,
    this.maxMs = 20000,
    this.countInBeats = 4,
    this.beat,
    this.heard = true,
    this.listenSwitch = false,
    this.beforeTake,
    this.phone = false,
    this.micList,
  });

  /// ui-029 H: the ready screen lists the microphones (a PC). A phone and a
  /// tablet record with their own microphone: its name alone. null: as
  /// [phone] says.
  final bool? micList;

  /// ui-024 E: the phone's look. The same three steps and words, lower (a
  /// landscape phone is 375 to 430 high), without what belongs to a
  /// keyboard and a desk: the key names on the buttons, the microphone
  /// list. The listen step is its own layout.
  final bool phone;

  /// ui-028: the beats of a take that is not heard, for the screen.
  final ValueListenable<BeatTick?>? beat;

  /// The take's click is heard (headphones). false (speakers): no sound,
  /// the border and a number show the beat.
  final bool heard;

  /// The ready screen has the "listening on headphones" switch.
  final bool listenSwitch;

  /// Before the count-in (the first take asks how the singer listens).
  /// false: no take.
  final Future<bool> Function()? beforeTake;

  final int bpm, bars;

  /// The converted melody (the editor's own list: a key change edits it in
  /// place), its length in steps and the playhead step.
  final List<PitchNote> notes;
  final int steps;
  final ValueListenable<double> playhead;

  /// The melody is playing / the hummed take is playing / there is a take.
  final bool playing, playingTake, hasTake;

  /// "A minor", and the melody's GM program.
  final String keyLabel;
  final int program;

  // the take (see [HumTake])
  final Future<HumConversionResult> Function(HumConversionRequest request)
  onConvert;
  final void Function(bool accent)? onClick;
  final VoidCallback? startBacking, stopBacking;
  final ValueChanged<int>? onRecordedMs;
  final int maxMs, countInBeats;

  /// Play / stop the melody, play / stop the take, open the key window.
  final VoidCallback onListen, onPlayTake, onKey;
  final ValueChanged<int> onInstrument;

  /// "Add this melody" / leave without a song / stop whatever sounds.
  final VoidCallback onApply, onLeave, onStopSound;

  @override
  State<HumStartScreen> createState() => HumStartScreenState();
}

class HumStartScreenState extends State<HumStartScreen> {
  final _take = GlobalKey<HumTakeState>();
  final _focus = FocusNode(debugLabel: 'hum-start');

  /// The recording screens are up (else: the listen screen).
  late bool _recording = widget.notes.isEmpty;

  /// Recording again while a melody is kept: "cancel" and ← go back to it.
  bool get _retake => _recording && widget.notes.isNotEmpty;
  bool _exitToReview = false;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    // the editor's own command area asks for the focus first: Enter and Esc
    // belong to this screen while it is up
    _refocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _refocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.of(context)?.isCurrent != false) {
        _focus.requestFocus();
      }
    });
  }

  // ── leaving ───────────────────────────────────────────────────────
  void _leaveFlow() {
    final take = _take.currentState;
    if (_recording && take != null) {
      _exitToReview = false;
      take.leave();
    } else {
      widget.onStopSound();
      widget.onLeave();
    }
  }

  void _toReview() {
    final take = _take.currentState;
    if (take == null) {
      setState(() => _recording = false);
      _refocus();
      return;
    }
    _exitToReview = true;
    take.leave();
  }

  void _takeLeft() {
    if (!mounted) return;
    if (_exitToReview) {
      _exitToReview = false;
      setState(() => _recording = false);
      _refocus();
    } else {
      widget.onLeave();
    }
  }

  Future<void> _discardThenLeave() async {
    if (_asking) return;
    _asking = true;
    final bool leave;
    try {
      leave = await showHumDiscardDialog(context);
    } finally {
      _asking = false;
    }
    if (!mounted) return;
    if (leave) {
      _leaveFlow();
    } else {
      _refocus();
    }
  }

  /// ← (and the system "back"). Leaves the flow, asking first when there is
  /// a recording or a melody to lose; recording again goes back to the
  /// melody instead.
  void back() {
    final phase = _take.currentState?.phase;
    if (!_recording) {
      _discardThenLeave();
    } else if (phase == 'conversionError') {
      _discardThenLeave();
    } else if (_retake) {
      _toReview();
    } else if (phase == 'converting') {
      _discardThenLeave();
    } else {
      _leaveFlow();
    }
  }

  /// "Cancel" on the count-in, recording and converting screens.
  void _cancelTake() {
    if (_retake) {
      _toReview();
    } else {
      _take.currentState?.backToReady();
    }
  }

  void _escape() {
    if (!_recording) return back();
    switch (_take.currentState?.phase) {
      case 'countin' || 'listen' || 'converting':
        _cancelTake();
      case 'error':
        _leaveError();
      default:
        back();
    }
  }

  void _leaveError() {
    if (_retake) {
      _toReview();
    } else {
      _leaveFlow();
    }
  }

  void _retakeNow() {
    widget.onStopSound();
    setState(() => _recording = true);
    _refocus();
  }

  void _takeDone() {
    if (!mounted) return;
    setState(() => _recording = false);
    _refocus();
  }

  // ── keys ──────────────────────────────────────────────────────────
  /// Space (also what the editor's own Space is routed to while this screen
  /// is up): start recording / play the melody.
  bool space() => _primary(space: true);

  bool _primary({required bool space}) {
    if (!_recording) {
      if (!space) return false;
      widget.onListen();
      return true;
    }
    final take = _take.currentState;
    switch (take?.phase) {
      case 'ready':
        _startTake();
        return true;
      case 'listen' when !space:
        take!.finishTake();
        return true;
    }
    return false;
  }

  /// "Start recording" (the button and Space): the count-in, after
  /// [HumStartScreen.beforeTake] said yes.
  bool _startingTake = false;
  Future<void> _startTake() async {
    if (_startingTake) return;
    final before = widget.beforeTake;
    if (before != null) {
      _startingTake = true;
      final bool go;
      try {
        go = await before();
      } finally {
        _startingTake = false;
      }
      if (!mounted) return;
      _refocus(); // a window may have taken the focus
      if (!go) return;
    }
    await _take.currentState?.startTake();
  }

  /// The count-in and the recording through speakers: the border of the
  /// area under the title row shows the beat.
  Widget _beatFrame(Widget body) {
    final beat = widget.beat;
    if (beat == null || widget.heard) return body;
    return BeatFlash(
      key: const ValueKey('hum-beat-flash'),
      signal: beat,
      bpm: widget.bpm,
      child: body,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _escape();
      return KeyEventResult.handled;
    }
    final space = key == LogicalKeyboardKey.space;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!space && !enter) return KeyEventResult.ignored;
    // a focused button takes its own Space / Enter
    final focused = FocusManager.instance.primaryFocus;
    if (focused != null && focused != node) {
      var button = false;
      focused.context?.visitAncestorElements((element) {
        final widget = element.widget;
        button =
            widget is ButtonStyleButton ||
            widget is IconButton ||
            widget is InkResponse ||
            widget is PopupMenuButton;
        return !button && widget is! HumStartScreen;
      });
      if (button) return KeyEventResult.ignored;
    }
    return _primary(space: space)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  // ── the frame ─────────────────────────────────────────────────────
  Widget _frame(L10n l, {required int step, required Widget body}) => Column(
    children: [
      Container(
        height: widget.phone ? 44 : 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          color: LT.surface,
          border: Border(bottom: BorderSide(color: LT.border)),
        ),
        child: Row(
          children: [
            IconBtn(
              key: const ValueKey('hum-back'),
              icon: LtIcons.arrowBack,
              size: 30,
              tooltip: l.ltEditorBack,
              onTap: back,
            ),
            const SizedBox(width: 10),
            // the title takes the room that is left: the steps sit at the
            // right edge
            Expanded(
              child: Text(
                l.humStartTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
              ),
            ),
            const SizedBox(width: 16),
            _Steps(step: step),
            const SizedBox(width: 6),
          ],
        ),
      ),
      Expanded(child: body),
    ],
  );

  Widget _centered(Key key, List<Widget> children, {double width = 560}) =>
      Center(
        key: key,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: widget.phone ? 8 : 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
      );

  // ── the recording screens ─────────────────────────────────────────
  Widget _takeScreen(BuildContext context, HumTakeState take) {
    final l = L10n.of(context);
    return switch (take.phase) {
      'ready' => _frame(l, step: 1, body: _ready(l, take)),
      'countin' => _frame(l, step: 1, body: _beatFrame(_countIn(l, take))),
      'listen' => _frame(l, step: 1, body: _beatFrame(_listening(l, take))),
      'conversionError' => _frame(l, step: 2, body: _failed(l, take)),
      'error' => _frame(l, step: 1, body: _micError(l, take)),
      _ => _frame(l, step: 2, body: _converting(l)),
    };
  }

  Widget _ready(L10n l, HumTakeState take) {
    final phone = widget.phone;
    Widget tip(IconData icon, String text) => Padding(
      padding: EdgeInsets.symmetric(vertical: phone ? 2 : 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Ms(icon, size: phone ? 17 : 19, color: LT.lime),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              text,
              style: LTType.inter(size: phone ? 13 : 14, color: LT.t1, height: 1.35),
            ),
          ),
        ],
      ),
    );
    final level = take.inputLevel;
    final mic = take.mic;
    return _centered(const ValueKey('hum-ready'), [
      Text(
        l.humReadyTitle,
        textAlign: TextAlign.center,
        style: LTType.inter(size: phone ? 22 : 30, weight: FontWeight.w800, color: LT.t1, height: 1.2),
      ),
      SizedBox(height: phone ? 6 : 16),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tip(LtIcons.volumeOff, l.humReadyTip1),
          tip(LtIcons.timer, l.humReadyTip2),
          tip(LtIcons.wifi, l.humReadyTip3),
        ],
      ),
      SizedBox(height: phone ? 8 : 18),
      Container(
        key: const ValueKey('hum-mic'),
        constraints: BoxConstraints(minHeight: phone ? 40 : 46),
        padding: const EdgeInsets.fromLTRB(14, 4, 16, 4),
        decoration: BoxDecoration(
          color: LT.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: LT.border),
        ),
        child: Row(
          children: [
            const Ms(LtIcons.mic, size: 18, color: LT.t1),
            const SizedBox(width: 4),
            // (a phone records with its own microphone: no list)
            if (!(widget.micList ?? !phone))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  l.vocalDeviceMic,
                  key: const ValueKey('hum-mic-name'),
                  maxLines: 1,
                  style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1),
                ),
              )
            else
              Flexible(child: _MicPicker(take: take)),
            if (level != null) ...[
              const SizedBox(width: 10),
              Expanded(
                // the words next to it say the same ("sound is coming in")
                child: ExcludeSemantics(
                  child: Container(
                    key: const ValueKey('hum-mic-level'),
                    height: 6,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: LT.surface3,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: level.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: mic == HumMic.silent ? LT.t3 : LT.lime,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (mic != HumMic.unknown) ...[
              const SizedBox(width: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  mic == HumMic.ok ? l.humReadyMicOk : l.humReadyMicSilent,
                  key: const ValueKey('hum-mic-status'),
                  style: LTType.inter(
                    size: 12,
                    weight: FontWeight.w700,
                    color: mic == HumMic.ok ? LT.lime : LT.amber,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      if (widget.listenSwitch) ...[
        const SizedBox(height: 10),
        const ListenModeSwitch(id: 'hum-listen-mode'),
      ],
      SizedBox(height: phone ? 8 : 18),
      _Pill(
        key: const ValueKey('hum-start'),
        label: l.humReadyStart,
        icon: LtIcons.mic,
        kbd: widget.phone || !InputKind.instance.keys ? null : 'Space',
        primary: true,
        height: phone ? 48 : 56,
        onTap: _startTake,
      ),
      SizedBox(height: phone ? 6 : 16),
      Text(
        // ui-028: heard (headphones) or shown (speakers)
        widget.heard ? l.humReadyTempo(widget.bpm) : l.humReadyTempoFlash(widget.bpm),
        key: const ValueKey('hum-ready-tempo'),
        textAlign: TextAlign.center,
        style: LTType.inter(size: 13, color: LT.t2),
      ),
    ]);
  }

  Widget _countIn(L10n l, HumTakeState take) {
    final beats = widget.countInBeats;
    final gone = (beats - take.count + 1).clamp(0, beats);
    return _centered(const ValueKey('hum-countin'), [
      Text(
        '${take.count}',
        key: const ValueKey('hum-countin-number'),
        textScaler: TextScaler.noScaling,
        style: LTType.mono(size: widget.phone ? 84 : 120, weight: FontWeight.w800, color: LT.lime).copyWith(height: widget.phone ? 1.05 : null),
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < beats; i++)
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < gone ? LT.lime : LT.surface3,
              ),
            ),
        ],
      ),
      SizedBox(height: widget.phone ? 8 : 18),
      Semantics(
        liveRegion: true,
        child: Text(
          l.humCountInHint,
          textAlign: TextAlign.center,
          style: LTType.inter(size: 14, color: LT.t2),
        ),
      ),
      SizedBox(height: widget.phone ? 10 : 22),
      _Pill(
        key: const ValueKey('hum-cancel'),
        label: l.cancel,
        kbd: widget.phone || !InputKind.instance.keys ? null : 'Esc',
        onTap: _cancelTake,
      ),
    ]);
  }

  static String _clock(int ms) =>
      '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';

  Widget _listening(L10n l, HumTakeState take) {
    final max = math.max(1, take.maxMs);
    return _centered(const ValueKey('hum-recording'), width: 800, [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(color: LT.danger, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              l.humRecording,
              style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.danger),
            ),
          ),
        ],
      ),
      if (!widget.heard && widget.beat != null) ...[
        SizedBox(height: widget.phone ? 4 : 10),
        BeatCount(signal: widget.beat!, size: widget.phone ? 44 : 64),
      ],
      SizedBox(height: widget.phone ? 6 : 18),
      SizedBox(
        height: widget.phone ? 60 : 130,
        width: double.infinity,
        child: CustomPaint(
          key: const ValueKey('hum-levels'),
          painter: _LevelsPainter(take.levels),
        ),
      ),
      SizedBox(height: widget.phone ? 8 : 22),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Row(
          children: [
            Text(
              _clock(take.recordedMs),
              key: const ValueKey('hum-time'),
              style: LTType.mono(size: 20, weight: FontWeight.w800, color: LT.t1),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                height: 5,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: LT.surface3,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: FractionallySizedBox(
                  widthFactor: (take.recordedMs / max).clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: LT.danger,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _clock(max),
              style: LTType.mono(size: 20, weight: FontWeight.w700, color: LT.t3),
            ),
          ],
        ),
      ),
      SizedBox(height: widget.phone ? 8 : 20),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          _Pill(
            key: const ValueKey('hum-cancel'),
            label: l.cancel,
            height: widget.phone ? 48 : 56,
            onTap: _cancelTake,
          ),
          _Pill(
            key: const ValueKey('hum-restart'),
            label: l.humRecRestart,
            icon: LtIcons.restart,
            height: widget.phone ? 48 : 56,
            onTap: take.restartTake,
          ),
          _Pill(
            key: const ValueKey('hum-done'),
            label: l.humRecDone,
            icon: LtIcons.check,
            kbd: widget.phone || !InputKind.instance.keys ? null : 'Enter',
            primary: true,
            height: widget.phone ? 48 : 56,
            onTap: take.finishTake,
          ),
        ],
      ),
    ]);
  }

  Widget _converting(L10n l) => _centered(const ValueKey('hum-converting'), [
    const SizedBox(
      width: 44,
      height: 44,
      child: CircularProgressIndicator(color: LT.lime, strokeWidth: 3),
    ),
    const SizedBox(height: 22),
    Semantics(
      liveRegion: true,
      child: Text(
        l.humConvertingTitle,
        textAlign: TextAlign.center,
        style: LTType.inter(size: 22, weight: FontWeight.w800, color: LT.t1),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      l.humConvertingHint,
      textAlign: TextAlign.center,
      style: LTType.inter(size: 14, color: LT.t2, height: 1.5),
    ),
    const SizedBox(height: 22),
    _Pill(
      key: const ValueKey('hum-cancel'),
      label: l.cancel,
      kbd: widget.phone || !InputKind.instance.keys ? null : 'Esc',
      onTap: _cancelTake,
    ),
  ]);

  Widget _problem({
    required Key key,
    required String title,
    required List<String> lines,
    required List<Widget> buttons,
  }) => _centered(key, width: 640, [
    const Ms(LtIcons.error, size: 52, color: LT.amber),
    const SizedBox(height: 18),
    Semantics(
      liveRegion: true,
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: LTType.inter(size: 24, weight: FontWeight.w800, color: LT.t1, height: 1.25),
      ),
    ),
    if (lines.isNotEmpty) const SizedBox(height: 12),
    for (final line in lines)
      Text(
        line,
        textAlign: TextAlign.center,
        style: LTType.inter(size: 14, color: LT.t2, height: 1.6),
      ),
    const SizedBox(height: 20),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: buttons,
    ),
  ]);

  Widget _failed(L10n l, HumTakeState take) => _problem(
    key: const ValueKey('hum-failed'),
    title: l.humFailTitle,
    lines: [take.conversionError ?? l.ltHumConversionFailed, l.humFailKept],
    buttons: [
      _Pill(
        key: const ValueKey('hum-fail-discard'),
        label: l.humReviewDiscard,
        height: 56,
        onTap: _discardThenLeave,
      ),
      _Pill(
        key: const ValueKey('hum-fail-retake'),
        label: l.humReviewRetake,
        icon: LtIcons.mic,
        height: 56,
        onTap: take.backToReady,
      ),
      _Pill(
        key: const ValueKey('hum-fail-retry'),
        label: l.humFailRetry,
        icon: LtIcons.refresh,
        primary: true,
        height: 56,
        onTap: take.retryConversion,
      ),
    ],
  );

  /// Not in the pictures: no microphone permission, no microphone, the
  /// recording could not start or was cut off. The same frame as "could not
  /// convert".
  Widget _micError(L10n l, HumTakeState take) => _problem(
    key: const ValueKey('hum-error'),
    title: take.errorText(l),
    lines: const [],
    buttons: [
      _Pill(
        key: const ValueKey('hum-error-leave'),
        label: l.humLeave,
        height: 56,
        onTap: _leaveError,
      ),
      if (take.permissionDenied)
        _Pill(
          key: const ValueKey('hum-error-settings'),
          label: l.editOpenSettings,
          height: 56,
          onTap: () => openAppSettings(),
        ),
      _Pill(
        key: const ValueKey('hum-error-retry'),
        label: l.retry,
        icon: LtIcons.refresh,
        primary: true,
        height: 56,
        onTap: take.backToReady,
      ),
    ],
  );

  // ── the listen screen ─────────────────────────────────────────────
  String _instrumentName(L10n l) {
    for (final i in HumStartInstrument.values) {
      if (i.program == widget.program) return i.label(l);
    }
    return instrumentLabel('melody', widget.program);
  }

  /// ui-024 E: the listen step on a phone. The notes take the height that
  /// is left; under them the instruments (the chips scroll) with "listen",
  /// then the key and the hummed take; at the bottom "record again" and
  /// "add this melody". (← leaves without a song, after asking.)
  Widget _reviewPhone(BuildContext context, L10n l) {
    final ko = Localizations.localeOf(context).languageCode == 'ko';
    final name = _instrumentName(l);
    final withName = ko ? koWithRo(name) : name;
    final playLabel = widget.playing ? l.humReviewPlaying(withName) : l.humReviewPlay(withName);
    return Padding(
      key: const ValueKey('hum-review'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              key: const ValueKey('hum-review-roll'),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: LT.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LT.border),
              ),
              child: CustomPaint(
                size: Size.infinite,
                painter: MelodyRollPainter(
                  notes: widget.notes,
                  steps: widget.steps,
                  playhead: widget.playing ? widget.playhead : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: const ValueKey('hum-review-instruments'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final i in HumStartInstrument.values) ...[
                          _Chip(
                            key: ValueKey('hum-inst-${i.name}'),
                            label: i.label(l),
                            selected: i.program == widget.program,
                            onTap: () => widget.onInstrument(i.program),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Semantics(
                  button: true,
                  label: playLabel,
                  child: ExcludeSemantics(
                    child: OutlinedButton.icon(
                      key: const ValueKey('hum-review-play'),
                      onPressed: widget.onListen,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: LT.t1,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: BorderSide(color: widget.playing ? LT.lime : LT.borderStrong),
                        shape: const StadiumBorder(),
                      ),
                      icon: Ms(
                        widget.playing ? LtIcons.stop : LtIcons.playArrow,
                        size: 18,
                        color: widget.playing ? LT.lime : LT.t1,
                        fill: widget.playing ? 1 : 0,
                      ),
                      label: Text(
                        playLabel,
                        key: const ValueKey('hum-review-play-label'),
                        maxLines: 1,
                        style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                _Pill(
                  key: const ValueKey('hum-review-retake'),
                  label: l.humReviewRetake,
                  icon: LtIcons.restart,
                  height: 40,
                  onTap: _retakeNow,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _Pill(
                          key: const ValueKey('hum-review-key'),
                          label: l.humReviewKey(widget.keyLabel),
                          trailing: LtIcons.expandMore,
                          height: 40,
                          onTap: widget.onKey,
                        ),
                        if (widget.hasTake) ...[
                          const SizedBox(width: 6),
                          _Pill(
                            key: const ValueKey('hum-review-take'),
                            label: l.humReviewPlayTake,
                            icon: widget.playingTake ? LtIcons.stop : LtIcons.mic,
                            height: 40,
                            onTap: widget.onPlayTake,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _Pill(
                  key: const ValueKey('hum-review-apply'),
                  label: l.humReviewApply,
                  icon: LtIcons.check,
                  primary: true,
                  height: 44,
                  onTap: widget.onApply,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _review(BuildContext context, L10n l) {
    if (widget.phone) return _reviewPhone(context, l);
    final ko = Localizations.localeOf(context).languageCode == 'ko';
    final name = _instrumentName(l);
    final withName = ko ? koWithRo(name) : name;
    return LayoutBuilder(
      builder: (context, box) {
        final pad = box.maxWidth >= 1100 ? 60.0 : 28.0;
        return Column(
          key: const ValueKey('hum-review'),
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(pad, 28, pad, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.humReviewTitle,
                      style: LTType.inter(size: 26, weight: FontWeight.w800, color: LT.t1, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.humReviewHint,
                      style: LTType.inter(size: 14, color: LT.t2, height: 1.45),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      key: const ValueKey('hum-review-roll'),
                      height: (box.maxHeight * .34).clamp(130.0, 300.0),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: LT.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: LT.border),
                      ),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: MelodyRollPainter(
                          notes: widget.notes,
                          steps: widget.steps,
                          playhead: widget.playing ? widget.playhead : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: widget.playing
                              ? l.humReviewPlaying(withName)
                              : l.humReviewPlay(withName),
                          child: Material(
                            color: LT.lime,
                            shape: const CircleBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: const ValueKey('hum-review-play'),
                              onTap: widget.onListen,
                              child: SizedBox(
                                width: 56,
                                height: 56,
                                child: Center(
                                  child: Ms(
                                    widget.playing ? LtIcons.stop : LtIcons.playArrow,
                                    size: 30,
                                    color: LT.bg,
                                    fill: widget.playing ? 1 : 0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ExcludeSemantics(
                                      child: Text(
                                        widget.playing
                                            ? l.humReviewPlaying(withName)
                                            : l.humReviewPlay(withName),
                                        key: const ValueKey('hum-review-play-label'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text('Space', style: LTType.inter(size: 12, color: LT.t3)),
                                  ],
                                ),
                              ),
                              if (widget.hasTake) ...[
                                const SizedBox(width: 20),
                                Flexible(
                                  child: _Pill(
                                    key: const ValueKey('hum-review-take'),
                                    label: l.humReviewPlayTake,
                                    icon: widget.playingTake ? LtIcons.stop : LtIcons.mic,
                                    height: 36,
                                    onTap: widget.onPlayTake,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _Pill(
                          key: const ValueKey('hum-review-key'),
                          label: l.humReviewKey(widget.keyLabel),
                          trailing: LtIcons.expandMore,
                          height: 36,
                          onTap: widget.onKey,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l.humReviewPickInstrument,
                      style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final i in HumStartInstrument.values)
                          _Chip(
                            key: ValueKey('hum-inst-${i.name}'),
                            label: i.label(l),
                            selected: i.program == widget.program,
                            onTap: () => widget.onInstrument(i.program),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
              child: Row(
                children: [
                  Expanded(
                    child: _Pill(
                      key: const ValueKey('hum-review-discard'),
                      label: l.humReviewDiscard,
                      icon: LtIcons.close,
                      onTap: _discardThenLeave,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Pill(
                      key: const ValueKey('hum-review-retake'),
                      label: l.humReviewRetake,
                      icon: LtIcons.mic,
                      onTap: _retakeNow,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Pill(
                      key: const ValueKey('hum-review-apply'),
                      label: l.humReviewApply,
                      icon: LtIcons.check,
                      primary: true,
                      onTap: widget.onApply,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ColoredBox(
        color: LT.bg,
        child:
            _recording
                ? HumTake(
                  key: _take,
                  trackLabel: l.humStartTitle,
                  accent: LT.lime,
                  onConvert: widget.onConvert,
                  bpm: widget.bpm,
                  bars: widget.bars,
                  countInBeats: widget.countInBeats,
                  onClick: widget.onClick,
                  startBacking: widget.startBacking,
                  stopBacking: widget.stopBacking,
                  maxMs: widget.maxMs,
                  onRecordedMs: widget.onRecordedMs,
                  screen: _takeScreen,
                  onExit: _takeLeft,
                  onDone: _takeDone,
                )
                : _frame(l, step: 2, body: _review(context, l)),
      ),
    );
  }
}

/// "1 Record › 2 Listen › 3 Editor": only the step we are on is bright.
class _Steps extends StatelessWidget {
  const _Steps({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final names = [l.humReviewSteps1, l.humReviewSteps2, l.humReviewSteps3];
    return Semantics(
      key: const ValueKey('hum-steps'),
      container: true,
      label: '$step / 3 · ${names[step - 1]}',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Ms(LtIcons.chevronRight, size: 14, color: LT.t3),
                ),
              Text(
                '${i + 1} ${names[i]}',
                key: ValueKey('hum-step-${i + 1}${i + 1 == step ? '-on' : ''}'),
                style: LTType.inter(
                  size: 12,
                  weight: i + 1 == step ? FontWeight.w800 : FontWeight.w500,
                  color: i + 1 == step ? LT.lime : LT.t3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The device name in the microphone row; a click lists the microphones.
class _MicPicker extends StatelessWidget {
  const _MicPicker({required this.take});
  final HumTakeState take;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final current = take.device;
    PopupMenuItem<String> item(String id, String label, {Key? key}) => PopupMenuItem<String>(
      key: key,
      value: id,
      height: 40,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: (current?.id ?? '') == id
                ? const Ms(LtIcons.check, size: 16, color: LT.lime)
                : null,
          ),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 13, color: LT.t1),
            ),
          ),
        ],
      ),
    );
    return PopupMenuButton<String>(
      key: const ValueKey('hum-mic-pick'),
      tooltip: l.humMicPick,
      color: LT.surface2,
      position: PopupMenuPosition.under,
      onSelected: (id) {
        InputDevice? picked;
        for (final d in take.devices) {
          if (d.id == id) picked = d;
        }
        take.pickDevice(picked);
      },
      itemBuilder: (context) => [
        item('', l.humMicDefault, key: const ValueKey('hum-mic-default')),
        for (final (i, d) in take.devices.indexed)
          item(d.id, d.label, key: ValueKey('hum-mic-$i')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                current?.label ?? l.humMicDefault,
                key: const ValueKey('hum-mic-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1),
              ),
            ),
            const SizedBox(width: 6),
            const Ms(LtIcons.expandMore, size: 18, color: LT.t2),
          ],
        ),
      ),
    );
  }
}

/// A rounded button: lime when [primary], an outline otherwise. [kbd] is the
/// key that does the same.
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailing,
    this.kbd,
    this.primary = false,
    this.height = 48,
  });
  final String label;
  final VoidCallback onTap;
  final IconData? icon, trailing;
  final String? kbd;
  final bool primary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? LT.bg : LT.t1;
    final small = height < 44;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Ms(icon!, size: small ? 16 : 20, color: fg),
          SizedBox(width: small ? 6 : 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(
              size: small ? 13 : (height >= 56 ? 15 : 14),
              weight: FontWeight.w800,
              color: fg,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          Ms(trailing!, size: 16, color: fg),
        ],
        if (kbd != null) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: primary ? LT.bg.withValues(alpha: .55) : LT.borderStrong,
              ),
            ),
            child: Text(
              kbd!,
              style: LTType.mono(
                size: 11,
                weight: FontWeight.w700,
                color: primary ? LT.bg.withValues(alpha: .8) : LT.t2,
              ),
            ),
          ),
        ],
      ],
    );
    final padding = EdgeInsets.symmetric(horizontal: small ? 14 : (height >= 56 ? 24 : 18));
    if (primary) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: LT.lime,
          foregroundColor: LT.bg,
          minimumSize: Size(0, height),
          padding: padding,
          shape: const StadiumBorder(),
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: LT.t1,
        minimumSize: Size(0, height),
        padding: padding,
        side: const BorderSide(color: LT.borderStrong),
        shape: const StadiumBorder(),
      ),
      child: child,
    );
  }
}

/// One instrument of the listen screen; the chosen one is lime.
class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? LT.lime : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? LT.lime : LT.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: LTType.inter(
              size: 13,
              weight: FontWeight.w700,
              color: selected ? LT.bg : LT.t1,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The input while recording: one bar per level reading, newest on the right.
class _LevelsPainter extends CustomPainter {
  _LevelsPainter(this.levels);
  final List<double> levels;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty || size.width <= 0) return;
    final slot = size.width / levels.length;
    final width = math.min(6.0, slot * .55);
    final paint = Paint()..color = LT.lime;
    for (var i = 0; i < levels.length; i++) {
      final h = math.max(width, levels[i].clamp(0.0, 1.0) * size.height);
      final x = slot * i + (slot - width) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h) / 2, width, h),
          Radius.circular(width / 2),
        ),
        paint,
      );
    }
  }

  // the list is replaced with every reading
  @override
  bool shouldRepaint(_LevelsPainter old) => !identical(old.levels, levels);
}
