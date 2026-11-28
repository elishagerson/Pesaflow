import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/widgets/skeleton_loader.dart';

class ShimmerCard extends StatelessWidget {
  final double height;
  final double width;
  final double borderRadius;
  final List<double> barHeights;
  final List<double> barWidths;
  final Widget? leading;
  final Widget? trailing;

  const ShimmerCard({
    super.key,
    this.height = 100,
    this.width = double.infinity,
    this.borderRadius = AppTheme.radiusCard,
    this.barHeights = const [14, 10, 10],
    this.barWidths = const [120, double.infinity, 180],
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = theme.colorScheme.surfaceContainerHigh.withValues(
      alpha: 0.55,
    );

    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: ShimmerEffect(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpacing16,
            vertical: kSpacing8,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: kSpacing12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(barHeights.length, (i) {
                    final widths = barWidths;
                    final w = i < widths.length ? widths[i] : double.infinity;
                    final h = i < barHeights.length ? barHeights[i] : 10.0;
                    return Padding(
                      padding: EdgeInsets.only(top: i > 0 ? h * 0.6 : 0),
                      child: _pulseBar(context, width: w, height: h),
                    );
                  }),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: kSpacing12),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pulseBar(
    BuildContext context, {
    double width = 80,
    double height = 12,
  }) {
    final theme = Theme.of(context);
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

class ShimmerCircle extends StatelessWidget {
  final double size;
  const ShimmerCircle({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ShimmerEffect(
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
