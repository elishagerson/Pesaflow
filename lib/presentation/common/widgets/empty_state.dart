import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final double iconSize;
  final Widget? illustration;
  final double? badgeSize;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.iconSize = 64,
    this.illustration,
    this.badgeSize,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = context.isCompactView;
    final effectiveBadgeSize = badgeSize ?? (isCompact ? 64.0 : 76.0);
    final effectiveIconSize = iconSize > 36
        ? (isCompact ? 28.0 : 32.0)
        : iconSize;

    final resolvedIllustration =
        illustration ??
        Semantics(
          excludeSemantics: true,
          child: Container(
            width: effectiveBadgeSize,
            height: effectiveBadgeSize,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh.withValues(
                alpha: 0.7,
              ),
              borderRadius: BorderRadius.circular(
                AppTheme.squircleRadius(effectiveBadgeSize),
              ),
              border: Border.all(
                color: context.appColors.hairlineStrong,
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.05),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              child: Icon(
                icon,
                size: effectiveIconSize,
                color: theme.colorScheme.primary.withValues(alpha: 0.85),
              ),
            ),
          ),
        );

    final resolvedAction =
        action ??
        (actionLabel != null && onAction != null
            ? TactileSpringContainer(
                onTap: onAction,
                semanticLabel: actionLabel,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpacing18,
                    vertical: kSpacing10,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.22,
                        ),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (actionIcon != null) ...[
                        Icon(
                          actionIcon,
                          size: 15,
                          color: theme.colorScheme.onPrimary,
                        ),
                        const SizedBox(width: kSpacing8),
                      ],
                      Text(
                        actionLabel!,
                        style: context.ts(
                          13,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null);

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? kSpacing20 : kSpacing32,
          vertical: kSpacing32,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              resolvedIllustration,
              SizedBox(height: isCompact ? kSpacing16 : kSpacing20),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.ts(
                    17,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                    letterSpacing: -0.3,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (subtitle != null) ...[
                SizedBox(height: isCompact ? kSpacing6 : kSpacing8),
                Text(
                  subtitle!,
                  style: context
                      .ts(13, color: theme.colorScheme.onSurfaceVariant)
                      .copyWith(height: 1.45),
                  textAlign: TextAlign.center,
                ),
              ],
              if (resolvedAction != null) ...[
                SizedBox(height: isCompact ? kSpacing18 : kSpacing24),
                resolvedAction,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          padding ??
          EdgeInsets.symmetric(
            horizontal: context.spacing,
            vertical: kSpacing8,
          ),
      child: Row(
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: context.ts(
                16,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const Spacer(),
          if (actionLabel != null && onAction != null)
            Semantics(
              button: true,
              child: TactileSpringContainer(
                onTap: onAction,
                child: Padding(
                  padding: const EdgeInsets.all(kSpacing8),
                  child: Text(
                    actionLabel!,
                    style: context.ts(
                      13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
