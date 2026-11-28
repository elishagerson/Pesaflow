import 'dart:io';
import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'tables/accounts_table.dart';
import 'tables/categories_table.dart';
import 'tables/transactions_table.dart';
import 'tables/budgets_table.dart';
import 'tables/budget_periods_table.dart';
import 'tables/daily_snapshots_table.dart';
import 'tables/monthly_snapshots_table.dart';
import 'tables/app_settings_table.dart';
import 'tables/trackers_table.dart';
import 'tables/savings_goals_table.dart';
import 'tables/savings_goal_contributions_table.dart';
import 'tables/loans_table.dart';
import 'tables/recurring_transactions_table.dart';
import 'tables/budget_groups_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Transactions,
    Budgets,
    BudgetPeriods,
    DailySnapshots,
    MonthlySnapshots,
    AppSettings,
    Trackers,
    SavingsGoals,
    SavingsGoalContributions,
    Loans,
    RecurringTransactions,
    BudgetGroups,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 16;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();

        // Seed default system categories (strictly in English)
        final uuid = const Uuid();

        final defaultCategories = [
          // Income categories
          _cat(uuid.v4(), 'Salary', 'briefcase', '#2E7D32', 'income', 1, true),
          _cat(uuid.v4(), 'Business', 'store', '#008080', 'income', 2, true),
          _cat(
            uuid.v4(),
            'Other Income',
            'plus-circle',
            '#808080',
            'income',
            3,
            true,
          ),

          // Expense categories (well-used, core categories)
          _cat(
            uuid.v4(),
            'Food & Groceries',
            'cart',
            '#FF9800',
            'expense',
            1,
            true,
          ),
          _cat(uuid.v4(), 'Transport', 'bus', '#FFC107', 'expense', 2, true),
          _cat(uuid.v4(), 'Rent', 'home', '#F44336', 'expense', 3, true),
          _cat(uuid.v4(), 'Utilities', 'zap', '#E91E63', 'expense', 4, true),
          _cat(
            uuid.v4(),
            'Airtime & Data',
            'phone',
            '#9C27B0',
            'expense',
            5,
            true,
          ),
          _cat(uuid.v4(), 'Health', 'heart', '#E91E63', 'expense', 6, true),
          _cat(uuid.v4(), 'Education', 'book', '#2196F3', 'expense', 7, true),
          _cat(
            uuid.v4(),
            'Entertainment',
            'film',
            '#673AB7',
            'expense',
            8,
            true,
          ),
          _cat(
            uuid.v4(),
            'Shopping',
            'shopping-bag',
            '#00BCD4',
            'expense',
            9,
            true,
          ),
          _cat(
            uuid.v4(),
            'Family Support',
            'family',
            '#0D9488',
            'expense',
            10,
            true,
          ),
          _cat(
            uuid.v4(),
            'Contributions & Michango',
            'community',
            '#2563EB',
            'expense',
            11,
            true,
          ),
          _cat(
            uuid.v4(),
            'Charity & Offerings',
            'charity',
            '#7C3AED',
            'expense',
            12,
            true,
          ),
          _cat(
            uuid.v4(),
            'Personal Care',
            'spa',
            '#DB2777',
            'expense',
            13,
            true,
          ),
          _cat(
            uuid.v4(),
            'Mobile Money Transfer',
            'send',
            '#607D8B',
            'expense',
            14,
            true,
          ),
          _cat(
            uuid.v4(),
            'Bank Fees',
            'credit-card',
            '#D32F2F',
            'expense',
            15,
            true,
          ),
          _cat(
            uuid.v4(),
            'Savings',
            'piggy-bank',
            '#4CAF50',
            'expense',
            16,
            true,
          ),
          _cat(
            uuid.v4(),
            'Investments',
            'trending-up',
            '#1B5E20',
            'expense',
            17,
            true,
          ),
          _cat(
            uuid.v4(),
            'Loans',
            'credit-card',
            '#9C27B0',
            'expense',
            18,
            true,
          ),
          _cat(
            uuid.v4(),
            'Other',
            'more-horizontal',
            '#9E9E9E',
            'expense',
            19,
            true,
          ),

          // Transfer categories
          _cat(
            uuid.v4(),
            'Between Accounts',
            'arrow-left-right',
            '#9E9E9E',
            'transfer',
            1,
            true,
          ),
        ];

        for (final category in defaultCategories) {
          await into(categories).insert(category);
        }

        // Seed default tracker
        await into(trackers).insert(
          Tracker(
            id: 'default_personal',
            name: 'Personal',
            icon: 'person',
            color: '#0A84FF',
            isArchived: false,
            createdAt: DateTime.now(),
          ),
        );

        // Seed default app settings
        await into(appSettings).insert(
          AppSetting(
            key: 'onboarding_complete',
            value: 'false',
            updatedAt: DateTime.now(),
          ),
        );
        await into(appSettings).insert(
          AppSetting(key: 'theme', value: 'system', updatedAt: DateTime.now()),
        );
        await into(appSettings).insert(
          AppSetting(
            key: 'active_tracker_id',
            value: 'default_personal',
            updatedAt: DateTime.now(),
          ),
        );
      },
      onUpgrade: (m, from, to) async {
        // Migration from schema version 1 → 2: add Phase 3 tables
        if (from < 2) {
          await _createTableIfNotExists(m, budgets);
          await _createTableIfNotExists(m, budgetPeriods);
          await _createTableIfNotExists(m, dailySnapshots);
          await _createTableIfNotExists(m, monthlySnapshots);
          await _createTableIfNotExists(m, appSettings);

          // Seed default app settings for existing users
          await into(appSettings).insert(
            AppSetting(
              key: 'onboarding_complete',
              value: 'true', // Existing users skip onboarding
              updatedAt: DateTime.now(),
            ),
            mode: InsertMode.insertOrIgnore,
          );
          await into(appSettings).insert(
            AppSetting(
              key: 'theme',
              value: 'system',
              updatedAt: DateTime.now(),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }

        // Migration from schema version 2 → 3: add trackers table & trackerId to transactions
        if (from < 3) {
          await _createTableIfNotExists(m, trackers);
          await _addColumnIfNotExists(m, transactions, transactions.trackerId);

          // Seed default tracker for existing users
          await into(trackers).insert(
            Tracker(
              id: 'default_personal',
              name: 'Personal',
              icon: 'person',
              color: '#0A84FF',
              isArchived: false,
              createdAt: DateTime.now(),
            ),
            mode: InsertMode.insertOrIgnore,
          );

          // Set existing transactions to the default tracker
          await (update(
            transactions,
          )..where((t) => t.trackerId.isNull())).write(
            TransactionsCompanion(trackerId: const Value('default_personal')),
          );

          // Seed active tracker setting
          await into(appSettings).insert(
            AppSetting(
              key: 'active_tracker_id',
              value: 'default_personal',
              updatedAt: DateTime.now(),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }

        // Migration from schema version 3 → 4: add savingsGoals and savingsGoalContributions tables
        if (from < 4) {
          await _createTableIfNotExists(m, savingsGoals);
          await _createTableIfNotExists(m, savingsGoalContributions);
        }

        // Migration from schema version 4 → 5: add destinationAccountId to transactions
        if (from < 5) {
          await _addColumnIfNotExists(
            m,
            transactions,
            transactions.destinationAccountId,
          );
        }

        // Migration from schema version 5 → 6: add Loans table & loanId to transactions
        if (from < 6) {
          await _createTableIfNotExists(m, loans);
          await _addColumnIfNotExists(m, transactions, transactions.loanId);
        }

        // Migration from schema version 6 → 7: add recurring_transactions & loan polish columns
        if (from < 7) {
          await _createTableIfNotExists(m, recurringTransactions);
          await _addColumnIfNotExists(m, loans, loans.interestRate);
          await _addColumnIfNotExists(m, loans, loans.installmentAmount);
          await _addColumnIfNotExists(m, loans, loans.totalInstallments);
          await _addColumnIfNotExists(m, loans, loans.paidInstallments);
          await _addColumnIfNotExists(m, loans, loans.frequencyInDays);
        }

        // Migration from schema version 7 → 8: add subscriptions table (raw SQL since table class is removed)
        if (from < 8) {
          await m.database.customStatement('''
            CREATE TABLE IF NOT EXISTS subscriptions (
              id TEXT NOT NULL PRIMARY KEY,
              account_id TEXT NOT NULL,
              category_id TEXT,
              amount INTEGER NOT NULL,
              name TEXT NOT NULL,
              merchant_keywords TEXT NOT NULL,
              frequency TEXT NOT NULL,
              interval_value INTEGER NOT NULL DEFAULT 1,
              next_due_date DATETIME NOT NULL,
              last_paid_date DATETIME,
              total_paid INTEGER NOT NULL DEFAULT 0,
              payment_count INTEGER NOT NULL DEFAULT 0,
              status TEXT NOT NULL DEFAULT 'active',
              tracker_id TEXT,
              created_at DATETIME NOT NULL DEFAULT (strftime('%Y-%m-%d %H:%M:%S', 'now')),
              updated_at DATETIME NOT NULL DEFAULT (strftime('%Y-%m-%d %H:%M:%S', 'now'))
            );
          ''');
        }

        // Migration from schema version 8 → 9: make accountId nullable in transactions
        if (from < 9) {
          await m.alterTable(TableMigration(transactions));
        }

        // Migration from schema version 9 → 10: consolidate subscriptions into recurring transactions
        if (from < 10) {
          // 1. Add columns to recurring_transactions table
          await _addColumnIfNotExists(
            m,
            recurringTransactions,
            recurringTransactions.merchantKeywords,
          );
          await _addColumnIfNotExists(
            m,
            recurringTransactions,
            recurringTransactions.lastPaidAt,
          );
          await _addColumnIfNotExists(
            m,
            recurringTransactions,
            recurringTransactions.totalPaid,
          );
          await _addColumnIfNotExists(
            m,
            recurringTransactions,
            recurringTransactions.paymentCount,
          );

          // 2. Query existing subscriptions and insert into recurring transactions
          try {
            final rows = await m.database
                .customSelect('SELECT * FROM subscriptions')
                .get();
            for (final row in rows) {
              await m.database
                  .into(recurringTransactions)
                  .insert(
                    RecurringTransactionsCompanion(
                      id: Value(row.read<String>('id')),
                      accountId: Value(row.read<String>('account_id')),
                      categoryId: Value(row.read<String?>('category_id')),
                      amount: Value(row.read<int>('amount')),
                      type: const Value('expense'),
                      description: Value(row.read<String>('name')),
                      frequency: Value(row.read<String>('frequency')),
                      intervalValue: Value(row.read<int>('interval_value')),
                      nextDate: Value(row.read<DateTime>('next_due_date')),
                      endDate: const Value.absent(),
                      status: Value(row.read<String>('status')),
                      trackerId: Value(row.read<String?>('tracker_id')),
                      merchantKeywords: Value(
                        row.read<String>('merchant_keywords'),
                      ),
                      lastPaidAt: Value(row.read<DateTime?>('last_paid_date')),
                      totalPaid: Value(row.read<int>('total_paid')),
                      paymentCount: Value(row.read<int>('payment_count')),
                      createdAt: Value(row.read<DateTime>('created_at')),
                      updatedAt: Value(row.read<DateTime>('updated_at')),
                    ),
                    mode: InsertMode.insertOrIgnore,
                  );
            }
          } catch (e) {
            developer.log(
              'Subscription migration skipped or failed: $e',
              name: 'AppDatabase',
            );
          }

          // 3. Drop legacy subscriptions table
          await m.database.customStatement(
            'DROP TABLE IF EXISTS subscriptions;',
          );
        }

        // Migration from schema version 10 → 11: add category column to loans
        if (from < 11) {
          await _addColumnIfNotExists(m, loans, loans.category);
        }

        // Migration from schema version 11 → 12: add performance indexes
        if (from < 12) {
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_trans_tracker_created '
            'ON transactions (tracker_id, created_at);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_trans_type '
            'ON transactions (type);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_trans_source '
            'ON transactions (source);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_trans_category '
            'ON transactions (category_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_trans_account '
            'ON transactions (account_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_budget_periods_budget '
            'ON budget_periods (budget_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_savings_contrib_goal '
            'ON savings_goal_contributions (savings_goal_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_recurring_tracker '
            'ON recurring_transactions (tracker_id);',
          );
        }

        // Migration from schema version 12 → 13: add budget_groups table + groupId + Investments category
        if (from < 13) {
          await _createTableIfNotExists(m, budgetGroups);
          await _addColumnIfNotExists(m, budgets, budgets.groupId);

          // Seed "Investments" expense category for existing users
          final existingCats = await select(categories).get();
          final hasInvestments = existingCats.any(
            (c) => c.name == 'Investments',
          );
          if (!hasInvestments) {
            final uuid = const Uuid();
            await into(categories).insert(
              _cat(
                uuid.v4(),
                'Investments',
                'trending-up',
                '#1B5E20',
                'expense',
                15,
                true,
              ),
            );
          }
        }

        // Migration from schema version 13 → 14: add expense categories
        if (from < 14) {
          final existingCats = await select(categories).get();
          final existingNames = existingCats
              .map((c) => c.name.toLowerCase())
              .toSet();
          final uuid = const Uuid();

          final newCategories = [
            ('Emergencies', 'alert-circle', '#E11D48', 18),
            ('Charity & Offerings', 'charity', '#7C3AED', 19),
            ('Contributions & Michango', 'community', '#2563EB', 20),
            ('Personal Care', 'spa', '#DB2777', 21),
            ('Family Support', 'family', '#0D9488', 22),
            ('Home & Maintenance', 'handyman', '#B45309', 23),
            ('Insurance & Taxes', 'insurance', '#0284C7', 24),
            ('Subscriptions & Streaming', 'subscriptions', '#4F46E5', 25),
          ];

          for (final (name, icon, color, order) in newCategories) {
            if (!existingNames.contains(name.toLowerCase())) {
              await into(categories).insert(
                _cat(uuid.v4(), name, icon, color, 'expense', order, true),
              );
            }
          }
        }

        // Migration from schema version 14 → 15: add next wave of lifestyle & professional categories
        if (from < 15) {
          final existingCats = await select(categories).get();
          final existingNames = existingCats
              .map((c) => c.name.toLowerCase())
              .toSet();
          final uuid = const Uuid();

          final nextWaveCategories = [
            ('Vehicle & Fuel', 'gas-station', '#EA580C', 26),
            ('Travel & Vacations', 'flight', '#0891B2', 27),
            ('Fitness & Sports', 'fitness', '#16A34A', 28),
            ('Children & Baby', 'childcare', '#F472B6', 29),
            ('Gifts & Celebrations', 'gift', '#EC4899', 30),
            ('Electronics & Tech', 'devices', '#6366F1', 31),
            ('Pets & Animals', 'pets', '#84CC16', 32),
            ('Legal & Professional', 'legal', '#475569', 33),
            ('Hobbies & Recreation', 'palette', '#A855F7', 34),
            ('Fines & Penalties', 'fines', '#DC2626', 35),
          ];

          for (final (name, icon, color, order) in nextWaveCategories) {
            if (!existingNames.contains(name.toLowerCase())) {
              await into(categories).insert(
                _cat(uuid.v4(), name, icon, color, 'expense', order, true),
              );
            }
          }
        }

        // Migration from schema version 15 → 16: prune unimportant categories and consolidate to well-used categories
        if (from < 16) {
          final allCats = await select(categories).get();
          final catByName = {for (final c in allCats) c.name: c};

          final replacements = {
            'Vehicle & Fuel': 'Transport',
            'Travel & Vacations': 'Transport',
            'Eating Out': 'Food & Groceries',
            'ATM Withdrawal': 'Bank Fees',
            'Emergencies': 'Health',
            'Home & Maintenance': 'Utilities',
            'Insurance & Taxes': 'Other',
            'Subscriptions & Streaming': 'Entertainment',
            'Fitness & Sports': 'Health',
            'Children & Baby': 'Family Support',
            'Gifts & Celebrations': 'Contributions & Michango',
            'Electronics & Tech': 'Shopping',
            'Pets & Animals': 'Other',
            'Legal & Professional': 'Other',
            'Hobbies & Recreation': 'Entertainment',
            'Fines & Penalties': 'Other',
          };

          for (final entry in replacements.entries) {
            final oldCat = catByName[entry.key];
            final newCat = catByName[entry.value] ?? catByName['Other'];
            if (oldCat != null && newCat != null) {
              await customUpdate(
                'UPDATE transactions SET category_id = ? WHERE category_id = ?',
                variables: [
                  Variable.withString(newCat.id),
                  Variable.withString(oldCat.id),
                ],
                updates: {transactions},
              );
              await (delete(
                categories,
              )..where((c) => c.id.equals(oldCat.id))).go();
            }
          }
        }

        // Migration from schema version 9 → 10: consolidate subscriptions into recurring transactions
        if (from < 10) {
          // 1. Add columns to recurring_transactions table
          await m.addColumn(
            recurringTransactions,
            recurringTransactions.merchantKeywords,
          );
          await m.addColumn(
            recurringTransactions,
            recurringTransactions.lastPaidAt,
          );
          await m.addColumn(
            recurringTransactions,
            recurringTransactions.totalPaid,
          );
          await m.addColumn(
            recurringTransactions,
            recurringTransactions.paymentCount,
          );

          // 2. Query existing subscriptions and insert into recurring transactions
          try {
            final rows = await m.database
                .customSelect('SELECT * FROM subscriptions')
                .get();
            for (final row in rows) {
              await m.database
                  .into(recurringTransactions)
                  .insert(
                    RecurringTransactionsCompanion(
                      id: Value(row.read<String>('id')),
                      accountId: Value(row.read<String>('account_id')),
                      categoryId: Value(row.read<String?>('category_id')),
                      amount: Value(row.read<int>('amount')),
                      type: const Value('expense'),
                      description: Value(row.read<String>('name')),
                      frequency: Value(row.read<String>('frequency')),
                      intervalValue: Value(row.read<int>('interval_value')),
                      nextDate: Value(row.read<DateTime>('next_due_date')),
                      endDate: const Value.absent(),
                      status: Value(row.read<String>('status')),
                      trackerId: Value(row.read<String?>('tracker_id')),
                      merchantKeywords: Value(
                        row.read<String>('merchant_keywords'),
                      ),
                      lastPaidAt: Value(row.read<DateTime?>('last_paid_date')),
                      totalPaid: Value(row.read<int>('total_paid')),
                      paymentCount: Value(row.read<int>('payment_count')),
                      createdAt: Value(row.read<DateTime>('created_at')),
                      updatedAt: Value(row.read<DateTime>('updated_at')),
                    ),
                  );
            }
          } catch (e) {
            developer.log(
              'Subscription migration skipped or failed: $e',
              name: 'AppDatabase',
            );
          }

          // 3. Drop legacy subscriptions table
          await m.database.customStatement(
            'DROP TABLE IF EXISTS subscriptions;',
          );
        }
      },
    );
  }

  Category _cat(
    String id,
    String name,
    String icon,
    String color,
    String type,
    int sortOrder,
    bool isSystem,
  ) {
    return Category(
      id: id,
      name: name,
      icon: icon,
      color: color,
      type: type,
      isSystem: isSystem,
      sortOrder: sortOrder,
      createdAt: DateTime.now(),
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'pesaflow.db'));
    return NativeDatabase.createInBackground(file);
  });
}
