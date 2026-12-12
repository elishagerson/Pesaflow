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

/// The PesaFlow splash mark: a ring, a sweeping highlight, a glow and a
/// slash that draws in.
///
/// Purely decorative — the splash owns the semantics for this mark.
class PesaMark extends StatelessWidget {
  const PesaMark({
    super.key,
    this.size = LaunchTokens.markSize,
    this.color = LaunchTokens.mark,
    this.ringAlpha = 1.0,
    this.rotation = 0.0,
    this.scale = 1.0,
    this.sweepProgress = 0.0,
    this.slashProgress = 0.0,
    this.glow = 0.0,
    this.sweepOpacity = 1.0,
  });

  /// Edge length of the mark's box.
  final double size;

  /// Color of the ring, slash and glow.
  final Color color;

  /// Opacity of the ring stroke.
  final double ringAlpha;

  /// Rotation applied to the painted mark, in radians.
  final double rotation;

  /// Uniform scale applied to the painted mark.
  final double scale;

  /// Sweep progress in 0..1.
  final double sweepProgress;

  /// Slash progress in 0..1.
  final double slashProgress;

  /// Glow strength in 0..1.
  final double glow;

  /// Opacity of the sweep highlight in 0..1. Use to fade the sweep after it
  /// completes or to hide it entirely (e.g. reduced motion).
  final double sweepOpacity;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _PesaMarkPainter(
            size: size,
            color: color,
            ringAlpha: ringAlpha,
            rotation: rotation,
            scale: scale,
            sweepProgress: sweepProgress,
            slashProgress: slashProgress,
            glow: glow,
            sweepOpacity: sweepOpacity,
          ),
        ),
      ),
    );
  }
}

class _PesaMarkPainter extends CustomPainter {
  final double size;
  final Color color;
  final double ringAlpha;
  final double rotation;
  final double scale;
  final double sweepProgress;
  final double slashProgress;
  final double glow;
  final double sweepOpacity;

  const _PesaMarkPainter({
    required this.size,
    required this.color,
    required this.ringAlpha,
    required this.rotation,
    required this.scale,
    required this.sweepProgress,
    required this.slashProgress,
    required this.glow,
    required this.sweepOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // The CustomPaint is constrained to the widget's `size`, so the
    // geometry derived from `size` matches the widget's `size`.
    final center = size.center(Offset.zero);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scale);

    final radius = PesaMarkGeometry.ringRadius(size.width);

    // Ring: one stroke, round caps, the mark color at the ring alpha.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = LaunchTokens.markStroke
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: ringAlpha);
    canvas.drawCircle(Offset.zero, radius, ringPaint);

    // Sweep: a 55° window that starts at -pi/2 + 2*pi*sweepProgress.
    // Drawn only while it has visible opacity (faded out after the sweep, and
    // hidden entirely for reduced motion).
    if (sweepProgress > 0 && sweepOpacity > 0) {
      final sweepPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..color = Colors.white.withValues(
          alpha: 0.85 * ringAlpha * sweepOpacity,
        );
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius),
        -math.pi / 2 + 2 * math.pi * sweepProgress,
        (55 * math.pi) / 180,
        false,
        sweepPaint,
      );
    }

    // Glow: two wider rings, no MaskFilter blur.
    if (glow > 0) {
      final glowPaintWide = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..color = color.withValues(alpha: 0.10 * glow);
      final glowPaintNarrow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = color.withValues(alpha: 0.18 * glow);
      canvas.drawCircle(Offset.zero, radius, glowPaintWide);
      canvas.drawCircle(Offset.zero, radius, glowPaintNarrow);
    }

    // Slash: only once the slash progress is positive, drawn from the
    // lerped start to the lerped end, at the slash alpha.
    if (slashProgress > 0) {
      final start = PesaMarkGeometry.slashStart(size) - center;
      final end = PesaMarkGeometry.slashEnd(size) - center;
      final slashPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = LaunchTokens.markStroke
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: slashProgress);
      final from = Offset.lerp(start, end, 0.5 - 0.5 * slashProgress)!;
      final to = Offset.lerp(start, end, 0.5 + 0.5 * slashProgress)!;
      canvas.drawLine(from, to, slashPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PesaMarkPainter old) =>
      old.size != size ||
      old.color != color ||
      old.ringAlpha != ringAlpha ||
      old.rotation != rotation ||
      old.scale != scale ||
      old.sweepProgress != sweepProgress ||
      old.slashProgress != slashProgress ||
      old.glow != glow ||
      old.sweepOpacity != sweepOpacity;
}
