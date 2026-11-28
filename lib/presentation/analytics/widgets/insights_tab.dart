import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/presentation/analytics/widgets/insights_carousel.dart';
import 'package:pesaflow/presentation/budgets/widgets/savings_goal_detail_sheet.dart';
import 'package:pesaflow/presentation/budgets/widgets/savings_goal_form_sheet.dart';
import 'package:pesaflow/presentation/common/ios/ios_tab_bar.dart';
import 'package:pesaflow/presentation/common/widgets/empty_state.dart';
import 'package:pesaflow/presentation/common/widgets/error_state.dart';
import 'package:pesaflow/presentation/common/widgets/pesa_surface.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/common/widgets/staggered_animation.dart';
import 'package:pesaflow/presentation/common/widgets/glass_card.dart';
import 'package:pesaflow/presentation/common/widgets/motion/shimmer_card.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';

import 'package:pesaflow/domain/analytics/insight_generator.dart';

class InsightsTab extends ConsumerWidget {
  const InsightsTab({super.key});

  IconData _getInsightIcon(String iconName) {
    switch (iconName) {
      case 'trending_up':
        return PesaFlowIcons.income;
      case 'trending_down':
        return PesaFlowIcons.expense;
      case 'savings':
        return PesaFlowIcons.savings;
      case 'arrow_upward':
        return PesaFlowIcons.arrowUp;
      case 'arrow_downward':
        return PesaFlowIcons.arrowDown;
      case 'account_balance_wallet':
        return PesaFlowIcons.wallet;
      case 'category':
        return PesaFlowIcons.category;
      default:
        return PesaFlowIcons.lightbulb;
    }
  }

  Color _getSeverityColor(BuildContext context, InsightSeverity severity) {
    switch (severity) {
      case InsightSeverity.positive:
        return context.appColors.incomeColor;
      case InsightSeverity.warning:
        return context.appColors.transferColor;
      case InsightSeverity.critical:
        return context.appColors.expenseColor;
      case InsightSeverity.neutral:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final insightsAsync = ref.watch(insightsProvider);
    final totalsAsync = ref.watch(monthlyTotalsProvider);

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      backgroundColor: theme.colorScheme.surface,
      onRefresh: () async {
        PesaHaptics.light();
        ref.invalidate(insightsProvider);
        ref.invalidate(savingsGoalsStreamProvider);
        ref.invalidate(monthlyTotalsProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          kSpacing16,
          kSpacing16,
          kSpacing16,
          IosTabBar.navBarHeight + kSpacing32,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'INSIGHTS',
              style: context.ts(
                11,
                color: context.appColors.textMedium,
                letterSpacing: 1.2,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: kSpacing12),
            const InsightsCarousel(),
            const SizedBox(height: kSpacing24),

            // Savings Goal Bento Box
            ref
                .watch(savingsGoalsStreamProvider)
                .when(
                  data: (goals) {
                    if (goals.isNotEmpty) {
                      return SizedBox(
                        height: 125,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const ClampingScrollPhysics(),
                          itemCount: goals.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: kSpacing12),
                          itemBuilder: (context, index) {
                            final goal = goals[index];
                            final goalColor = hexToColor(goal.color);
                            final goalPct = goal.targetAmount > 0
                                ? (goal.currentAmount / goal.targetAmount)
                                      .clamp(0.0, 1.0)
                                : 0.0;
                            final percentInt = (goalPct * 100).round();

                            return StaggeredFadeSlide(
                              index: index,
                              child: GestureDetector(
                                onTap: () {
                                  PesaHaptics.light();
                                  showSpringSheet(
                                    context,
                                    isScrollControlled: true,
                                    builder: (context) =>
                                        SavingsGoalDetailSheet(goal: goal),
                                  );
                                },
                                child: SizedBox(
                                  width: 250,
                                  child: PesaSurface.bleed(
                                    fill:
                                        theme.colorScheme.surfaceContainerHigh,
                                    radius: AppTheme.radiusCard,
                                    padding: const EdgeInsets.all(kSpacing16),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          height: 56,
                                          width: 56,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Semantics(
                                                label:
                                                    '${(goalPct * 100).round()}% of savings goal reached',
                                                child: PieChart(
                                                  PieChartData(
                                                    startDegreeOffset: -90,
                                                    sectionsSpace: 0,
                                                    centerSpaceRadius: 20,
                                                    sections: [
                                                      PieChartSectionData(
                                                        value: goalPct * 100,
                                                        color: goalColor,
                                                        radius: 4,
                                                        showTitle: false,
                                                      ),
                                                      PieChartSectionData(
                                                        value:
                                                            (1.0 - goalPct) *
                                                            100,
                                                        color: goalColor
                                                            .withValues(
                                                              alpha: 0.12,
                                                            ),
                                                        radius: 4,
                                                        showTitle: false,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              Icon(
                                                goal.icon == 'savings'
                                                    ? PesaFlowIcons.savings
                                                    : goal.icon == 'laptop'
                                                    ? PesaFlowIcons.laptop
                                                    : goal.icon == 'flight'
                                                    ? PesaFlowIcons.flight
                                                    : goal.icon == 'home'
                                                    ? PesaFlowIcons.home
                                                    : goal.icon == 'car'
                                                    ? PesaFlowIcons.car
                                                    : goal.icon == 'school'
                                                    ? PesaFlowIcons.school
                                                    : goal.icon == 'heart'
                                                    ? PesaFlowIcons.heart
                                                    : PesaFlowIcons.savings,
                                                color: goalColor,
                                                size: 18,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: kSpacing16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                goal.name,
                                                style: context.ts(
                                                  13,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: kSpacing4),
                                              Text(
                                                '$percentInt% Completed',
                                                style: context.ts(
                                                  12,
                                                  fontWeight: FontWeight.bold,
                                                  color: goalColor,
                                                ),
                                              ),
                                              const SizedBox(height: kSpacing2),
                                              Text(
                                                'Saved ${CurrencyFormatter.formatCents(goal.currentAmount)}',
                                                style: Theme.of(context)
                                                    .extension<
                                                      AppTypographyTheme
                                                    >()!
                                                    .labelMicro
                                                    .copyWith(
                                                      color: context
                                                          .appColors
                                                          .textLow,
                                                    ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    } else {
                      final totals = totalsAsync.value ?? {};
                      final income = totals['income'] ?? 0;
                      final expense = totals['expense'] ?? 0;
                      final netSavings = income - expense;

                      return PesaSurface.bleed(
                        fill: theme.colorScheme.onSurface.withValues(
                          alpha: 0.03,
                        ),
                        radius: AppTheme.radiusCard,
                        padding: const EdgeInsets.all(kSpacing20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(kSpacing8),
                                  decoration: BoxDecoration(
                                    color: context.appColors.transferColor
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.squircleRadius(36),
                                    ),
                                  ),
                                  child: Icon(
                                    PesaFlowIcons.savings,
                                    color: context.appColors.transferColor,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: kSpacing12),
                                Expanded(
                                  child: Text(
                                    'SET A SAVINGS GOAL',
                                    style: context.ts(
                                      11,
                                      color: context.appColors.textMedium,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: kSpacing14),
                            Text(
                              netSavings > 0
                                  ? 'You\'ve saved ${CurrencyFormatter.formatCents(netSavings)} this month! Let\'s build a target habit.'
                                  : 'You\'re spending more than you\'re earning (${CurrencyFormatter.formatCents(-netSavings)} deficit). Let\'s review your budget.',
                              style: context.ts(
                                12,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.78,
                                ),
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: kSpacing16),
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  PesaHaptics.light();
                                  showSpringSheet(
                                    context,
                                    isScrollControlled: true,
                                    builder: (context) =>
                                        const SavingsGoalFormSheet(),
                                  );
                                },
                                icon: Icon(PesaFlowIcons.add, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Set Monthly Savings Goal',
                                    style: context.ts(
                                      13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                  loading: () => const SizedBox(
                    height: 100,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  error: (_, _) => const SizedBox(),
                ),
            const SizedBox(height: kSpacing24),

            // Detailed Insights List
            insightsAsync.when(
              data: (insights) {
                if (insights.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: kSpacing24),
                    child: EmptyState(
                      icon: PesaFlowIcons.lightbulb,
                      title: 'No Insights Yet',
                      subtitle:
                          'Insights will appear after you have transactions recorded.',
                    ),
                  );
                }
                return Column(
                  children: List.generate(insights.length, (index) {
                    final insight = insights[index];
                    final color = _getSeverityColor(context, insight.severity);

                    return StaggeredFadeSlide(
                      index: index,
                      child: GlassCard(
                        margin: const EdgeInsets.only(bottom: kSpacing14),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                width: 5,
                                decoration: BoxDecoration(
                                  color: color,
                                  boxShadow: [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.4),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(kSpacing18),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(
                                          kSpacing10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(
                                            AppTheme.squircleRadius(40),
                                          ),
                                        ),
                                        child: Icon(
                                          _getInsightIcon(insight.icon),
                                          color: color,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: kSpacing14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              insight.title,
                                              style: context.ts(
                                                14,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            const SizedBox(height: kSpacing6),
                                            Text(
                                              insight.message,
                                              style: context.ts(
                                                12,
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant
                                                    .withValues(alpha: 0.85),
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
              loading: () => const ShimmerCard(),
              error: (e, _) => ErrorState(
                title: 'Failed to load analytics',
                message: e.toString(),
                onRetry: () {
                  ref.invalidate(insightsProvider);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
