import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../../audio/guitar_engine.dart';

class GuitarAmpFace extends StatelessWidget {
  const GuitarAmpFace({
    super.key,
    required this.enabled,
    required this.values,
    required this.onToggle,
    required this.onChanged,
    required this.powerLabel,
  });

  final bool enabled;
  final Map<GuitarDetail, double> values;
  final VoidCallback onToggle;
  final void Function(GuitarDetail, double) onChanged;
  final String powerLabel;
  static const controls = [
    GuitarDetail.ampGain,
    GuitarDetail.bass,
    GuitarDetail.middle,
    GuitarDetail.treble,
    GuitarDetail.master,
  ];
  static const legends = ['GAIN', 'BASS', 'MIDDLE', 'TREBLE', 'MASTER'];

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 3,
    child: LayoutBuilder(
      builder: (_, bounds) {
        final w = bounds.maxWidth, h = bounds.maxHeight;
        return Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/guitar/amp.png',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
            Positioned(
              left: w * .12,
              top: h * .30,
              child: Row(
                children: [
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      0,
                      .25,
                      0,
                      0,
                      158,
                      0,
                      .23,
                      0,
                      0,
                      158,
                      0,
                      .2,
                      0,
                      0,
                      156,
                      0,
                      1.25,
                      0,
                      0,
                      -44,
                    ]),
                    child: Image.asset(
                      'assets/icon/app_logo_120.png',
                      height: h * .16,
                      excludeFromSemantics: true,
                    ),
                  ),
                  SizedBox(width: w * .01),
                  Text(
                    'HumTrack',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: h * .14,
                      color: const Color(0xffefede1),
                      height: 1,
                      fontWeight: FontWeight.w800,
                      fontStyle: FontStyle.italic,
                      shadows: const [
                        Shadow(
                          color: Colors.black,
                          offset: Offset(1, 2),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: w * .075,
              right: w * .075,
              top: h * .63,
              bottom: h * .10,
              child: Row(
                children: [
                  for (var i = 0; i < controls.length; i++)
                    Expanded(
                      child: GuitarKnob(
                        key: ValueKey('amp-knob-${controls[i].name}'),
                        min: controls[i].min,
                        max: controls[i].max,
                        steps: controls[i].steps,
                        dialMarks: true,
                        value: values[controls[i]]!,
                        legend: legends[i],
                        valueText: '${values[controls[i]]!.round()} dB',
                        onChanged: (v) => onChanged(controls[i], v),
                      ),
                    ),
                  Expanded(
                    child: Center(
                      child: IconButton(
                        key: const ValueKey('pedal-amp'),
                        tooltip: powerLabel,
                        isSelected: enabled,
                        onPressed: onToggle,
                        padding: EdgeInsets.zero,
                        iconSize: (h * .13).clamp(16.0, 30.0).toDouble(),
                        color:
                            enabled
                                ? const Color(0xffb7eb53)
                                : const Color(0xffc3c0b8),
                        icon: const Icon(Icons.power_settings_new),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _DialMarks extends CustomPainter {
  const _DialMarks();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final ink =
        Paint()
          ..color = const Color(0xffebe2cb)
          ..strokeWidth = 1;
    for (var i = 0; i <= 10; i++) {
      final a = (i / 10 - .5) * math.pi * 1.5;
      final unit = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(
        c + unit * (radius + 1),
        c + unit * (radius + (i.isEven ? 4 : 3)),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_DialMarks oldDelegate) => false;
}

class GuitarKnob extends StatefulWidget {
  const GuitarKnob({
    super.key,
    required this.min,
    required this.max,
    required this.steps,
    this.dialMarks = false,
    this.capColors = const [
      Color(0xff555651),
      Color(0xff282925),
      Color(0xff10110f),
    ],
    this.pointerColor = const Color(0xfff0ead7),
    required this.value,
    required this.legend,
    required this.valueText,
    required this.onChanged,
  });
  final double min, max;
  final int steps;
  final bool dialMarks;
  final List<Color> capColors;
  final Color pointerColor;
  final double value;
  final String legend;
  final String valueText;
  final ValueChanged<double> onChanged;

  @override
  State<GuitarKnob> createState() => _GuitarKnobState();
}

class _GuitarKnobState extends State<GuitarKnob> {
  double dragValue = 0;

  void adjust(double value) {
    final step = (widget.max - widget.min) / widget.steps;
    final position = ((value - widget.min) / step).round();
    widget.onChanged(
      (widget.min + position * step).clamp(widget.min, widget.max).toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final range = widget.max - widget.min;
    final fraction = (widget.value - widget.min) / range;
    // The labeled sliders below the face provide keyboard and accessibility input.
    return ExcludeSemantics(
      child: Tooltip(
        message: '${widget.legend}  ${widget.valueText}',
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeUpDown,
          child: Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent && event.scrollDelta.dy != 0) {
                GestureBinding.instance.pointerSignalResolver.register(event, (
                  _,
                ) {
                  adjust(
                    widget.value -
                        event.scrollDelta.dy.sign * range / widget.steps,
                  );
                });
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (_) => dragValue = widget.value,
              onVerticalDragUpdate: (event) {
                dragValue =
                    (dragValue - event.delta.dy * range / 110)
                        .clamp(widget.min, widget.max)
                        .toDouble();
                adjust(dragValue);
              },
              child: LayoutBuilder(
                builder: (_, box) {
                  final size = math.min(
                    box.maxHeight * .65,
                    box.maxWidth * .63,
                  );
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CustomPaint(
                        painter: widget.dialMarks ? const _DialMarks() : null,
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xff92918a)),
                            gradient: RadialGradient(
                              center: const Alignment(-.35, -.35),
                              radius: .95,
                              colors: widget.capColors,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black87,
                                offset: Offset(0, 2),
                                blurRadius: 2,
                              ),
                            ],
                          ),
                          child: Transform.rotate(
                            angle: (fraction - .5) * math.pi * 1.5,
                            child: Align(
                              alignment: const Alignment(0, -.86),
                              child: Container(
                                width: math.max(1.5, size * .075),
                                height: size * .30,
                                color: widget.pointerColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.legend,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize:
                                (box.maxHeight * .17)
                                    .clamp(6.0, 13.0)
                                    .toDouble(),
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xfff1ebdb),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
