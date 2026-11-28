import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/spacing.dart';

/// Descriptor for a single segment inside [PesaSegmentedControl].
class PesaSegment<T> {
  final T value;
  final String label;
  final int? badgeCount;
  final Color? activeColor;

  const PesaSegment({
    required this.value,
    required this.label,
    this.badgeCount,
    this.activeColor,
  });
}

/// Shared iOS-inspired sliding pill segmented control with high-contrast
/// active state in both light and dark modes.
class PesaSegmentedControl<T> extends StatelessWidget {
  final List<PesaSegment<T>> segments;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final double height;
  final EdgeInsetsGeometry? margin;

  const PesaSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedValue,
    required this.onChanged,
    this.height = 44,
    this.margin,
  });

  /// Canonical active-pill decoration shared with [TabBar] indicators so every
  /// switcher in the app shares the exact same light/dark elevation & contrast.
  static BoxDecoration activePillDecoration(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pillColor = isDark
        ? Color.lerp(
            theme.colorScheme.surfaceContainerHighest,
            theme.colorScheme.onSurface,
            0.08,
          )!
        : theme.colorScheme.surface;

    return BoxDecoration(
      color: pillColor,
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      border: Border.all(
        color: isDark
            ? theme.colorScheme.onSurface.withValues(alpha: 0.14)
            : context.appColors.hairline,
        width: 0.9,
      ),
      boxShadow: [
        BoxShadow(
          color: isDark
              ? context.appColors.shadowMedium
              : context.appColors.shadowSubtle,
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// Canonical track decoration for segmented switchers.
  static BoxDecoration trackDecoration(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return BoxDecoration(
      color: theme.colorScheme.onSurface.withValues(alpha: isDark ? 0.07 : 0.05),
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      border: Border.all(
        color: context.appColors.hairline,
        width: 0.8,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final selectedIndex = segments
        .indexWhere((s) => s.value == selectedValue)
        .clamp(0, segments.length - 1);
    final activeSegment = segments[selectedIndex];
    final reducedMotion = context.isReducedMotion;

    return Container(
      height: height,
      margin: margin,
      padding: const EdgeInsets.all(kSpacing4),
      decoration: trackDecoration(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / segments.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: reducedMotion
                    ? Duration.zero
                    : MotionTokens.durationNormal,
                curve: MotionTokens.curveStandard,
                left: selectedIndex * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: AnimatedContainer(
                  duration: reducedMotion
                      ? Duration.zero
                      : MotionTokens.durationMicro,
                  decoration: activePillDecoration(context),
                ),
              ),
              Row(
                children: segments.map((segment) {
                  final isActive = segment.value == activeSegment.value;
                  final activeTextColor =
                      segment.activeColor ?? onSurface;
                  final count = segment.badgeCount ?? 0;

                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (!isActive) {
                          PesaHaptics.selection();
                          onChanged(segment.value);
                        }
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: kSpacing8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: AnimatedDefaultTextStyle(
                                  duration: MotionTokens.durationMicro,
                                  style: context.ts(
                                    13,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isActive
                                        ? activeTextColor
                                        : onSurface.withValues(alpha: 0.55),
                                  ),
                                  child: Text(
                                    segment.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              if (count > 0) ...[
                                const SizedBox(width: kSpacing4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: kSpacing6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? onSurface.withValues(alpha: 0.14)
                                        : onSurface.withValues(alpha: 0.07),
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusPill,
                                    ),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: context.ts(
                                      10,
                                      fontWeight: FontWeight.w700,
                                      tabular: true,
                                      color: isActive
                                          ? onSurface
                                          : onSurface.withValues(alpha: 0.55),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}
