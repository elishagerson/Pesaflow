import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/presentation/common/widgets/motion/haptic_pattern.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:go_router/go_router.dart';

class FloatingTopBar extends StatelessWidget {
  final String? title;
  final bool canPop;
  final List<Widget>? actions;
  final bool forceWhite;
  final Color? customColor;
  final EdgeInsetsGeometry? padding;

  const FloatingTopBar({
    super.key,
    this.title,
    this.canPop = true,
    this.actions,
    this.forceWhite = false,
    this.customColor,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final showPop = canPop && Navigator.of(context).canPop();
    final theme = Theme.of(context);
    final effectiveColor = forceWhite
        ? Colors.white
        : customColor ?? theme.colorScheme.onSurface;

    return Padding(
      padding:
          padding ??
          const EdgeInsets.fromLTRB(
            kSpacing20,
            kSpacing16,
            kSpacing20,
            kSpacing16,
          ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (showPop) ...[
                  TopBarIconButton(
                    icon: PesaFlowIcons.back,
                    color: effectiveColor,
                    semanticLabel: context.l10n.back,
                    onTap: () => context.pop(),
                  ),
                  if (title != null) const SizedBox(width: kSpacing12),
                ],
                if (title != null)
                  Expanded(
                    child: Text(
                      title!,
                      style: context.ts(
                        34,
                        fontWeight: FontWeight.w800,
                        color: effectiveColor,
                        letterSpacing: -0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          if (actions != null) Row(children: actions!),
        ],
      ),
    );
  }
}

/// Standardized squircle icon button for screen headers ([FloatingTopBar] and
/// [IosLargeTitleHeader] actions). Enforces a 40x40 visual container inside a
/// 44pt minimum tap target.
class TopBarIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final String? semanticLabel;

  const TopBarIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.appColors.onBgColor;

    return TactileSpringContainer(
      haptic: HapticType.soft,
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: effectiveColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppTheme.squircleRadius(40)),
        ),
        child: Icon(icon, color: effectiveColor, size: 20),
      ),
    );
  }
}
