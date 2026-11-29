import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Rounded box whose **stroke stays complete**. Flutter clips the border if
/// `clipBehavior` is set on the same `BoxDecoration` that draws it.
class RoundedFrame extends StatelessWidget {
  const RoundedFrame({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.radius = 20,
    this.borderWidth = 1.5,
    this.borderColor = Colors.black,
    this.fill,
  });

  final Widget child;
  final double? width;
  final double? height;
  final double radius;
  final double borderWidth;
  final Color borderColor;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final innerRadius = (radius - borderWidth).clamp(0.0, radius);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Padding(
        padding: EdgeInsets.all(borderWidth),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(innerRadius),
          child: child,
        ),
      ),
    );
  }
}

/// Olive dashed outline used by the publish "Add photo" tile.
class DashedRoundedBorder extends StatelessWidget {
  const DashedRoundedBorder({
    super.key,
    required this.child,
    this.radius = 10,
    this.color = Colors.black,
    this.strokeWidth = 1.5,
  });

  final Widget child;
  final double radius;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(color: color, radius: radius, strokeWidth: strokeWidth),
      child: child,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final inset = strokeWidth / 2;
    final rrect = RRect.fromLTRBR(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dash = 6.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
