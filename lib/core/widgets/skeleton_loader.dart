import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/spacing.dart';

class SkeletonCard extends StatelessWidget {
  final double height;
  final double width;
  final double borderRadius;

  const SkeletonCard({
    super.key,
    this.height = 100,
    this.width = double.infinity,
    this.borderRadius = AppTheme.radiusCard,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: _ShimmerEffect(child: _buildContent()),
    );
  }

  Widget _buildContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        final barHeight = (constraints.maxHeight - 16) / 6.5;
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpacing16,
            vertical: kSpacing8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _pulseBar(width: 120, height: barHeight * 1.5, theme: theme),
              SizedBox(height: barHeight),
              _pulseBar(
                width: double.infinity,
                height: barHeight,
                theme: theme,
              ),
              SizedBox(height: barHeight),
              _pulseBar(width: 180, height: barHeight, theme: theme),
            ],
          ),
        );
      },
    );
  }

  Widget _pulseBar({
    double width = 80,
    double height = 12,
    required ThemeData theme,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppTheme.radiusTiny),
      ),
    );
  }
}

/// A placeholder that mirrors a transaction row instead of being a generic
/// card: 38px category mark, two lines of copy, amount + time on the right.
/// A skeleton whose silhouette matches the real row avoids the layout jump
/// when the data arrives.
class SkeletonTransactionRow extends StatelessWidget {
  const SkeletonTransactionRow({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bar = theme.colorScheme.onSurface.withValues(alpha: 0.10);
    Widget pulse({required double width, required double height}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bar,
        borderRadius: BorderRadius.circular(AppTheme.radiusTiny),
      ),
    );

    return _ShimmerEffect(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing16,
          vertical: kSpacing12,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bar,
                borderRadius: BorderRadius.circular(
                  AppTheme.squircleRadius(38),
                ),
              ),
            ),
            const SizedBox(width: kSpacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  pulse(width: 140, height: 12),
                  const SizedBox(height: kSpacing6),
                  pulse(width: 90, height: 10),
                ],
              ),
            ),
            const SizedBox(width: kSpacing12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                pulse(width: 72, height: 12),
                const SizedBox(height: kSpacing6),
                pulse(width: 32, height: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SkeletonRing extends StatelessWidget {
  final double size;

  const SkeletonRing({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _ShimmerEffect(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.squircleRadius(size)),
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _ShimmerEffect extends StatefulWidget {
  final Widget child;
  const _ShimmerEffect({required this.child});

  @override
  State<_ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<_ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _animation = Tween<double>(begin: -1, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.isReducedMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shimmerColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.30);
    return AnimatedBuilder(
      animation: _animation,
      builder: (_, child) {
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Colors.transparent, shimmerColor, Colors.transparent],
            stops: [
              _animation.value - 0.3,
              _animation.value,
              _animation.value + 0.3,
            ],
          ).createShader(bounds),
          blendMode: BlendMode.srcATop,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Wraps content and ensures skeleton loading is shown
/// for at least [minimumDuration] to prevent flicker.
class SkeletonLoader extends StatefulWidget {
  final bool isLoading;
  final Widget skeleton;
  final Widget child;
  final Duration minimumDuration;

  const SkeletonLoader({
    super.key,
    required this.isLoading,
    required this.skeleton,
    required this.child,
    this.minimumDuration = MotionTokens.durationNormal,
  });

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader> {
  bool _showSkeleton = true;

  @override
  void didUpdateWidget(SkeletonLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading) {
      _showSkeleton = true;
    } else if (!widget.isLoading && oldWidget.isLoading && _showSkeleton) {
      Future.delayed(widget.minimumDuration, () {
        if (mounted && !widget.isLoading) {
          setState(() => _showSkeleton = false);
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _showSkeleton = widget.isLoading;
  }

  @override
  Widget build(BuildContext context) {
    return _showSkeleton ? widget.skeleton : widget.child;
  }
}
