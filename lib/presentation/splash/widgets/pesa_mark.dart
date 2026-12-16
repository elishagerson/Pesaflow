import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';

/// Geometry for the PesaFlow splash mark.
///
/// All coordinates live in the coordinate space of the [Size] they are
/// given: origin at the top-left corner, positive x to the right,
/// positive y down.
abstract final class PesaMarkGeometry {
  /// Radius of the ring for a mark of side [size].
  static double ringRadius(double size) => size * LaunchTokens.ringRadiusFactor;

  /// Bounding rect of the ring for a mark of side [size].
  static Rect ringRect(Size size) {
    final center = size.center(Offset.zero);
    return Rect.fromCircle(center: center, radius: ringRadius(size.width));
  }

  /// Slash start: the center offset towards the upper-left.
  static Offset slashStart(Size size) {
    final center = size.center(Offset.zero);
    final off = _slashOffset(size);
    return center + Offset(-off, off);
  }

  /// Slash end: the center offset towards the lower-right.
  static Offset slashEnd(Size size) {
    final center = size.center(Offset.zero);
    final off = _slashOffset(size);
    return center + Offset(off, -off);
  }

  /// Axis offset of the slash endpoints from the center.
  ///
  /// The slash's half-length (center to endpoint) is `radius *
  /// slashHalfLengthFactor`. Each endpoint sits at 45° to the axes, so
  /// its axis offset is that half-length projected onto an axis, i.e.
  /// multiplied by `0.70710678`.
  static double _slashOffset(Size size) {
    final radius = ringRadius(size.width);
    return radius * LaunchTokens.slashHalfLengthFactor * 0.70710678;
  }
}

/// The PesaFlow splash mark: a ring and a slash.
///
/// The ring is always present as a 22% ghost — the exact frame the native
/// launch screen paints — and [ringDraw] inks it in from 12 o'clock,
/// clockwise. The slash then draws as one stroke from its upper-left end to
/// its lower-right end. Nothing here bounces, reverses or glows; the mark is
/// drawn once and stays.
///
/// Purely decorative — the splash owns the semantics for this mark.
class PesaMark extends StatelessWidget {
  const PesaMark({
    super.key,
    this.size = LaunchTokens.markSize,
    this.color = LaunchTokens.mark,
    this.ringAlpha = 1.0,
    this.scale = 1.0,
    this.ringDraw = 1.0,
    this.slashProgress = 0.0,
  });

  /// Edge length of the mark's box.
  final double size;

  /// Color of the ring and slash.
  final Color color;

  /// Opacity of the inked ring stroke.
  final double ringAlpha;

  /// Uniform scale applied to the painted mark.
  final double scale;

  /// Fraction of the ring that has been drawn, 0..1, clockwise from 12
  /// o'clock.
  final double ringDraw;

  /// Progress of the slash, drawn from its upper-left end, 0..1.
  final double slashProgress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _PesaMarkPainter(
            color: color,
            ringAlpha: ringAlpha,
            scale: scale,
            ringDraw: ringDraw,
            slashProgress: slashProgress,
          ),
        ),
      ),
    );
  }
}

class _PesaMarkPainter extends CustomPainter {
  final Color color;
  final double ringAlpha;
  final double scale;
  final double ringDraw;
  final double slashProgress;

  const _PesaMarkPainter({
    required this.color,
    required this.ringAlpha,
    required this.scale,
    required this.ringDraw,
    required this.slashProgress,
  });

  /// The native launch frame's ring alpha, held under the drawn stroke.
  static const double _ghostAlpha = 0.22;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);

    final radius = PesaMarkGeometry.ringRadius(size.width);
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);

    // Ghost ring: the launch screen's ring, at its launch alpha.
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = LaunchTokens.markStroke
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: _ghostAlpha),
    );

    // The ink: one continuous stroke from 12 o'clock, clockwise. Once the
    // ring is closed the round caps would overlap at the seam, so a closed
    // ring is drawn as a circle instead of a full-sweep arc.
    final draw = ringDraw.clamp(0.0, 1.0);
    if (draw > 0) {
      final ink = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = LaunchTokens.markStroke
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: ringAlpha);
      if (draw >= 1) {
        canvas.drawCircle(Offset.zero, radius, ink);
      } else {
        canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * draw, false, ink);
      }
    }

    // Slash: one pen stroke, upper-left to lower-right.
    final slash = slashProgress.clamp(0.0, 1.0);
    if (slash > 0) {
      final start = PesaMarkGeometry.slashStart(size) - center;
      final end = PesaMarkGeometry.slashEnd(size) - center;
      canvas.drawLine(
        start,
        Offset.lerp(start, end, slash)!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = LaunchTokens.markStroke
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: ringAlpha),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PesaMarkPainter old) =>
      old.color != color ||
      old.ringAlpha != ringAlpha ||
      old.scale != scale ||
      old.ringDraw != ringDraw ||
      old.slashProgress != slashProgress;
}
