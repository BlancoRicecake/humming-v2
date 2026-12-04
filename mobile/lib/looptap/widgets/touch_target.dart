// ui-029 B (docs/specs/ui/ui-029-tablet-wide-layout.md): the desktop layout
// on a touch device (a tablet). Its controls are drawn at the PC's sizes
// (36, 30, 22 ...); a finger needs 44.
//
// [TouchTarget] gives its child a box of at least 44 x 44 and sends a press
// anywhere in that box to the child: a press beside the child lands on the
// child's nearest point. What is drawn does not change. On a PC it is the
// child alone (nothing is laid out differently).
//
// Two ways to use it: around one small button, or around a pill that holds
// several controls (the pill keeps its look; a press just above or below
// it reaches the control at that place).
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../layout_mode.dart';

/// The least a finger needs.
const double kTouchTarget = 44;

/// [touch] on a touch device, [mouse] on a PC.
double touchSize(double mouse, [double touch = kTouchTarget]) => LayoutMode.touch ? touch : mouse;

class TouchTarget extends StatelessWidget {
  const TouchTarget({super.key, this.width = kTouchTarget, this.height = kTouchTarget, required this.child});

  /// The least the box is on a touch device (0: the child's own).
  final double width, height;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      LayoutMode.touch ? _TouchBox(minWidth: width, minHeight: height, child: child) : child;
}

/// A row of small controls (a tool row, a header): on a touch device a
/// press above or below a control, inside the row, reaches the control at
/// that place. Nothing is laid out differently: give the row a height of 44
/// ([touchSize]) where it is lower.
class TouchBand extends StatelessWidget {
  const TouchBand({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutMode.touch ? _TouchBandBox(child: child) : child;
}

class _TouchBandBox extends SingleChildRenderObjectWidget {
  const _TouchBandBox({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchBand();
}

class _RenderTouchBand extends RenderProxyBox {
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final box = child;
    if (box == null) return false;
    if (box.hitTest(result, position: position)) return true;
    // (the controls are centred in the row: its middle line crosses them)
    final mid = Offset(position.dx, size.height / 2);
    return result.addWithPaintOffset(
      offset: position - mid,
      position: position,
      hitTest: (result, _) => box.hitTest(result, position: mid),
    );
  }
}

class _TouchBox extends SingleChildRenderObjectWidget {
  const _TouchBox({required this.minWidth, required this.minHeight, super.child});
  final double minWidth, minHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchBox(minWidth, minHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderTouchBox renderObject) {
    renderObject
      ..minWidth = minWidth
      ..minHeight = minHeight;
  }
}

class _RenderTouchBox extends RenderShiftedBox {
  _RenderTouchBox(this._minWidth, this._minHeight) : super(null);

  double _minWidth, _minHeight;
  set minWidth(double value) {
    if (value == _minWidth) return;
    _minWidth = value;
    markNeedsLayout();
  }

  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(_minWidth, super.computeMinIntrinsicWidth(height));
  @override
  double computeMaxIntrinsicWidth(double height) => math.max(_minWidth, super.computeMaxIntrinsicWidth(height));
  @override
  double computeMinIntrinsicHeight(double width) => math.max(_minHeight, super.computeMinIntrinsicHeight(width));
  @override
  double computeMaxIntrinsicHeight(double width) => math.max(_minHeight, super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = child?.getDryLayout(constraints.loosen()) ?? Size.zero;
    return constraints.constrain(Size(math.max(inner.width, _minWidth), math.max(inner.height, _minHeight)));
  }

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      size = constraints.constrain(Size(_minWidth, _minHeight));
      return;
    }
    // (a parent that fixes the size still fixes the child's)
    final inner = BoxConstraints(
      minWidth: constraints.minWidth > _minWidth ? constraints.minWidth : 0,
      maxWidth: constraints.maxWidth,
      minHeight: constraints.minHeight > _minHeight ? constraints.minHeight : 0,
      maxHeight: constraints.maxHeight,
    );
    box.layout(inner, parentUsesSize: true);
    size = constraints.constrain(Size(math.max(box.size.width, _minWidth), math.max(box.size.height, _minHeight)));
    (box.parentData! as BoxParentData).offset = Offset(
      (size.width - box.size.width) / 2,
      (size.height - box.size.height) / 2,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final box = child;
    if (box == null || !size.contains(position)) return false;
    final at = (box.parentData! as BoxParentData).offset;
    // a press beside the child: the child's nearest point
    final inside = Offset(
      (position.dx - at.dx).clamp(0.0, math.max(0.0, box.size.width - .01)),
      (position.dy - at.dy).clamp(0.0, math.max(0.0, box.size.height - .01)),
    );
    return result.addWithPaintOffset(
      offset: position - inside,
      position: position,
      hitTest: (result, _) => box.hitTest(result, position: inside),
    );
  }
}
