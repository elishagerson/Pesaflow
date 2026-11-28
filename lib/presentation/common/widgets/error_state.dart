import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/presentation/common/widgets/glass_card.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';

class ErrorState extends StatefulWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;
  final bool hapticOnMount;

  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.hapticOnMount = true,
  });

  @override
  State<ErrorState> createState() => _ErrorStateState();
}

class _ErrorStateState extends State<ErrorState> {
  @override
  void initState() {
    super.initState();
    if (widget.hapticOnMount) {
      PesaHaptics.error();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kSpacing24),
        child: GlassCard(
          padding: const EdgeInsets.all(kSpacing24),
          borderRadius: AppTheme.radiusCard,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(kSpacing16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(
                    AppTheme.squircleRadius(72),
                  ),
                ),
                child: Icon(
                  PesaFlowIcons.error,
                  size: 40,
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: kSpacing20),
              Text(
                widget.title,
                style: context.ts(16, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: kSpacing8),
              Text(
                widget.message,
                style: context.ts(
                  15,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: kSpacing20),
                TactileSpringContainer(
                  onTap: widget.onRetry,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kSpacing24,
                      vertical: kSpacing12,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      context.l10n.retry,
                      style: context.ts(
                        14,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
