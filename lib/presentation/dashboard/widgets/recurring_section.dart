import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/frequency_helpers.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/presentation/common/widgets/glass_card.dart';
import 'package:pesaflow/presentation/common/widgets/amount_text.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/presentation/recurring/widgets/recurring_flow_actions_sheet.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';

class _CycleChip extends StatelessWidget {
  final String text;

  const _CycleChip({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpacing8,
        vertical: kSpacing4,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Text(
        text,
        style: context.ts(
          11,
          fontWeight: FontWeight.w700,
          color: context.appColors.textMedium,
        ),
      ),
    );
  }
}

class RecurringSection extends ConsumerWidget {
  const RecurringSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recsAsync = ref.watch(recurringTransactionsStreamProvider);
    final dueAsync = ref.watch(dueRecurringTransactionsProvider);
    final totals = ref.watch(recurringTotalsProvider);
    final upcoming = ref.watch(upcomingRecurringExpensesProvider);

    return recsAsync.when(
      data: (recs) {
        final expenses = recs.where((r) => r.type == 'expense').toList();
        if (expenses.isEmpty) {
          return TactileSpringContainer(
            onTap: () => context.push('/recurring'),
            child: GlassCard(
              borderRadius: AppTheme.radiusCard,
              elevation: CardElevation.low,
              padding: const EdgeInsets.all(kSpacing20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(kSpacing12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(
                        AppTheme.squircleRadius(48),
                      ),
                    ),
                    child: Icon(
                      PesaFlowIcons.subscriptions,
                      color: theme.colorScheme.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: kSpacing16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Track recurring expenses',
                          style: context.ts(
                            16,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: kSpacing4),
                        Text(
                          'Log recurring payments like streaming, utility bills, or memberships to get ahead of renewals.',
                          style: context.ts(
                            13,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final due = dueAsync.asData?.value ?? [];
        final active = expenses.where((s) => s.status == 'active').toList();
        final categories =
            ref.read(categoriesFutureProvider).asData?.value ?? [];
        final accounts = ref.watch(accountsStreamProvider).asData?.value ?? [];
        final accountNames = {for (final a in accounts) a.id: a.name};

        Color? catColor(String? catId) {
          if (catId == null) return null;
          final cat = categories.where((c) => c.id == catId).firstOrNull;
          return cat != null ? hexToColor(cat.color) : null;
        }

        final upcomingIds = upcoming.map((s) => s.id).toSet();
        final remaining = active
            .where((s) => !upcomingIds.contains(s.id))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (totals.monthly > 0)
              GlassCard(
                borderRadius: AppTheme.radiusCard,
                elevation: CardElevation.medium,
                padding: const EdgeInsets.all(kSpacing16),
                margin: const EdgeInsets.only(bottom: kSpacing12),
                child: Column(
                  children: [
                    Text(
                      '${CurrencyFormatter.formatCents(totals.monthly)}/mo',
                      style: context.ts(
                        24,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: kSpacing8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CycleChip(text: '${_fmtShort(totals.daily)}/day'),
                        const SizedBox(width: kSpacing8),
                        _CycleChip(text: '${_fmtShort(totals.weekly)}/wk'),
                        const SizedBox(width: kSpacing8),
                        _CycleChip(text: '${_fmtShort(totals.yearly)}/yr'),
                      ],
                    ),
                  ],
                ),
              ),

            if (upcoming.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: kSpacing8),
                child: Row(
                  children: [
                    Icon(
                      PesaFlowIcons.calendar,
                      size: 14,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: kSpacing6),
                    Text(
                      'UPCOMING RENEWALS',
                      style: context.ts(
                        11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...upcoming
                  .take(3)
                  .map(
                    (sub) => Padding(
                      padding: const EdgeInsets.only(bottom: kSpacing6),
                      child: TactileSpringContainer(
                        onTap: () => context.push('/recurring/${sub.id}/edit'),
                        onLongPress: () => showRecurringFlowActionsSheet(
                          context: context,
                          ref: ref,
                          recurring: sub,
                          accountName: accountNames[sub.accountId] ?? 'Unknown',
                          isDue: due.any((d) => d.id == sub.id),
                        ),
                        child: GlassCard(
                          borderRadius: AppTheme.radiusCard,
                          elevation: CardElevation.low,
                          padding: const EdgeInsets.symmetric(
                            horizontal: kSpacing14,
                            vertical: kSpacing10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: due.any((d) => d.id == sub.id)
                                      ? context.appColors.transferColor
                                      : (catColor(sub.categoryId) ??
                                            context.appColors.incomeColor),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.squircleRadius(6),
                                  ),
                                ),
                              ),
                              const SizedBox(width: kSpacing10),
                              Expanded(
                                child: Text(
                                  sub.description ?? 'Recurring Expense',
                                  style: context.ts(
                                    13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                _formatDate(sub.nextDate),
                                style: context.ts(
                                  10,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: kSpacing8),
                              AmountText(
                                amountInCents: sub.amount,
                                type: AmountType.expense,
                                style: context.ts(
                                  13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: kSpacing4),
            ],

            ...remaining
                .take(3)
                .map(
                  (sub) => Padding(
                    padding: const EdgeInsets.only(bottom: kSpacing8),
                    child: TactileSpringContainer(
                      onTap: () => context.push('/recurring/${sub.id}/edit'),
                      onLongPress: () => showRecurringFlowActionsSheet(
                        context: context,
                        ref: ref,
                        recurring: sub,
                        accountName: accountNames[sub.accountId] ?? 'Unknown',
                        isDue: due.any((d) => d.id == sub.id),
                      ),
                      child: GlassCard(
                        borderRadius: AppTheme.radiusCard,
                        elevation: CardElevation.low,
                        padding: const EdgeInsets.symmetric(
                          horizontal: kSpacing14,
                          vertical: kSpacing12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(kSpacing8),
                              decoration: BoxDecoration(
                                color: desaturateColor(
                                  catColor(sub.categoryId) ??
                                      context.appColors.incomeColor,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.squircleRadius(30),
                                ),
                              ),
                              child: Icon(
                                PesaFlowIcons.subscriptions,
                                size: 14,
                                color:
                                    catColor(sub.categoryId) ??
                                    context.appColors.incomeColor,
                              ),
                            ),
                            const SizedBox(width: kSpacing12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (catColor(sub.categoryId) != null) ...[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: catColor(sub.categoryId),
                                            borderRadius: BorderRadius.circular(
                                              AppTheme.squircleRadius(6),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: kSpacing6),
                                      ],
                                      Expanded(
                                        child: Text(
                                          sub.description ??
                                              'Recurring Expense',
                                          style: context.ts(
                                            13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: kSpacing2),
                                  Text(
                                    frequencyLabel(
                                      sub.frequency,
                                      sub.intervalValue,
                                    ),
                                    style: context.ts(
                                      10,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AmountText(
                              amountInCents: sub.amount,
                              type: AmountType.expense,
                              useMonospace: true,
                              style: context.ts(
                                13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

String _formatDate(DateTime dt) {
  return '${dt.day}/${dt.month}';
}

String _fmtShort(int cents) {
  if (cents <= 0) return '0';
  final raw = CurrencyFormatter.formatCents(cents);
  return raw.startsWith('Tsh ') ? raw.substring(4) : raw;
}
