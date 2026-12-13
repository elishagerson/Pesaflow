import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/launch_tokens.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

/// The silhouettes the PesaLoader morphs between.
enum PesaLoaderShape { ring, burst, square }

/// Radial profiles for the [PesaLoaderShape]s.
///
/// Radii are expressed as multiples of the loader's base radius and are
/// sampled once per point around the ring.
abstract final class PesaLoaderShapes {
  /// Number of points sampled around the silhouette.
  static const int sampleCount = 72;

  /// Fraction of the morph cycle each shape is held before moving on.
  static const double _holdFraction = 0.08;

  /// Fraction of the cycle spent moving between two shapes.
  static const double _moveFraction = (1 - 3 * _holdFraction) / 3;

  /// Radial multiplier for [shape] at [theta] radians.
  static double radius(PesaLoaderShape shape, double theta) {
    switch (shape) {
      case PesaLoaderShape.ring:
        return 1.0;
      case PesaLoaderShape.burst:
        return 1.0 + 0.16 * math.cos(6 * theta);
      case PesaLoaderShape.square:
        final edge = math.max(math.cos(theta).abs(), math.sin(theta).abs());
        return 0.70 / edge;
    }
  }

  /// Radial multiplier of the ring → burst → square → ring cycle at
  /// [progress] (0..1) and [theta] radians.
  static double morphRadius(double progress, double theta) {
    final t = progress.clamp(0.0, 1.0).toDouble();
    final ring = radius(PesaLoaderShape.ring, theta);
    final burst = radius(PesaLoaderShape.burst, theta);
    final square = radius(PesaLoaderShape.square, theta);

    final burstStart = _holdFraction;
    final burstHoldEnd = burstStart + _moveFraction;
    final squareStart = burstHoldEnd + _holdFraction;
    final squareHoldEnd = squareStart + _moveFraction;
    final ringStart = squareHoldEnd + _holdFraction;

    if (t < burstStart) {
      return ring;
    }
    if (t < burstHoldEnd) {
      return _mix(ring, burst, (t - burstStart) / _moveFraction);
    }
    if (t < squareStart) {
      return burst;
    }
    if (t < squareHoldEnd) {
      return _mix(burst, square, (t - squareStart) / _moveFraction);
    }
    if (t < ringStart) {
      return square;
    }
    return _mix(square, ring, (t - ringStart) / (1.0 - ringStart));
  }

  static double _mix(double from, double to, double t) {
    final eased = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    return from + (to - from) * eased;
  }
}

/// A decorative, shape-morphing loader for PesaFlow.
///
/// The silhouette drifts between a ring, a burst and a rounded square while
/// slowly rotating. Purely decorative — it carries no semantics; callers that
/// need an announced loader wrap it in [Semantics] with a localized label and
/// optionally [liveRegion].
///
/// The stroke width scales with [size] (4.5px at the 72px splash default,
/// ~2.75px at 44px in-app). The default color resolves to
/// [ThemeData.colorScheme.primary] so the loader reads on any surface; pass
/// [LaunchTokens.mark] for the dark splash field.
///
/// Honor reduced motion by passing `reduceMotion: context.isReducedMotion`,
/// or leave `reduceMotion` null so the loader follows
/// [MediaQuery.disableAnimations].
class PesaLoader extends StatefulWidget {
  /// Edge length of the loader's box, in logical pixels.
  final double size;

  /// Stroke color. Defaults to [ThemeData.colorScheme.primary].
  final Color? color;

  /// When true, the loader freezes on its resting ring shape. When null
  /// (the default), the loader follows [MediaQuery.disableAnimations].
  final bool? reduceMotion;

  const PesaLoader({
    super.key,
    this.size = 72,
    this.color,
    this.reduceMotion,
  });

  @override
  State<PesaLoader> createState() => _PesaLoaderState();
}

class _PesaLoaderState extends State<PesaLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// Whether the reduced-motion decision has already been applied. The
  /// decision needs a BuildContext (MediaQuery), so it is deferred from
  /// initState to didChangeDependencies.
  bool _motionApplied = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MotionTokens.durationSplashLoaderMorph,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionApplied) return;
    _motionApplied = true;
    final reduceMotion =
        widget.reduceMotion ?? MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0;
    } else {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PesaLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion != oldWidget.reduceMotion) {
      final reduceMotion =
          widget.reduceMotion ?? MediaQuery.of(context).disableAnimations;
      if (reduceMotion) {
        _controller.stop();
        _controller.value = 0;
      } else {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor = widget.color ?? Theme.of(context).colorScheme.primary;
    final strokeWidth = widget.size * LaunchTokens.markStroke / 72;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: ExcludeSemantics(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _PesaLoaderPainter(
              progress: _controller,
              color: effectiveColor,
              edge: widget.size,
              strokeWidth: strokeWidth,
            ),
          ),
        ),
      ),
    );
  }
}

class _PesaLoaderPainter extends CustomPainter {
  _PesaLoaderPainter({
    required this.progress,
    required this.color,
    required this.edge,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double edge;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final center = size.center(Offset.zero);
    final baseRadius = edge * LaunchTokens.ringRadiusFactor;
    final rotation = t * math.pi / 2;

    final path = Path();
    for (var i = 0; i < PesaLoaderShapes.sampleCount; i++) {
      final theta = 2 * math.pi * i / PesaLoaderShapes.sampleCount;
      final radius = baseRadius * PesaLoaderShapes.morphRadius(t, theta);
      final angle = theta + rotation;
      final point =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PesaLoaderPainter old) =>
      old.color != color || old.edge != edge || old.strokeWidth != strokeWidth;
}
