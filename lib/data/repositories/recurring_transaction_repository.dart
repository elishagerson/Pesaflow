import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/daos/recurring_transaction_dao.dart';
import '../database/daos/transaction_dao.dart';
import '../database/database_providers.dart';

final recurringTransactionRepositoryProvider =
    Provider<RecurringTransactionRepository>((ref) {
      final dao = ref.watch(recurringTransactionDaoProvider);
      final transactionDao = ref.watch(transactionDaoProvider);
      final db = ref.watch(databaseProvider);
      return RecurringTransactionRepository(dao, transactionDao, db);
    });

class RecurringTransactionRepository {
  final RecurringTransactionDao _recurringTransactionDao;
  final TransactionDao _transactionDao;
  final AppDatabase _db;

  RecurringTransactionRepository(
    this._recurringTransactionDao,
    this._transactionDao,
    this._db,
  );

  Stream<List<RecurringTransaction>> watchAll({String? trackerId}) =>
      _recurringTransactionDao.watchAll(trackerId: trackerId);

  Future<List<RecurringTransaction>> getAll({String? trackerId}) =>
      _recurringTransactionDao.getAll(trackerId: trackerId);

  Future<RecurringTransaction?> getById(String id) =>
      _recurringTransactionDao.getById(id);

  Future<List<RecurringTransaction>> getDueTransactions(DateTime date) =>
      _recurringTransactionDao.getDueTransactions(date);

  Future<int> createRecurringTransaction(RecurringTransaction transaction) =>
      _recurringTransactionDao.insertRecurringTransaction(transaction);

  Future<bool> updateRecurringTransaction(RecurringTransaction transaction) =>
      _recurringTransactionDao.updateRecurringTransaction(transaction);

  Future<void> deleteRecurringTransaction(String id) =>
      _recurringTransactionDao.deleteRecurringTransaction(id);

  Future<void> markAsProcessed(String id, DateTime nextOccurrence) =>
      _recurringTransactionDao.markAsProcessed(id, nextOccurrence);

  Future<List<RecurringTransaction>> getActiveWithKeywords() =>
      _recurringTransactionDao.getActiveWithKeywords();

  Future<bool> recordPayment(
    String id,
    int amount,
    DateTime paidAt, {
    bool allowDuplicateWithinWindow = false,
    bool completeCycle = false,
  }) => _recurringTransactionDao.recordPayment(
    id,
    amount,
    paidAt,
    allowDuplicateWithinWindow: allowDuplicateWithinWindow,
    completeCycle: completeCycle,
  );

  Future<void> toggleStatus(String id) =>
      _recurringTransactionDao.toggleStatus(id);

  Future<void> recordMarkedPayment({
    required Transaction transaction,
    required String recurringId,
    required int amount,
    required DateTime paidAt,
    required bool deductBalance,
    bool completeCycle = false,
  }) async {
    await _db.transaction(() async {
      if (deductBalance) {
        await _transactionDao.writeTransactionWithBalanceAdjustment(
          transaction,
        );
      } else {
        await _transactionDao.insertTransactionWithoutBalanceAdjustment(
          transaction,
        );
      }
      final ok = await _recurringTransactionDao.recordPayment(
        recurringId,
        amount,
        paidAt,
        allowDuplicateWithinWindow: true,
        completeCycle: completeCycle,
      );
      if (!ok) {
        throw StateError('Recurring payment rejected: duplicate or expired');
      }
    });
  }

  /// Retrieves past payments matching keywords or category for receipt timeline.
  Future<List<Transaction>> getPaymentsForKeywords(
    List<String> keywords, {
    String? categoryId,
    int limit = 10,
  }) => _transactionDao.getPaymentsForKeywords(
    keywords,
    categoryId: categoryId,
    limit: limit,
  );

  /// Discovers recurring candidate bills from past SMS expense history.
  Future<List<RecurringCandidate>> findRecurringCandidates({
    int minOccurrences = 2,
    int lookbackDays = 90,
  }) async {
    final active = await _recurringTransactionDao.getAll();
    final Set<String> existingKeywords = {};
    for (final r in active) {
      if (r.merchantKeywords != null && r.merchantKeywords!.isNotEmpty) {
        existingKeywords.addAll(
          r.merchantKeywords!
              .toLowerCase()
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty),
        );
      }
      if (r.description != null && r.description!.isNotEmpty) {
        existingKeywords.add(r.description!.toLowerCase().trim());
      }
    }

    return _transactionDao.findRecurringCandidates(
      minOccurrences: minOccurrences,
      lookbackDays: lookbackDays,
      existingKeywords: existingKeywords,
    );
  }
}
