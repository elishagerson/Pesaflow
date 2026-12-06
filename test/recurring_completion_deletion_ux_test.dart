import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/database/daos/category_dao.dart';
import 'package:pesaflow/data/database/database_providers.dart';
import 'package:pesaflow/data/repositories/recurring_transaction_repository.dart';
import 'package:pesaflow/l10n/app_localizations.dart';
import 'package:pesaflow/presentation/recurring/recurring_transaction_list_screen.dart';
import 'package:pesaflow/presentation/recurring/widgets/mark_recurring_payment_sheet.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';

class _FakeRecurringRepo extends Fake
    implements RecurringTransactionRepository {
  final List<String> deletedIds = [];
  final List<(String, DateTime)> skippedCycles = [];
  final List<String> recordedPaymentIds = [];

  @override
  Future<void> deleteRecurringTransaction(String id) async {
    deletedIds.add(id);
  }

  @override
  Future<void> markAsProcessed(String id, DateTime nextOccurrence) async {
    skippedCycles.add((id, nextOccurrence));
  }

  @override
  Future<void> recordMarkedPayment({
    required Transaction transaction,
    required String recurringId,
    required int amount,
    required DateTime paidAt,
    required bool deductBalance,
    bool completeCycle = false,
  }) async {
    recordedPaymentIds.add(recurringId);
  }
}

class _FakeCategoryDao extends Fake implements CategoryDao {
  @override
  Future<Category?> getCategoryById(String id) async => Category(
    id: id,
    name: 'Utilities',
    icon: 'category',
    color: '#F59E0B',
    type: 'expense',
    isSystem: true,
    sortOrder: 0,
    createdAt: DateTime(2026, 1, 1),
  );
}

class _MockActiveTrackerIdNotifier extends ActiveTrackerIdNotifier {
  @override
  String build() => 'tracker-1';
}

RecurringTransaction _makeRecurring({
  String id = 'rec-1',
  String type = 'expense',
  String description = 'Internet',
  String frequency = 'monthly',
  int intervalValue = 1,
  DateTime? nextDate,
  DateTime? endDate,
  String status = 'active',
}) {
  final now = DateTime(2026, 12, 3);
  return RecurringTransaction(
    id: id,
    accountId: 'acc-1',
    categoryId: 'cat-1',
    amount: 5000000,
    type: type,
    description: description,
    frequency: frequency,
    intervalValue: intervalValue,
    nextDate: nextDate ?? now,
    endDate: endDate,
    status: status,
    totalPaid: 0,
    currentPeriodPaid: 0,
    paymentCount: 0,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('projectNextRecurringDate', () {
    test('clamps month-end dates for monthly frequency', () {
      final rec = _makeRecurring(
        frequency: 'monthly',
        nextDate: DateTime(2026, 1, 31),
      );
      expect(projectNextRecurringDate(rec), DateTime(2026, 2, 28));
    });

    test('supports biweekly and quarterly frequencies', () {
      final biweekly = _makeRecurring(
        frequency: 'biweekly',
        nextDate: DateTime(2026, 12, 1),
      );
      expect(projectNextRecurringDate(biweekly), DateTime(2026, 12, 15));

      final quarterly = _makeRecurring(
        frequency: 'quarterly',
        nextDate: DateTime(2026, 1, 15),
      );
      expect(projectNextRecurringDate(quarterly), DateTime(2026, 4, 15));
    });

    test('returns null when next occurrence exceeds endDate', () {
      final rec = _makeRecurring(
        frequency: 'monthly',
        nextDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 15),
      );
      expect(projectNextRecurringDate(rec), isNull);
    });
  });

  group('showMarkRecurringPaymentSheet', () {
    testWidgets('displays income copy for payday and allows skipping cycle', (
      tester,
    ) async {
      final repo = _FakeRecurringRepo();
      final payday = _makeRecurring(
        id: 'pay-1',
        type: 'income',
        description: 'Monthly Salary',
        nextDate: DateTime(2026, 12, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recurringTransactionRepositoryProvider.overrideWithValue(repo),
            categoryDaoProvider.overrideWithValue(_FakeCategoryDao()),
            activeTrackerIdProvider.overrideWith(
              () => _MockActiveTrackerIdNotifier(),
            ),
            currencyShowDecimalsProvider.overrideWith(
              (ref) => Stream.value(false),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => ElevatedButton(
                  onPressed: () => showMarkRecurringPaymentSheet(
                    context: context,
                    ref: ref,
                    recurring: payday,
                    accountName: 'Bank',
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Settle Payday'), findsOneWidget);
      expect(find.text('Record scheduled income receipt'), findsOneWidget);
      expect(find.text('Skip Cycle'), findsOneWidget);

      await tester.tap(find.text('Skip Cycle'));
      await tester.pumpAndSettle();

      expect(repo.skippedCycles.length, 1);
      expect(repo.skippedCycles.first.$1, 'pay-1');
    });
  });

  group('RecurringTransactionListScreen quick actions', () {
    testWidgets(
      'long-press opens recurring flow actions sheet with completion and deletion',
      (tester) async {
        final repo = _FakeRecurringRepo();
        final item = _makeRecurring(
          id: 'bill-1',
          type: 'expense',
          description: 'Fiber Internet',
          nextDate: DateTime(2026, 12, 20),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              recurringTransactionRepositoryProvider.overrideWithValue(repo),
              recurringTransactionsStreamProvider.overrideWith(
                (ref) => Stream.value([item]),
              ),
              dueRecurringTransactionsProvider.overrideWith(
                (ref) async => const [],
              ),
              categoriesFutureProvider.overrideWith((ref) async => const []),
              accountsStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              discoveredRecurringCandidatesProvider.overrideWith(
                (ref) async => const [],
              ),
              currencyShowDecimalsProvider.overrideWith(
                (ref) => Stream.value(false),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const RecurringTransactionListScreen(initialTab: 'all'),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Fiber Internet'), findsOneWidget);
        await tester.longPress(find.text('Fiber Internet'));
        await tester.pumpAndSettle();

        expect(find.text('Mark Bill Paid'), findsOneWidget);
        expect(find.text('Skip This Cycle'), findsOneWidget);
        expect(find.text('Pause Flow'), findsOneWidget);
        expect(find.text('Edit Details'), findsOneWidget);
        expect(find.text('Delete Recurring Flow'), findsOneWidget);
      },
    );
  });
}
