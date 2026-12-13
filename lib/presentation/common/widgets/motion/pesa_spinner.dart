import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';

/// A small, rotating-ring spinner for button, field, and key waits.
///
/// Draws a faint track ring with a solid sweeping arc on top, rotating
/// continuously. At the default 20px box the stroke is ~2px, matching the
/// existing `CircularProgressIndicator(strokeWidth: 2)` sites it replaces.
///
/// Purely decorative — callers wrap it in [Semantics] when an announceable
/// label is needed (full-surface waits), or leave it decorative when the
/// surrounding button/field label carries the meaning (control waits).
///
/// Follows [MediaQuery.disableAnimations] by default; pass `reduceMotion:`
/// to override.
class PesaSpinner extends StatefulWidget {
  /// Edge length of the spinner's box, in logical pixels.
  final double size;

  /// Arc color. Defaults to [ThemeData.colorScheme.primary].
  final Color? color;

  /// Arc stroke width. Defaults to `size / 10` (~2px at 20px).
  final double? strokeWidth;

  /// When true, freezes the arc mid-rotate. When null (default), follows
  /// [MediaQuery.disableAnimations].
  final bool? reduceMotion;

  const PesaSpinner({
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth,
    this.reduceMotion,
  });

  @override
  State<PesaSpinner> createState() => _PesaSpinnerState();
}

class _PesaSpinnerState extends State<PesaSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionApplied = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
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
  void didUpdateWidget(covariant PesaSpinner oldWidget) {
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
    final strokeWidth = widget.strokeWidth ?? (widget.size / 10);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: _controller.value * 2 * math.pi,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _PesaSpinnerPainter(
              color: effectiveColor,
              strokeWidth: strokeWidth,
            ),
          ),
        ),
      ),
    );
  }
}

class _PesaSpinnerPainter extends CustomPainter {
  const _PesaSpinnerPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;

    // Faint track ring.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = color.withValues(alpha: 0.18),
    );

    // Solid sweeping arc (~240°, starts at top).
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      (240 * math.pi) / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _PesaSpinnerPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
