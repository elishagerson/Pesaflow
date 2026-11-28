import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/presentation/common/widgets/pesa_segmented_control.dart';
import 'package:pesaflow/core/utils/scroll_helpers.dart';
import 'package:pesaflow/presentation/common/widgets/pesa_surface.dart';
import 'package:pesaflow/core/utils/spacing.dart';

import 'package:pesaflow/presentation/common/widgets/amount_text.dart';
import 'package:pesaflow/presentation/common/widgets/staggered_animation.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/presentation/common/widgets/empty_state.dart';
import 'package:pesaflow/presentation/common/widgets/error_state.dart';
import 'package:pesaflow/presentation/common/widgets/motion/shimmer_card.dart';

import 'package:pesaflow/presentation/budgets/widgets/savings_goal_detail_sheet.dart';
import 'package:pesaflow/presentation/budgets/widgets/savings_goal_form_sheet.dart';
import 'package:pesaflow/presentation/common/ios/ios_tab_bar.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/repositories/analytics_repository.dart';

import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/dashboard/widgets/spending_heatmap_card.dart';
import 'package:pesaflow/presentation/dashboard/widgets/monthly_overview_section.dart';
import 'package:pesaflow/presentation/analytics/widgets/insights_tab.dart';
import 'package:pesaflow/presentation/analytics/widgets/insights_carousel.dart';
import 'package:pesaflow/presentation/analytics/widgets/weekly_digest_section.dart';
import 'package:pesaflow/presentation/common/widgets/ios_large_title_header.dart';

enum TrendRange { days, weeks, months }

class TrendDataPoint {
  final String label;
  final double income;
  final double expense;

  TrendDataPoint({
    required this.label,
    required this.income,
    required this.expense,
  });
}

class TrendRangeNotifier extends Notifier<TrendRange> {
  @override
  TrendRange build() => TrendRange.days;

  void select(TrendRange range) => state = range;
}

final trendRangeProvider = NotifierProvider<TrendRangeNotifier, TrendRange>(() {
  return TrendRangeNotifier();
});

final trendPointsProvider = FutureProvider<List<TrendDataPoint>>((ref) async {
  final range = ref.watch(trendRangeProvider);
  final analyticsRepo = ref.watch(analyticsRepositoryProvider);
  final now = DateTime.now();

  switch (range) {
    case TrendRange.days:
      final daysCount = 14;
      final startDate = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: daysCount - 1));
      final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

      final snapshots = await analyticsRepo.getDailySnapshots(
        startDate,
        endDate,
      );
      final Map<String, DailySnapshot> snapshotMap = {
        for (final s in snapshots) s.date: s,
      };

      final List<TrendDataPoint> points = [];
      for (int i = 0; i < daysCount; i++) {
        final date = startDate.add(Duration(days: i));
        final dateStr =
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        final snapshot = snapshotMap[dateStr];

        final label = DateFormat('dd/MM').format(date);
        points.add(
          TrendDataPoint(
            label: label,
            income: (snapshot?.totalIncome ?? 0) / 100.0,
            expense: (snapshot?.totalExpense ?? 0) / 100.0,
          ),
        );
      }
      return points;

    case TrendRange.weeks:
      final weeksCount = 8;
      final totalDays = weeksCount * 7;
      final startDate = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: totalDays - 1));
      final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

      final snapshots = await analyticsRepo.getDailySnapshots(
        startDate,
        endDate,
      );

      final List<TrendDataPoint> points = [];
      for (int w = 0; w < weeksCount; w++) {
        final weekStart = startDate.add(Duration(days: w * 7));
        final weekEnd = weekStart.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );

        double weekIncome = 0;
        double weekExpense = 0;

        for (final s in snapshots) {
          final sDate = DateTime.parse(s.date);
          if (sDate.isAfter(weekStart.subtract(const Duration(seconds: 1))) &&
              sDate.isBefore(weekEnd.add(const Duration(seconds: 1)))) {
            weekIncome += s.totalIncome / 100.0;
            weekExpense += s.totalExpense / 100.0;
          }
        }

        final label = 'W${w + 1}\n(${DateFormat('d/M').format(weekStart)})';
        points.add(
          TrendDataPoint(
            label: label,
            income: weekIncome,
            expense: weekExpense,
          ),
        );
      }
      return points;

    case TrendRange.months:
      final snapshots = await analyticsRepo.getMonthlySnapshots(6);
      final reversed = snapshots.reversed.toList();

      final monthLabels = {
        '01': 'Jan',
        '02': 'Feb',
        '03': 'Mar',
        '04': 'Apr',
        '05': 'May',
        '06': 'Jun',
        '07': 'Jul',
        '08': 'Aug',
        '09': 'Sep',
        '10': 'Oct',
        '11': 'Nov',
        '12': 'Dec',
      };

      return reversed.map((s) {
        final ym = s.yearMonth;
        final monthNum = ym.substring(5);
        final label = monthLabels[monthNum] ?? monthNum;
        return TrendDataPoint(
          label: label,
          income: s.totalIncome / 100.0,
          expense: s.totalExpense / 100.0,
        );
      }).toList();
  }
});

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    _scrollController.scrollToTop(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(scrollToTopProvider, (_, _) => _scrollToTop());
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IosLargeTitleHeader(
                title: 'Analytics',
                scrollController: _scrollController,
              ),
              // iOS-style sliding capsule control
              Container(
                height: 44,
                margin: const EdgeInsets.fromLTRB(
                  kSpacing16,
                  kSpacing10,
                  kSpacing16,
                  kSpacing6,
                ),
                padding: const EdgeInsets.all(kSpacing4),
                decoration: PesaSegmentedControl.trackDecoration(context),
                child: TabBar(
                  onTap: (_) => PesaHaptics.selection(),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  indicatorPadding: EdgeInsets.zero,
                  indicator: PesaSegmentedControl.activePillDecoration(context),
                  labelColor: theme.colorScheme.onSurface,
                  unselectedLabelColor: theme.colorScheme.onSurface.withValues(
                    alpha: 0.55,
                  ),
                  labelStyle: context.ts(13, fontWeight: FontWeight.w700),
                  unselectedLabelStyle: context.ts(
                    13,
                    fontWeight: FontWeight.w500,
                  ),
                  tabs: const [
                    Tab(text: 'Overview'),
                    Tab(text: 'Trends'),
                    Tab(text: 'Insights'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [_OverviewTab(), _TrendsTab(), const InsightsTab()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Gradient _categoryGradient(Color baseColor) {
  final hsl = HSLColor.fromColor(baseColor);
  final brighter = hsl
      .withLightness((hsl.lightness + 0.15).clamp(0.0, 1.0))
      .withSaturation((hsl.saturation + 0.1).clamp(0.0, 1.0))
      .toColor();
  return LinearGradient(
    colors: [brighter, baseColor],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final totalsAsync = ref.watch(monthlyTotalsProvider);
    final categoriesAsync = ref.watch(topCategoriesProvider);

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      backgroundColor: theme.colorScheme.surface,
      onRefresh: () async {
        PesaHaptics.light();
        ref.invalidate(monthlyTotalsProvider);
        ref.invalidate(topCategoriesProvider);
        ref.invalidate(trendPointsProvider);
        ref.invalidate(thirtyDayDailyBurnRateProvider);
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
            // Weekly & Behavioral Digest
            const StaggeredFadeSlide(index: 0, child: WeeklyDigestSection()),

            // Monthly Summary
            totalsAsync.when(
              data: (totals) {
                final income = totals['income'] ?? 0;
                final expense = totals['expense'] ?? 0;
                final net = income - expense;
                final savingsRate = income > 0
                    ? ((net / income) * 100).round()
                    : 0;
                final incomeColorVal = context.appColors.incomeColor;
                final expenseColorVal = context.appColors.expenseColor;

                final isDeficit = net < 0;
                final onSurface = theme.colorScheme.onSurface;

                return StaggeredFadeSlide(
                  index: 0,
                  child: PesaSurface.bleed(
                    fill: theme.colorScheme.surfaceContainerHigh,
                    radius: AppTheme.radiusDialog,
                    padding: const EdgeInsets.all(kSpacing20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(kSpacing6),
                                  decoration: BoxDecoration(
                                    color: onSurface.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.squircleRadius(27),
                                    ),
                                  ),
                                  child: Icon(
                                    PesaFlowIcons.analytics,
                                    size: 15,
                                    color: onSurface.withValues(alpha: 0.8),
                                  ),
                                ),
                                const SizedBox(width: kSpacing8),
                                Text(
                                  'CASH FLOW PERFORMANCE',
                                  style: context.ts(
                                    11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: context.appColors.textMedium,
                                  ),
                                ),
                              ],
                            ),
                            if (isDeficit)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing8,
                                  vertical: kSpacing4,
                                ),
                                decoration: BoxDecoration(
                                  color: context.appColors.expenseColor
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: context.appColors.expenseColor
                                        .withValues(alpha: 0.25),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      PesaFlowIcons.error,
                                      size: 11,
                                      color: context.appColors.expenseColor,
                                    ),
                                    const SizedBox(width: kSpacing4),
                                    Text(
                                      'DEFICIT',
                                      style: context.ts(
                                        10,
                                        fontWeight: FontWeight.w800,
                                        color: context.appColors.expenseColor,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing8,
                                  vertical: kSpacing4,
                                ),
                                decoration: BoxDecoration(
                                  color: context.appColors.incomeColor
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: context.appColors.incomeColor
                                        .withValues(alpha: 0.20),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      PesaFlowIcons.check,
                                      size: 11,
                                      color: context.appColors.incomeColor,
                                    ),
                                    const SizedBox(width: kSpacing4),
                                    Text(
                                      'SURPLUS',
                                      style: context.ts(
                                        10,
                                        fontWeight: FontWeight.w800,
                                        color: context.appColors.incomeColor,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: kSpacing18),
                        Text(
                          'NET CASH FLOW',
                          style: context.ts(
                            11,
                            fontWeight: FontWeight.w700,
                            color: context.appColors.textMedium,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: kSpacing4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            if (isDeficit)
                              Text(
                                '-',
                                style: context.ts(
                                  28,
                                  fontWeight: FontWeight.w900,
                                  color: context.appColors.expenseColor,
                                ),
                              ),
                            AmountText(
                              amountInCents: net.abs(),
                              animate: true,
                              style: context.ts(
                                28,
                                fontWeight: FontWeight.w900,
                                color: isDeficit
                                    ? context.appColors.expenseColor
                                    : onSurface,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: kSpacing10,
                                vertical: kSpacing4,
                              ),
                              decoration: BoxDecoration(
                                color: onSurface.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusPill,
                                ),
                              ),
                              child: Text(
                                'Savings Rate: $savingsRate%',
                                style: context.ts(
                                  11,
                                  fontWeight: FontWeight.w700,
                                  color: isDeficit
                                      ? context.appColors.expenseColor
                                      : context.appColors.incomeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: kSpacing16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: kSpacing14,
                            vertical: kSpacing10,
                          ),
                          decoration: BoxDecoration(
                            color: onSurface.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusCard,
                            ),
                            border: Border.all(
                              color: onSurface.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          PesaFlowIcons.income,
                                          size: 13,
                                          color: incomeColorVal,
                                        ),
                                        const SizedBox(width: kSpacing4),
                                        Text(
                                          'Total Income',
                                          style: context.ts(
                                            11,
                                            fontWeight: FontWeight.w600,
                                            color: onSurface.withValues(
                                              alpha: 0.6,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: kSpacing2),
                                    AmountText(
                                      amountInCents: income,
                                      animate: true,
                                      style: context.ts(
                                        16,
                                        fontWeight: FontWeight.w700,
                                        color: incomeColorVal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                height: 32,
                                width: 1,
                                color: onSurface.withValues(alpha: 0.08),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    left: kSpacing14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            PesaFlowIcons.expense,
                                            size: 13,
                                            color: expenseColorVal,
                                          ),
                                          const SizedBox(width: kSpacing4),
                                          Text(
                                            'Total Expense',
                                            style: context.ts(
                                              11,
                                              fontWeight: FontWeight.w600,
                                              color: onSurface.withValues(
                                                alpha: 0.6,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: kSpacing2),
                                      AmountText(
                                        amountInCents: expense,
                                        animate: true,
                                        style: context.ts(
                                          16,
                                          fontWeight: FontWeight.w700,
                                          color: expenseColorVal,
                                        ),
                                      ),
                                    ],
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
              },
              loading: () => ShimmerCard(height: 160),
              error: (_, _) => const ErrorState(
                title: 'Could not load data',
                message: 'Please try again in a moment.',
              ),
            ),
            const SizedBox(height: kSpacing24),
            const MonthlyOverviewSection(),
            const SizedBox(height: kSpacing24),
            Text(
              'SPENDING HEATMAP',
              style: context.ts(
                11,
                color: context.appColors.textMedium,
                letterSpacing: 1.2,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: kSpacing12),
            const SpendingHeatmapCard(),
            const SizedBox(height: kSpacing20),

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

            PesaSurface.bleed(
              fill: theme.colorScheme.surfaceContainerHigh,
              radius: AppTheme.radiusCard,
              padding: const EdgeInsets.all(kSpacing20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOP SPENDING CATEGORIES',
                    style: context.ts(
                      11,
                      color: context.appColors.textMedium,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: kSpacing20),
                  categoriesAsync.when(
                    data: (cats) {
                      if (cats.isEmpty) {
                        return EmptyState(
                          icon: PesaFlowIcons.budgets,
                          title: 'No Spending Data Yet',
                          subtitle: 'Log some transactions to see your category breakdown.',
                        );
                      }
                      final total = cats.fold<int>(0, (s, c) => s + c.amount);
                      final colors = [
                        theme.colorScheme.primary,
                        context.appColors.transferColor,
                        theme.colorScheme.tertiary,
                        theme.colorScheme.secondary,
                        context.appColors.expenseColor,
                      ];
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          StaggeredFadeSlide(
                            index: 1,
                            child: SizedBox(
                              height: 120,
                              width: 120,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Semantics(
                                    label:
                                        'Spending by category. Total ${CurrencyFormatter.formatCompact(total)}.',
                                    child: PieChart(
                                      PieChartData(
                                        sectionsSpace: 2,
                                        centerSpaceRadius: 36,
                                        sections: List.generate(cats.length, (
                                          i,
                                        ) {
                                          final cat = cats[i];
                                          final color = i < colors.length
                                              ? colors[i]
                                              : hexToColor(cat.categoryColor);
                                          return PieChartSectionData(
                                            value: cat.amount.toDouble(),
                                            gradient: _categoryGradient(color),
                                            radius: 14,
                                            showTitle: false,
                                          );
                                        }),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 60,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'SPENT',
                                            style: context.ts(
                                              8,
                                              fontWeight: FontWeight.w700,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.4),
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                          const SizedBox(height: kSpacing2),
                                          Text(
                                            CurrencyFormatter.formatCompact(
                                              total,
                                            ),
                                            style: AppTheme.getMonospaceStyle(
                                              context.ts(
                                                12,
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    theme.colorScheme.onSurface,
                                              ),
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
                          const SizedBox(width: kSpacing20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: List.generate(cats.length, (i) {
                                final cat = cats[i];
                                final color = i < colors.length
                                    ? colors[i]
                                    : hexToColor(cat.categoryColor);
                                final pct = total > 0
                                    ? (cat.amount / total * 100).round()
                                    : 0;
                                final double pctFactor = total > 0
                                    ? (cat.amount / total)
                                    : 0.0;

                                return StaggeredFadeSlide(
                                  index: i,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: kSpacing10,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  width: 10,
                                                  height: 4,
                                                  decoration: BoxDecoration(
                                                    gradient: _categoryGradient(
                                                      color,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          2,
                                                        ),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: kSpacing8,
                                                ),
                                                Text(
                                                  cat.categoryName,
                                                  style: context.ts(
                                                    12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                            Text(
                                              '$pct%',
                                              style: context.ts(
                                                11,
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    context.appColors.textLow,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: kSpacing4),
                                        // Curved progress track
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            AppTheme.radiusPill,
                                          ),
                                          child: Container(
                                            height: 5,
                                            width: double.infinity,
                                            color: context.appColors.onBgColor
                                                .withValues(alpha: 0.06),
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: FractionallySizedBox(
                                                widthFactor: pctFactor,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    gradient: _categoryGradient(
                                                      color,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          AppTheme.radiusPill,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      );
                    },
                    loading: () => const SizedBox(
                      height: 120,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    error: (_, _) => const ErrorState(
                      title: 'Could not load data',
                      message: 'Please try again in a moment.',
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
}

class _TrendsTab extends ConsumerWidget {
  const _TrendsTab();

  Widget _buildRangeButton(
    BuildContext context,
    TrendRange range,
    String label,
    TrendRange current,
    ThemeData theme,
    WidgetRef ref,
  ) {
    final isSelected = range == current;

    return GestureDetector(
      onTap: () {
        PesaHaptics.selection();
        ref.read(trendRangeProvider.notifier).select(range);
      },
      child: AnimatedContainer(
        duration: MotionTokens.durationExit,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing14,
          vertical: kSpacing6,
        ),
        decoration: BoxDecoration(
          color: isSelected ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
        child: Text(
          label,
          style: context.ts(
            12,
            color: isSelected
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurface.withValues(alpha: 0.62),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentRange = ref.watch(trendRangeProvider);
    final trendPointsAsync = ref.watch(trendPointsProvider);

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      backgroundColor: theme.colorScheme.surface,
      onRefresh: () async {
        PesaHaptics.light();
        ref.invalidate(trendPointsProvider);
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
            StaggeredFadeSlide(
              index: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Income & Expense Trends',
                          style: context.ts(16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: kSpacing4),
                        Text(
                          currentRange == TrendRange.days
                              ? 'Curved trend waves over the last 14 days'
                              : (currentRange == TrendRange.weeks
                                    ? 'Curved trend waves over the last 8 weeks'
                                    : 'Curved trend waves over the last 6 months'),
                          style: context.ts(
                            13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(kSpacing2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.04,
                      ),
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                      border: Border.all(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.06,
                        ),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildRangeButton(
                          context,
                          TrendRange.days,
                          'Days',
                          currentRange,
                          theme,
                          ref,
                        ),
                        _buildRangeButton(
                          context,
                          TrendRange.weeks,
                          'Weeks',
                          currentRange,
                          theme,
                          ref,
                        ),
                        _buildRangeButton(
                          context,
                          TrendRange.months,
                          'Months',
                          currentRange,
                          theme,
                          ref,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: kSpacing20),
            trendPointsAsync.when(
              data: (points) {
                if (points.isEmpty) {
                  return SizedBox(
                    height: 200,
                    child: EmptyState(
                      icon: PesaFlowIcons.transactions,
                      title: 'No Data Yet',
                      subtitle:
                          'Transaction history is required to plot trends.',
                    ),
                  );
                }

                // Spoken summary for the chart: screen-reader users get the
                // totals even though the plot itself is only pixels.
                final trendIncome = points.fold<double>(
                  0,
                  (s, p) => s + p.income,
                );
                final trendExpense = points.fold<double>(
                  0,
                  (s, p) => s + p.expense,
                );

                final incomeSpots = List.generate(points.length, (i) {
                  return FlSpot(i.toDouble(), points[i].income);
                });
                final expenseSpots = List.generate(points.length, (i) {
                  return FlSpot(i.toDouble(), points[i].expense);
                });

                double maxVal = 1000.0;
                for (final p in points) {
                  if (p.income > maxVal) maxVal = p.income;
                  if (p.expense > maxVal) maxVal = p.expense;
                }

                return StaggeredFadeSlide(
                  index: 1,
                  child: PesaSurface.bleed(
                    fill: theme.colorScheme.surfaceContainerHigh,
                    radius: AppTheme.radiusCard,
                    padding: const EdgeInsets.all(kSpacing20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Series legend inside the card, so the chart and its key
                        // read as one unit. Income/Expense are distinguished by
                        // dash pattern (solid vs dashed) in addition to color.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: context.appColors.incomeColor,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.squircleRadius(8),
                                ),
                              ),
                            ),
                            const SizedBox(width: kSpacing6),
                            Text(
                              'Income',
                              style: context.ts(
                                12,
                                fontWeight: FontWeight.bold,
                                color: context.appColors.textLow,
                              ),
                            ),
                            const SizedBox(width: kSpacing24),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: context.appColors.expenseColor,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.squircleRadius(8),
                                ),
                              ),
                            ),
                            const SizedBox(width: kSpacing6),
                            Text(
                              'Expense',
                              style: context.ts(
                                12,
                                fontWeight: FontWeight.bold,
                                color: context.appColors.textLow,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: kSpacing16),
                        SizedBox(
                          height: 240,
                          child: Semantics(
                            label:
                                'Income and expense trend. Total income ${CurrencyFormatter.formatCents((trendIncome * 100).round())}, total expense ${CurrencyFormatter.formatCents((trendExpense * 100).round())}.',
                            child: LineChart(
                              LineChartData(
                                lineTouchData: LineTouchData(
                                  handleBuiltInTouches: true,
                                  touchTooltipData: LineTouchTooltipData(
                                    getTooltipColor: (touchedSpot) {
                                      return theme
                                          .colorScheme
                                          .surfaceContainerHigh
                                          .withValues(alpha: 0.96);
                                    },
                                    tooltipBorderRadius: BorderRadius.circular(
                                      AppTheme.radiusInput,
                                    ),
                                    tooltipBorder: BorderSide(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.09),
                                      width: 1,
                                    ),
                                    getTooltipItems:
                                        (List<LineBarSpot> touchedSpots) {
                                          return touchedSpots.map((spot) {
                                            final isIncome = spot.barIndex == 0;
                                            return LineTooltipItem(
                                              '${isIncome ? "Income" : "Expense"}\n${CurrencyFormatter.formatCents((spot.y.round() * 100))}',
                                              context.ts(
                                                12,
                                                color: isIncome
                                                    ? context
                                                          .appColors
                                                          .incomeColor
                                                    : context
                                                          .appColors
                                                          .expenseColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            );
                                          }).toList();
                                        },
                                  ),
                                  getTouchedSpotIndicator:
                                      (
                                        LineChartBarData barData,
                                        List<int> spotIndexes,
                                      ) {
                                        return spotIndexes.map((spotIndex) {
                                          return TouchedSpotIndicatorData(
                                            FlLine(
                                              color:
                                                  (barData
                                                              .gradient
                                                              ?.colors
                                                              .first ??
                                                          context
                                                              .appColors
                                                              .textMedium)
                                                      .withValues(alpha: 0.3),
                                              strokeWidth: 2,
                                              dashArray: [4, 4],
                                            ),
                                            FlDotData(
                                              show: true,
                                              getDotPainter:
                                                  (
                                                    spot,
                                                    percent,
                                                    barData,
                                                    index,
                                                  ) {
                                                    return FlDotCirclePainter(
                                                      radius: 6,
                                                      color:
                                                          barData
                                                              .gradient
                                                              ?.colors
                                                              .first ??
                                                          context
                                                              .appColors
                                                              .textMedium,
                                                      strokeWidth: 2,
                                                      strokeColor: context
                                                          .appColors
                                                          .onBgColor,
                                                    );
                                                  },
                                            ),
                                          );
                                        }).toList();
                                      },
                                ),
                                gridData: const FlGridData(show: false),
                                titlesData: FlTitlesData(
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 40,
                                      getTitlesWidget: (val, _) {
                                        if (val <= 0) {
                                          return const SizedBox.shrink();
                                        }
                                        return Text(
                                          CurrencyFormatter.formatCompact(
                                            (val * 100).round(),
                                          ),
                                          style: context.ts(
                                            8,
                                            color: context.appColors.textMedium,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      interval: 1,
                                      getTitlesWidget: (val, _) {
                                        final idx = val.toInt();
                                        if (idx < 0 || idx >= points.length) {
                                          return const SizedBox();
                                        }
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: kSpacing8,
                                          ),
                                          child: Text(
                                            points[idx].label,
                                            textAlign: TextAlign.center,
                                            style: context.ts(
                                              10,
                                              color:
                                                  context.appColors.textMedium,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                minX: 0,
                                maxX: (points.length - 1).toDouble(),
                                minY: 0,
                                maxY: maxVal * 1.15,
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: incomeSpots,
                                    isCurved: true,
                                    gradient: LinearGradient(
                                      colors: [
                                        context.appColors.incomeColor,
                                        context.appColors.incomeColor,
                                      ],
                                    ),
                                    barWidth: 3.5,
                                    isStrokeCapRound: true,
                                    dotData: const FlDotData(show: false),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      gradient: LinearGradient(
                                        colors: [
                                          context.appColors.incomeColor
                                              .withValues(alpha: 0.16),
                                          context.appColors.incomeColor
                                              .withValues(alpha: 0.0),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                    ),
                                  ),
                                  LineChartBarData(
                                    spots: expenseSpots,
                                    isCurved: true,
                                    gradient: LinearGradient(
                                      colors: [
                                        context.appColors.expenseColor,
                                        context.appColors.expenseColor,
                                      ],
                                    ),
                                    barWidth: 3.5,
                                    isStrokeCapRound: true,
                                    dashArray: const [6, 4],
                                    dotData: const FlDotData(show: false),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      gradient: LinearGradient(
                                        colors: [
                                          context.appColors.expenseColor
                                              .withValues(alpha: 0.16),
                                          context.appColors.expenseColor
                                              .withValues(alpha: 0.0),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => const ErrorState(
                title: 'Could not load data',
                message: 'Please try again in a moment.',
              ),
            ),
            const SizedBox(height: kSpacing20),
          ],
        ),
      ),
    );
  }
}
