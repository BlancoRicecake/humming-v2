// ui-028 (WO-11, docs/specs/ui/ui-028-hum-beat-flash.md): the beat of a take
// for the eye. Through speakers a click would get into the recording, so the
// place that would have sounded it tells a [BeatSignal] instead, and the
// screen shows it: the border of an area lights up once a beat ([BeatFlash])
// and a number with four cells says which beat it is ([BeatCount]).
//
// Not tied to a screen: a signal and a child. The phone's hum screens
// (PWO-05 E, PWO-10) use the same two widgets.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// One beat, told when the click would have sounded.
@immutable
class BeatTick {
  const BeatTick({
    required this.serial,
    required this.beat,
    required this.accent,
    this.countIn = false,
  });

  /// Goes up with every beat: two beats are never the same value.
  final int serial;

  /// 1-based: the beat of the bar (a take), the count-in beat (a count-in).
  final int beat;

  /// The first beat of the bar (of the count-in).
  final bool accent;
  final bool countIn;
}

/// The beats of a take. null: nothing to show (no take, or it is heard).
class BeatSignal extends ValueNotifier<BeatTick?> {
  BeatSignal() : super(null);

  int _serial = 0;

  void tick({required int beat, required bool accent, bool countIn = false}) {
    value = BeatTick(
      serial: ++_serial,
      beat: beat,
      accent: accent,
      countIn: countIn,
    );
  }

  void clear() => value = null;
}

/// The border of [child] lights up on every beat of [signal] and fades:
/// the first beat of the bar brighter and thicker. Only the border changes,
/// never the whole area.
///
/// - "Reduce motion" (MediaQuery.disableAnimations): no flash at all.
/// - Faster than [maxFlashBpm]: the first beat of the bar only, so the
///   border never flashes more than three times a second.
class BeatFlash extends StatefulWidget {
  const BeatFlash({
    super.key,
    required this.signal,
    required this.bpm,
    required this.child,
    this.color = LT.lime,
    this.radius = 0,
  });

  final ValueListenable<BeatTick?> signal;
  final int bpm;
  final Widget child;
  final Color color;
  final double radius;

  /// Three flashes a second.
  static const maxFlashBpm = 180;

  @override
  State<BeatFlash> createState() => BeatFlashState();
}

class BeatFlashState extends State<BeatFlash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: 1,
    duration: _fadeFor(widget.bpm),
  );
  double _strength = 0;
  bool _accent = false;
  bool _reduce = false;

  /// 0..1: how bright the border is right now.
  double get level => _strength * (1 - Curves.easeOut.transform(_fade.value));

  /// The border's width for the beat that is fading.
  double get strokeWidth => _accent ? 3 : 2;

  /// Half a beat, at most 240 ms.
  static Duration _fadeFor(int bpm) {
    final half = (30000 / bpm.clamp(20, 400)).round();
    return Duration(milliseconds: half.clamp(60, 240));
  }

  @override
  void initState() {
    super.initState();
    widget.signal.addListener(_onBeat);
    // A beat told just before this was built still lights it: the first
    // count-in beat is told in the frame that puts the count-in on screen.
    if (widget.signal.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onBeat();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void didUpdateWidget(BeatFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.signal != widget.signal) {
      oldWidget.signal.removeListener(_onBeat);
      widget.signal.addListener(_onBeat);
    }
    if (oldWidget.bpm != widget.bpm) _fade.duration = _fadeFor(widget.bpm);
  }

  @override
  void dispose() {
    widget.signal.removeListener(_onBeat);
    _fade.dispose();
    super.dispose();
  }

  void _onBeat() {
    final tick = widget.signal.value;
    // (nothing on "no beat": what is fading runs out by itself, and this may
    // be told while the tree is being taken down)
    if (tick == null || !mounted || _reduce) return;
    if (widget.bpm > BeatFlash.maxFlashBpm && !tick.accent) return;
    _accent = tick.accent;
    _strength = tick.accent ? 1 : .5;
    _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _BorderPainter(this, widget.color, widget.radius),
    child: widget.child,
  );
}

class _BorderPainter extends CustomPainter {
  _BorderPainter(this.state, this.color, this.radius)
    : super(repaint: state._fade);

  final BeatFlashState state;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final level = state.level;
    if (level <= .004) return;
    final width = state.strokeWidth;
    final shape = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(width / 2),
      Radius.circular(radius),
    );
    // a soft light inside the border, fading with it
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 6
        ..color = color.withValues(alpha: .22 * level)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: level),
    );
  }

  @override
  bool shouldRepaint(_BorderPainter old) =>
      old.color != color || old.radius != radius || old.state != state;
}

/// Which beat of the bar: a big number and [beats] cells, lit up to the beat.
/// Nothing while there is no beat to show, and nothing during a count-in
/// (the count-in has its own number).
class BeatCount extends StatelessWidget {
  const BeatCount({
    super.key,
    required this.signal,
    this.beats = 4,
    this.size = 64,
    this.color = LT.lime,
  });

  final ValueListenable<BeatTick?> signal;
  final int beats;

  /// The number's size; the cells follow it.
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BeatTick?>(
    valueListenable: signal,
    builder: (context, tick, _) {
      if (tick == null || tick.countIn) return const SizedBox.shrink();
      final beat = tick.beat.clamp(1, beats);
      final cell = (size * .44).clamp(14.0, 34.0);
      // (not read out beat by beat: "recording" is said once elsewhere)
      return ExcludeSemantics(
        child: Column(
          key: const ValueKey('beat-count'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$beat',
              key: const ValueKey('beat-count-number'),
              textScaler: TextScaler.noScaling,
              style: LTType.mono(
                size: size,
                weight: FontWeight.w800,
                color: color,
              ).copyWith(height: 1),
            ),
            SizedBox(height: size * .12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < beats; i++)
                  Container(
                    key: ValueKey('beat-count-cell-${i + 1}${i < beat ? '-on' : ''}'),
                    width: cell,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i < beat ? color : LT.surface3,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
