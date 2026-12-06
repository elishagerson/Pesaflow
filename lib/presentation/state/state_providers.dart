import 'dart:convert';

import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/database/daos/transaction_dao.dart';
import '../../data/database/daos/budget_dao.dart';
import '../../data/database/daos/analytics_dao.dart';
import '../../data/database/database_providers.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../data/repositories/budget_repository.dart';
import '../../data/repositories/budget_group_repository.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/recurring_transaction_repository.dart';
import '../recurring/utils/recurring_schedule_helpers.dart';
import '../../data/database/daos/budget_group_dao.dart';
import '../../core/utils/settings_keys.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/tracker_repository.dart';
import '../../data/repositories/savings_goal_repository.dart';
import '../../data/repositories/loan_repository.dart';
import '../../domain/analytics/insight_generator.dart';

class ActiveTrackerIdNotifier extends Notifier<String> {
  late final SettingsRepository _settingsRepo;

  @override
  String build() {
    _settingsRepo = ref.watch(settingsRepositoryProvider);
    Future.microtask(_init);
    return 'default_personal';
  }

  Future<void> _init() async {
    final saved = await _settingsRepo.getSetting('active_tracker_id');
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  Future<void> setTrackerId(String id) async {
    state = id;
    await _settingsRepo.setSetting('active_tracker_id', id);
  }
}

final activeTrackerIdProvider =
    NotifierProvider<ActiveTrackerIdNotifier, String>(() {
      return ActiveTrackerIdNotifier();
    });

final allTrackersStreamProvider = StreamProvider<List<Tracker>>((ref) {
  final repo = ref.watch(trackerRepositoryProvider);
  return repo.watchAllTrackers();
});

final cardholderNameProvider = StreamProvider<String>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo
      .watchSetting('cardholder_name')
      .map((val) => val ?? 'TOTAL NET WORTH');
});

final activeTrackerProvider = FutureProvider<Tracker?>((ref) async {
  // Re-resolve whenever a tracker row changes (rename, delete, archive).
  ref.watch(dataChangesStreamProvider);
  final id = ref.watch(activeTrackerIdProvider);
  final repo = ref.watch(trackerRepositoryProvider);
  return repo.getTrackerById(id);
});

final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  final repo = ref.watch(accountRepositoryProvider);
  return repo.watchAllAccounts();
});

final categoriesFutureProvider = FutureProvider<List<Category>>((ref) {
  // Re-query when categories change, otherwise a newly added/renamed/removed
  // category only appeared after leaving and re-entering the screen.
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(categoryRepositoryProvider);
  return repo.getAllCategories();
});

final recentTransactionsStreamProvider =
    StreamProvider<List<TransactionWithCategoryAndAccount>>((ref) {
      final repo = ref.watch(transactionRepositoryProvider);
      final trackerId = ref.watch(activeTrackerIdProvider);
      return repo.watchRecentTransactions(5, trackerId: trackerId);
    });

final totalTransactionsCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  final query = db.select(db.transactions)
    ..where((t) => t.trackerId.equals(trackerId));
  return query.watch().map((list) => list.length);
});

final netWorthProvider = Provider<int>((ref) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  return accountsAsync.when(
    data: (accounts) => accounts.fold<int>(0, (sum, acc) => sum + acc.balance),
    loading: () => 0,
    error: (_, _) => 0,
  );
});

// Transaction List Filter Providers
class TransactionTypeFilterNotifier extends Notifier<String> {
  @override
  String build() => 'All';
  @override
  set state(String value) => super.state = value;
}

final transactionTypeFilterProvider =
    NotifierProvider<TransactionTypeFilterNotifier, String>(() {
      return TransactionTypeFilterNotifier();
    });

class TransactionAccountFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  @override
  set state(String? value) => super.state = value;
}

final transactionAccountFilterProvider =
    NotifierProvider<TransactionAccountFilterNotifier, String?>(() {
      return TransactionAccountFilterNotifier();
    });

class TransactionCategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  @override
  set state(String? value) => super.state = value;
}

final transactionCategoryFilterProvider =
    NotifierProvider<TransactionCategoryFilterNotifier, String?>(() {
      return TransactionCategoryFilterNotifier();
    });

class TransactionSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  @override
  set state(String value) => super.state = value;
}

final transactionSearchQueryProvider =
    NotifierProvider<TransactionSearchQueryNotifier, String>(() {
      return TransactionSearchQueryNotifier();
    });

class TransactionAmountMinNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  @override
  set state(int? value) => super.state = value;
}

final transactionAmountMinProvider =
    NotifierProvider<TransactionAmountMinNotifier, int?>(() {
      return TransactionAmountMinNotifier();
    });

class TransactionAmountMaxNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  @override
  set state(int? value) => super.state = value;
}

final transactionAmountMaxProvider =
    NotifierProvider<TransactionAmountMaxNotifier, int?>(() {
      return TransactionAmountMaxNotifier();
    });

class TransactionDateFromNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  @override
  set state(DateTime? value) => super.state = value;
}

final transactionDateFromProvider =
    NotifierProvider<TransactionDateFromNotifier, DateTime?>(() {
      return TransactionDateFromNotifier();
    });

class TransactionDateToNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  @override
  set state(DateTime? value) => super.state = value;
}

final transactionDateToProvider =
    NotifierProvider<TransactionDateToNotifier, DateTime?>(() {
      return TransactionDateToNotifier();
    });

final filteredTransactionsStreamProvider =
    StreamProvider<List<TransactionWithCategoryAndAccount>>((ref) {
      final repo = ref.watch(transactionRepositoryProvider);
      final type = ref.watch(transactionTypeFilterProvider);
      final accountId = ref.watch(transactionAccountFilterProvider);
      final categoryId = ref.watch(transactionCategoryFilterProvider);
      final search = ref.watch(transactionSearchQueryProvider);
      final amountMin = ref.watch(transactionAmountMinProvider);
      final amountMax = ref.watch(transactionAmountMaxProvider);
      final dateFrom = ref.watch(transactionDateFromProvider);
      final dateTo = ref.watch(transactionDateToProvider);
      final trackerId = ref.watch(activeTrackerIdProvider);

      return repo.watchFilteredTransactions(
        accountId: accountId,
        categoryId: categoryId,
        type: type,
        searchQuery: search,
        amountMin: amountMin,
        amountMax: amountMax,
        startDate: dateFrom,
        endDate: dateTo,
        trackerId: trackerId,
      );
    });

final reviewQueueStreamProvider =
    StreamProvider<List<TransactionWithCategoryAndAccount>>((ref) {
      final repo = ref.watch(transactionRepositoryProvider);
      return repo.watchReviewQueueTransactions();
    });

// ═══════════════════════════════════════════════════════
// Budget Providers
// ═══════════════════════════════════════════════════════

final activeBudgetsStreamProvider = StreamProvider<List<Budget>>((ref) {
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.watchAllActiveBudgets();
});

final _transactionChangesProvider = StreamProvider<int>((ref) {
  final dao = ref.watch(budgetDaoProvider);
  return dao.watchTransactionChanges();
});

/// Canonical change ticker: emits whenever any core financial table mutates
/// (SMS pipeline writes, loan payments, balance reconciliations, manual edits).
///
/// Aggregate [FutureProvider]s below watch this so that background writes
/// (e.g. an SMS-triggered loan payment) refresh every screen without any
/// manual `ref.invalidate` calls.
final dataChangesStreamProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .tableUpdates(
        TableUpdateQuery.onAllTables({
          db.transactions,
          db.accounts,
          db.loans,
          db.savingsGoals,
          db.savingsGoalContributions,
          db.recurringTransactions,
          db.budgets,
          db.budgetPeriods,
          db.budgetGroups,
          // These three were previously missing, which silently froze every
          // provider that watches this ticker whenever a category, tracker or
          // setting changed.
          db.categories,
          db.trackers,
          db.appSettings,
        }),
      )
      .map((_) => DateTime.now().microsecondsSinceEpoch);
});

final _budgetMaintenanceRunning = <String>{};

final budgetMaintenanceProvider = FutureProvider<void>((ref) async {
  final key = 'global';
  if (_budgetMaintenanceRunning.contains(key)) return;
  _budgetMaintenanceRunning.add(key);
  try {
    final repo = ref.watch(budgetRepositoryProvider);
    await repo.checkAndCloseExpiredPeriods();
  } finally {
    _budgetMaintenanceRunning.remove(key);
  }
});

final budgetProgressProvider = FutureProvider<List<BudgetWithProgress>>((
  ref,
) async {
  ref.watch(_transactionChangesProvider);
  ref.watch(activeBudgetsStreamProvider);
  ref.watch(dataChangesStreamProvider);
  Future.microtask(() {
    ref.read(budgetMaintenanceProvider.future).catchError((_) {});
  });
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.getActiveBudgetsWithProgress();
});

/// Budget groups with their child budgets and progress.
final budgetGroupsProvider = FutureProvider<List<BudgetGroupWithChildren>>((
  ref,
) async {
  ref.watch(_transactionChangesProvider);
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(budgetGroupRepositoryProvider);
  return repo.getGroupsWithProgress();
});

/// Standalone (ungrouped) budgets with progress.
final standaloneBudgetsProvider = FutureProvider<List<BudgetWithProgress>>((
  ref,
) async {
  ref.watch(_transactionChangesProvider);
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(budgetGroupRepositoryProvider);
  return repo.getStandaloneBudgetsWithProgress();
});

/// Monthly income setting (TZS cents), stored in app_settings.
final monthlyIncomeProvider = FutureProvider<int>((ref) async {
  ref.watch(dataChangesStreamProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final value = await settingsRepo.getSetting('monthly_income');
  if (value == null) return 0;
  return int.tryParse(value) ?? 0;
});

/// The active budget rule type, stored in app_settings.
final budgetRuleProvider = FutureProvider<String?>((ref) async {
  ref.watch(dataChangesStreamProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return settingsRepo.getSetting('budget_rule');
});

// ═══════════════════════════════════════════════════════
// Analytics Providers
// ═══════════════════════════════════════════════════════

final monthlyTotalsProvider = FutureProvider<Map<String, int>>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getMonthTotals(DateTime.now());
});

/// Previous calendar month's recorded income (TZS cents).
final lastMonthIncomeProvider = FutureProvider<int>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(analyticsRepositoryProvider);
  final now = DateTime.now();
  final prev = DateTime(now.year, now.month - 1, 1);
  final totals = repo.getMonthTotals(prev);
  return totals.then((t) => t['income'] ?? 0);
});

final topCategoriesProvider = FutureProvider<List<CategorySpending>>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getTopCategoriesForMonth(DateTime.now(), limit: 5);
});

final monthlySnapshotsProvider = FutureProvider<List<MonthlySnapshot>>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getMonthlySnapshots(12);
});

final insightsProvider = FutureProvider<List<Insight>>((ref) {
  ref.watch(dataChangesStreamProvider);
  final generator = ref.watch(insightGeneratorProvider);
  return generator.generateInsights();
});

// ═══════════════════════════════════════════════════════
// Savings Goals Providers
// ═══════════════════════════════════════════════════════

final savingsGoalsStreamProvider = StreamProvider<List<SavingsGoal>>((ref) {
  final repo = ref.watch(savingsGoalRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.watchAllSavingsGoals(trackerId);
});

final savingsGoalContributionsStreamProvider =
    StreamProvider.family<List<SavingsGoalContribution>, String>((ref, goalId) {
      final repo = ref.watch(savingsGoalRepositoryProvider);
      return repo.watchContributions(goalId);
    });

final savingsGoalsTotalSavedProvider = Provider<int>((ref) {
  final goalsAsync = ref.watch(savingsGoalsStreamProvider);
  return goalsAsync.when(
    data: (goals) =>
        goals.fold<int>(0, (sum, goal) => sum + goal.currentAmount),
    loading: () => 0,
    error: (_, _) => 0,
  );
});

final daysSinceLastSaveProvider = FutureProvider<int>((ref) async {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(savingsGoalRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  final lastDate = await repo.getLatestDepositDate(trackerId);
  if (lastDate == null) return -1;
  return DateTime.now().difference(lastDate).inDays;
});

final currencyShowDecimalsProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo
      .watchSetting('currency_show_decimals')
      .map((val) => val == 'true');
});

final appLockEnabledProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchSetting('app_lock_enabled').map((val) => val == 'true');
});

final smsAutoDeduplicationProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo
      .watchSetting('sms_auto_deduplication')
      .map((val) => val == 'true');
});

final autoBudgetEnabledProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchSetting('auto_budget_enabled').map((val) => val == 'true');
});

final lockScreenBalanceEnabledProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo
      .watchSetting(SettingsKey.lockScreenBalance)
      .map((val) => val == 'true');
});

// ═══════════════════════════════════════════════════════
// Loan Providers
// ═══════════════════════════════════════════════════════

final loansStreamProvider = StreamProvider<List<Loan>>((ref) {
  final repo = ref.watch(loanRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.watchAllLoans(trackerId: trackerId);
});

final activeLoansStreamProvider = StreamProvider<List<Loan>>((ref) {
  final repo = ref.watch(loanRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.watchActiveLoans(trackerId: trackerId);
});

final paidLoansStreamProvider = StreamProvider<List<Loan>>((ref) {
  final repo = ref.watch(loanRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.watchPaidLoans(trackerId: trackerId);
});

final paidLoansCountProvider = FutureProvider<int>((ref) {
  final paidAsync = ref.watch(paidLoansStreamProvider);
  return paidAsync.when(
    data: (l) => l.length,
    loading: () => 0,
    error: (_, _) => 0,
  );
});

final recentLoanActivityProvider = FutureProvider<int>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(loanRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.getActiveLoanCountPastMonths(3, trackerId: trackerId);
});

final loanTransactionsStreamProvider =
    StreamProvider.family<List<Transaction>, String>((ref, loanId) {
      final repo = ref.watch(loanRepositoryProvider);
      return repo.watchLoanTransactions(loanId);
    });

final totalOutstandingLoanProvider = FutureProvider<int>((ref) {
  ref.watch(dataChangesStreamProvider);
  final repo = ref.watch(loanRepositoryProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return repo.getTotalOutstanding(trackerId: trackerId);
});

// ═══════════════════════════════════════════════════════
// Recurring Transaction Providers
// ═══════════════════════════════════════════════════════

final recurringTransactionsStreamProvider =
    StreamProvider<List<RecurringTransaction>>((ref) {
      final repo = ref.watch(recurringTransactionRepositoryProvider);
      final trackerId = ref.watch(activeTrackerIdProvider);
      return repo.watchAll(trackerId: trackerId);
    });

final dueRecurringTransactionsProvider =
    FutureProvider<List<RecurringTransaction>>((ref) {
      // Re-evaluate when a recurring flow is added, edited, marked paid or
      // deleted, so "due today" never lags behind the list.
      ref.watch(dataChangesStreamProvider);
      final repo = ref.watch(recurringTransactionRepositoryProvider);
      return repo.getDueTransactions(DateTime.now());
    });

// ── Recurring Expense Providers ───────────────────────────────────────

class RecurringTotals {
  final int monthly;
  final int weekly;
  final int daily;
  final int yearly;
  const RecurringTotals({
    required this.monthly,
    required this.weekly,
    required this.daily,
    required this.yearly,
  });
  const RecurringTotals.zero() : monthly = 0, weekly = 0, daily = 0, yearly = 0;
}

int _paymentsPerYear(String frequency, int interval) {
  final interval_ = interval < 1 ? 1 : interval;
  return switch (frequency) {
        'weekly' => 52,
        'biweekly' => 26,
        'monthly' => 12,
        'quarterly' => 4,
        'yearly' => 1,
        _ => 12,
      } ~/
      interval_;
}

int _monthlyCost(int amountCents, String frequency, int interval) {
  return amountCents * _paymentsPerYear(frequency, interval) ~/ 12;
}

final recurringTotalsProvider = Provider<RecurringTotals>((ref) {
  final recAsync = ref.watch(recurringTransactionsStreamProvider);
  return recAsync.when(
    data: (recs) {
      final activeExpenses = recs.where(
        (r) => r.status == 'active' && r.type == 'expense',
      );
      int monthly = 0, yearly = 0;
      for (final r in activeExpenses) {
        monthly += _monthlyCost(r.amount, r.frequency, r.intervalValue);
        yearly += r.amount * _paymentsPerYear(r.frequency, r.intervalValue);
      }
      return RecurringTotals(
        monthly: monthly,
        weekly: monthly * 12 ~/ 52,
        daily: yearly ~/ 365,
        yearly: yearly,
      );
    },
    loading: () => const RecurringTotals.zero(),
    error: (_, _) => const RecurringTotals.zero(),
  );
});

final upcomingRecurringExpensesProvider = Provider<List<RecurringTransaction>>((
  ref,
) {
  final recAsync = ref.watch(recurringTransactionsStreamProvider);
  return recAsync.when(
    data: (recs) {
      final activeExpenses = recs
          .where((r) => r.status == 'active' && r.type == 'expense')
          .toList();
      activeExpenses.sort((a, b) => a.nextDate.compareTo(b.nextDate));
      return activeExpenses.take(5).toList();
    },
    loading: () => [],
    error: (_, _) => [],
  );
});

/// Discovers candidate recurring bills from past SMS expense transactions.
final discoveredRecurringCandidatesProvider =
    FutureProvider.autoDispose<List<RecurringCandidate>>((ref) async {
      // Re-evaluate whenever transactions or recurring flows change
      ref.watch(dataChangesStreamProvider);
      final repo = ref.watch(recurringTransactionRepositoryProvider);
      return repo.findRecurringCandidates();
    });

/// Calculates upcoming recurring commitments due within the next 7 days.
final upcomingRecurringCommitmentsProvider =
    Provider<
      ({int count, int totalAmountCents, List<RecurringTransaction> bills})
    >((ref) {
      final recAsync = ref.watch(recurringTransactionsStreamProvider);
      return recAsync.when(
        data: (recs) {
          final now = DateTime.now();
          final startWindow = now.subtract(const Duration(days: 1));
          final endWindow = now.add(const Duration(days: 7));
          final dueSoon = recs
              .where(
                (r) =>
                    r.status == 'active' &&
                    r.type == 'expense' &&
                    r.nextDate.isAfter(startWindow) &&
                    r.nextDate.isBefore(endWindow),
              )
              .toList();
          final total = dueSoon.fold<int>(
            0,
            (sum, r) => sum + remainingAmountFor(r),
          );
          return (
            count: dueSoon.length,
            totalAmountCents: total,
            bills: dueSoon,
          );
        },
        loading: () =>
            (count: 0, totalAmountCents: 0, bills: <RecurringTransaction>[]),
        error: (_, _) =>
            (count: 0, totalAmountCents: 0, bills: <RecurringTransaction>[]),
      );
    });

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final repo = ref.read(settingsRepositoryProvider);
    final saved = await repo.getThemeMode();
    state = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final repo = ref.read(settingsRepositoryProvider);
    await repo.setThemeMode(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    });
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(() {
  return ThemeModeNotifier();
});

final transactionDetailProvider =
    FutureProvider.family<TransactionWithCategoryAndAccount?, String>((
      ref,
      id,
    ) {
      // Re-read when the row changes so an edit or deletion made elsewhere is
      // reflected without leaving and re-opening the detail screen.
      ref.watch(dataChangesStreamProvider);
      final repo = ref.watch(transactionRepositoryProvider);
      return repo.getTransactionById(id);
    });

class ScrollSpeedNotifier extends Notifier<double> {
  @override
  double build() => 1.0;

  @override
  set state(double value) => super.state = value;
}

final scrollSpeedProvider = NotifierProvider<ScrollSpeedNotifier, double>(() {
  return ScrollSpeedNotifier();
});

/// Ticks up each time the user re-taps the currently-active tab so the visible
/// screen can scroll itself back to the top.
class ScrollToTopNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final scrollToTopProvider = NotifierProvider<ScrollToTopNotifier, int>(() {
  return ScrollToTopNotifier();
});

final transactionTemplatesStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
      final repo = ref.watch(settingsRepositoryProvider);
      return repo.watchSetting('transaction_templates').map((json) {
        if (json == null) return [];
        try {
          return (jsonDecode(json) as List).cast<Map<String, dynamic>>();
        } catch (_) {
          return [];
        }
      });
    });

/// Average daily expense in cents over the last 30 days for the active tracker.
final thirtyDayDailyBurnRateProvider = FutureProvider<int>((ref) async {
  ref.watch(dataChangesStreamProvider);
  final dao = ref.watch(transactionDaoProvider);
  final trackerId = ref.watch(activeTrackerIdProvider);
  return dao.get30DayDailyBurnRateCents(trackerId: trackerId);
});

/// Saved "Can I afford it?" wishlist items persisted in app_settings.
final savedAffordabilityChecksStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
      final repo = ref.watch(settingsRepositoryProvider);
      return repo.watchSetting('saved_affordability_checks').map((json) {
        if (json == null) return [];
        try {
          return (jsonDecode(json) as List).cast<Map<String, dynamic>>();
        } catch (_) {
          return [];
        }
      });
    });
