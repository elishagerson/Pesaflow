import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/database/database_providers.dart';
import 'package:pesaflow/data/repositories/recurring_transaction_repository.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/recurring/utils/recurring_schedule_helpers.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';

/// Computes the next occurrence date matching [RecurringTransactionDao._advanceDate],
/// returning `null` if advancing past [endDate].
DateTime? projectNextRecurringDate(RecurringTransaction recurring) {
  final d = recurring.nextDate;
  final interval = recurring.intervalValue > 0 ? recurring.intervalValue : 1;

  DateTime addMonths(DateTime from, int months) {
    final targetMonth = from.month + months;
    final targetYear = from.year + ((targetMonth - 1) ~/ 12);
    final monthInYear = ((targetMonth - 1) % 12) + 1;
    final lastDay = DateTime(targetYear, monthInYear + 1, 0).day;
    final clampedDay = from.day.clamp(1, lastDay);
    return DateTime(targetYear, monthInYear, clampedDay);
  }

  final DateTime next;
  switch (recurring.frequency.toLowerCase()) {
    case 'daily':
      next = DateTime(d.year, d.month, d.day + interval);
      break;
    case 'weekly':
      next = DateTime(d.year, d.month, d.day + 7 * interval);
      break;
    case 'biweekly':
      next = DateTime(d.year, d.month, d.day + 14 * interval);
      break;
    case 'monthly':
      next = addMonths(d, interval);
      break;
    case 'quarterly':
      next = addMonths(d, 3 * interval);
      break;
    case 'yearly':
      final targetYear = d.year + interval;
      final lastDay = DateTime(targetYear, d.month + 1, 0).day;
      final clampedDay = d.day.clamp(1, lastDay);
      next = DateTime(targetYear, d.month, clampedDay);
      break;
    default:
      next = addMonths(d, interval);
  }

  if (recurring.endDate != null && next.isAfter(recurring.endDate!)) {
    return null;
  }
  return next;
}

Future<void> showMarkRecurringPaymentSheet({
  required BuildContext context,
  required WidgetRef ref,
  required RecurringTransaction recurring,
  required String accountName,
}) async {
  final theme = Theme.of(context);
  final repo = ref.read(recurringTransactionRepositoryProvider);
  final isIncome = recurring.type.toLowerCase() == 'income';

  bool adjustBalance = true;
  bool completeCycle = false;
  bool isProcessing = false;
  DateTime paymentDate = DateTime.now();
  final defaultAmountCents = remainingAmountFor(recurring) > 0
      ? remainingAmountFor(recurring)
      : recurring.amount;
  int amountCents = defaultAmountCents;
  final amountController = TextEditingController(
    text: ThousandsSeparatorInputFormatter.format(
      (defaultAmountCents ~/ 100).toString(),
    ),
  );
  final categoryDao = ref.read(categoryDaoProvider);

  String categoryName = 'Not set';
  if (recurring.categoryId != null && recurring.categoryId!.isNotEmpty) {
    final cat = await categoryDao.getCategoryById(recurring.categoryId!);
    if (cat != null) categoryName = cat.name;
  }

  if (!context.mounted) return;

  final projectedNextDate = projectNextRecurringDate(recurring);
  final dateFmt = DateFormat('d MMM yyyy');
  final shortDateFmt = DateFormat('d MMM');

  await showSpringSheet(
    context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final isCustomAmount = amountCents != defaultAmountCents;
          final isAlreadyPartial = isPartiallyPaid(recurring);
          final isUnderFullCycle =
              amountCents > 0 &&
              (recurring.currentPeriodPaid + amountCents) < recurring.amount;
          final willCompleteCycle =
              completeCycle ||
              (recurring.currentPeriodPaid + amountCents) >= recurring.amount;
          final isPartialEntry = amountCents > 0 && !willCompleteCycle;
          final remainingAfter =
              (recurring.amount - recurring.currentPeriodPaid - amountCents)
                  .clamp(0, recurring.amount);
          final headerAccent = isIncome
              ? context.appColors.incomeColor
              : theme.colorScheme.primary;
          final now = DateTime.now();
          final isToday =
              paymentDate.year == now.year &&
              paymentDate.month == now.month &&
              paymentDate.day == now.day;
          final paymentDateLabel = isToday
              ? 'Today, ${shortDateFmt.format(paymentDate)}'
              : dateFmt.format(paymentDate);

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: DraggableScrollableSheet(
              initialChildSize: 0.74,
              maxChildSize: 0.94,
              minChildSize: 0.48,
              expand: false,
              builder: (ctx, scrollController) => ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppTheme.radiusDialog),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppTheme.radiusDialog),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Drag handle
                      Padding(
                        padding: const EdgeInsets.only(top: kSpacing8),
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.2,
                            ),
                            borderRadius: BorderRadius.circular(kSpacing2),
                          ),
                        ),
                      ),
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          kSpacing20,
                          kSpacing16,
                          kSpacing20,
                          kSpacing12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(kSpacing8),
                              decoration: BoxDecoration(
                                color: headerAccent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusCompact,
                                ),
                              ),
                              child: Icon(
                                isIncome
                                    ? PesaFlowIcons.income
                                    : PesaFlowIcons.payment,
                                color: headerAccent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: kSpacing12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isIncome
                                        ? 'Settle Payday'
                                        : 'Mark Bill Paid',
                                    style: context.ts(
                                      20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    isIncome
                                        ? 'Record scheduled income receipt'
                                        : 'Record scheduled bill payment',
                                    style: context.ts(
                                      12,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 0.5,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.08,
                        ),
                      ),
                      // Scrollable content
                      Flexible(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(kSpacing20),
                          children: [
                            // ── Receipt card ──
                            Container(
                              padding: const EdgeInsets.all(kSpacing16),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusCard,
                                ),
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              recurring.description ??
                                                  'Recurring ${recurring.type}',
                                              style: context.ts(
                                                16,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: kSpacing2),
                                            Text(
                                              '$categoryName • $accountName',
                                              style: context.ts(
                                                11,
                                                color: theme
                                                    .colorScheme
                                                    .onSurface
                                                    .withValues(alpha: 0.55),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: kSpacing8,
                                          vertical: kSpacing4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: headerAccent.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            AppTheme.radiusPill,
                                          ),
                                        ),
                                        child: Text(
                                          recurring.frequency.toUpperCase(),
                                          style: context.ts(
                                            10,
                                            fontWeight: FontWeight.w700,
                                            color: headerAccent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: kSpacing16),
                                  if (isAlreadyPartial) ...[
                                    Container(
                                      padding: const EdgeInsets.all(kSpacing10),
                                      decoration: BoxDecoration(
                                        color: context.appColors.warningColor
                                            .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.radiusCompact,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Paid this cycle: ${CurrencyFormatter.formatCents(recurring.currentPeriodPaid)}',
                                                style: context.ts(
                                                  11,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface
                                                      .withValues(alpha: 0.75),
                                                ),
                                              ),
                                              Text(
                                                '${CurrencyFormatter.formatCents(defaultAmountCents)} left',
                                                style: context.ts(
                                                  11,
                                                  fontWeight: FontWeight.w700,
                                                  color: context
                                                      .appColors
                                                      .warningColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: kSpacing6),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: recurring.amount > 0
                                                  ? (recurring.currentPeriodPaid /
                                                            recurring.amount)
                                                        .clamp(0.0, 1.0)
                                                  : 0.0,
                                              minHeight: 5,
                                              backgroundColor: theme
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.08),
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    context
                                                        .appColors
                                                        .warningColor,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: kSpacing12),
                                  ],
                                  // ── Timeline Advance Preview ──
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: kSpacing12,
                                      vertical: kSpacing10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surface,
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusCompact,
                                      ),
                                      border: Border.all(
                                        color: theme.colorScheme.outlineVariant
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Current Cycle',
                                                style: context.ts(
                                                  10,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface
                                                      .withValues(alpha: 0.5),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: kSpacing2),
                                              Text(
                                                dateFmt.format(
                                                  recurring.nextDate,
                                                ),
                                                style: context.ts(
                                                  12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.all(
                                            kSpacing4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: headerAccent.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              AppTheme.squircleRadius(22),
                                            ),
                                          ),
                                          child: Icon(
                                            PesaFlowIcons.chevronRight,
                                            size: 14,
                                            color: headerAccent,
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                isPartialEntry
                                                    ? 'Remaining Balance'
                                                    : 'Next Cycle Due',
                                                style: context.ts(
                                                  10,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface
                                                      .withValues(alpha: 0.5),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: kSpacing2),
                                              Text(
                                                isPartialEntry
                                                    ? CurrencyFormatter.formatCents(
                                                        remainingAfter,
                                                      )
                                                    : projectedNextDate != null
                                                    ? dateFmt.format(
                                                        projectedNextDate,
                                                      )
                                                    : 'Final cycle',
                                                style: context.ts(
                                                  12,
                                                  fontWeight: FontWeight.w700,
                                                  color: isPartialEntry
                                                      ? context
                                                            .appColors
                                                            .warningColor
                                                      : headerAccent,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: kSpacing20),
                            // Payment Amount Section
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isIncome
                                      ? 'RECEIVED AMOUNT'
                                      : 'PAYMENT AMOUNT',
                                  style: context.ts(
                                    10,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                if (isCustomAmount)
                                  GestureDetector(
                                    onTap: () {
                                      PesaHaptics.light();
                                      amountCents = defaultAmountCents;
                                      amountController.text =
                                          ThousandsSeparatorInputFormatter.format(
                                            (defaultAmountCents ~/ 100)
                                                .toString(),
                                          );
                                      setSheetState(() {});
                                    },
                                    child: Text(
                                      'Reset (${CurrencyFormatter.formatCents(defaultAmountCents)})',
                                      style: context.ts(
                                        11,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: kSpacing8),
                            TextField(
                              controller: amountController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                ThousandsSeparatorInputFormatter(),
                              ],
                              style: context.ts(
                                22,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                              decoration: InputDecoration(
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.only(
                                    left: kSpacing14,
                                    right: kSpacing8,
                                    top: kSpacing12,
                                  ),
                                  child: Text(
                                    'TSh',
                                    style: context.ts(
                                      16,
                                      fontWeight: FontWeight.w700,
                                      color: headerAccent,
                                    ),
                                  ),
                                ),
                                filled: true,
                                fillColor: theme
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.4),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing16,
                                  vertical: kSpacing14,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outlineVariant
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                              ),
                              onChanged: (val) {
                                amountCents = CurrencyFormatter.parseToCents(
                                  val,
                                );
                                setSheetState(() {});
                              },
                            ),
                            if (isUnderFullCycle) ...[
                              const SizedBox(height: kSpacing12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing14,
                                  vertical: kSpacing10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  border: Border.all(
                                    color: context.appColors.warningColor
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            completeCycle
                                                ? 'Settle & advance cycle'
                                                : 'Partial payment',
                                            style: context.ts(
                                              13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: kSpacing2),
                                          Text(
                                            completeCycle
                                                ? 'Advances due date to next cycle even though amount is below ${CurrencyFormatter.formatCents(recurring.amount)}'
                                                : 'Keeps current cycle open with ${CurrencyFormatter.formatCents(remainingAfter)} remaining',
                                            style: context.ts(
                                              11,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: kSpacing8),
                                    CupertinoSwitch(
                                      value: completeCycle,
                                      activeTrackColor:
                                          theme.colorScheme.primary,
                                      onChanged: isProcessing
                                          ? null
                                          : (v) {
                                              PesaHaptics.selection();
                                              setSheetState(
                                                () => completeCycle = v,
                                              );
                                            },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: kSpacing12),
                            // Payment date picker chip
                            InkWell(
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusCard,
                              ),
                              onTap: isProcessing
                                  ? null
                                  : () async {
                                      PesaHaptics.selection();
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: paymentDate,
                                        firstDate: DateTime(2020),
                                        lastDate: DateTime.now().add(
                                          const Duration(days: 30),
                                        ),
                                      );
                                      if (picked != null) {
                                        final nowTime = DateTime.now();
                                        setSheetState(() {
                                          paymentDate = DateTime(
                                            picked.year,
                                            picked.month,
                                            picked.day,
                                            nowTime.hour,
                                            nowTime.minute,
                                          );
                                        });
                                      }
                                    },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing14,
                                  vertical: kSpacing12,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      PesaFlowIcons.calendar,
                                      size: 16,
                                      color: headerAccent,
                                    ),
                                    const SizedBox(width: kSpacing10),
                                    Text(
                                      isIncome ? 'Received on' : 'Paid on',
                                      style: context.ts(
                                        13,
                                        fontWeight: FontWeight.w500,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      paymentDateLabel,
                                      style: context.ts(
                                        13,
                                        fontWeight: FontWeight.w700,
                                        color: headerAccent,
                                      ),
                                    ),
                                    const SizedBox(width: kSpacing4),
                                    Icon(
                                      PesaFlowIcons.chevronRight,
                                      size: 16,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.4),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: kSpacing12),
                            // Balance adjustment toggle card
                            Container(
                              padding: const EdgeInsets.all(kSpacing14),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusCard,
                                ),
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(kSpacing8),
                                    decoration: BoxDecoration(
                                      color:
                                          (adjustBalance
                                                  ? context
                                                        .appColors
                                                        .incomeColor
                                                  : theme.colorScheme.onSurface)
                                              .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.squircleRadius(34),
                                      ),
                                    ),
                                    child: Icon(
                                      PesaFlowIcons.wallet,
                                      size: 18,
                                      color: adjustBalance
                                          ? context.appColors.incomeColor
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(width: kSpacing12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isIncome
                                              ? 'Add to $accountName'
                                              : 'Deduct from $accountName',
                                          style: context.ts(
                                            14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: kSpacing2),
                                        Text(
                                          adjustBalance
                                              ? (isIncome
                                                    ? 'Records transaction and increases account balance'
                                                    : 'Records transaction and reduces account balance')
                                              : 'Logs transaction without modifying account balance',
                                          style: context.ts(
                                            11,
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  CupertinoSwitch(
                                    value: adjustBalance,
                                    activeTrackColor: theme.colorScheme.primary,
                                    onChanged: isProcessing
                                        ? null
                                        : (v) {
                                            PesaHaptics.selection();
                                            setSheetState(
                                              () => adjustBalance = v,
                                            );
                                          },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Bottom actions
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          kSpacing20,
                          kSpacing12,
                          kSpacing20,
                          kSpacing24,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                onPressed: isProcessing || amountCents <= 0
                                    ? null
                                    : () async {
                                        setSheetState(
                                          () => isProcessing = true,
                                        );
                                        try {
                                          await _confirmMarkPaid(
                                            context: context,
                                            ref: ref,
                                            repo: repo,
                                            recurring: recurring,
                                            deductBalance: adjustBalance,
                                            amountCents: amountCents,
                                            paidAt: paymentDate,
                                            completeCycle: completeCycle,
                                          );
                                          if (context.mounted) {
                                            context.pop();
                                          }
                                        } catch (e) {
                                          setSheetState(
                                            () => isProcessing = false,
                                          );
                                          if (context.mounted) {
                                            CustomToast.show(
                                              context,
                                              message:
                                                  'Failed to mark payment: $e',
                                              type: ToastType.error,
                                            );
                                          }
                                        }
                                      },
                                child: Text(
                                  isProcessing
                                      ? 'Processing…'
                                      : amountCents > 0
                                      ? (!willCompleteCycle
                                            ? (isIncome
                                                  ? 'Record Partial Receipt of ${CurrencyFormatter.formatCents(amountCents)}'
                                                  : 'Record Partial Payment of ${CurrencyFormatter.formatCents(amountCents)}')
                                            : (isIncome
                                                  ? 'Confirm Receipt of ${CurrencyFormatter.formatCents(amountCents)}'
                                                  : 'Confirm Payment of ${CurrencyFormatter.formatCents(amountCents)}'))
                                      : 'Enter an amount',
                                ),
                              ),
                            ),
                            const SizedBox(height: kSpacing10),
                            Row(
                              children: [
                                if (projectedNextDate != null) ...[
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: OutlinedButton(
                                        onPressed: isProcessing
                                            ? null
                                            : () async {
                                                setSheetState(
                                                  () => isProcessing = true,
                                                );
                                                try {
                                                  PesaHaptics.medium();
                                                  await repo.markAsProcessed(
                                                    recurring.id,
                                                    projectedNextDate,
                                                  );
                                                  if (context.mounted) {
                                                    CustomToast.show(
                                                      context,
                                                      message:
                                                          'Cycle skipped • Next due ${shortDateFmt.format(projectedNextDate)}',
                                                      type: ToastType.info,
                                                    );
                                                    context.pop();
                                                  }
                                                } catch (e) {
                                                  setSheetState(
                                                    () => isProcessing = false,
                                                  );
                                                  if (context.mounted) {
                                                    CustomToast.show(
                                                      context,
                                                      message:
                                                          'Failed to skip cycle: $e',
                                                      type: ToastType.error,
                                                    );
                                                  }
                                                }
                                              },
                                        child: const Text('Skip Cycle'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: kSpacing10),
                                ],
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: OutlinedButton(
                                      onPressed: isProcessing
                                          ? null
                                          : () => context.pop(),
                                      child: Text(context.l10n.cancel_2),
                                    ),
                                  ),
                                ),
                              ],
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
      );
    },
  );
}

Future<void> _confirmMarkPaid({
  required BuildContext context,
  required WidgetRef ref,
  required RecurringTransactionRepository repo,
  required RecurringTransaction recurring,
  required bool deductBalance,
  required int amountCents,
  required DateTime paidAt,
  bool completeCycle = false,
}) async {
  final resolvedTrackerId =
      recurring.trackerId ?? ref.read(activeTrackerIdProvider);

  String resolvedCategoryId = recurring.categoryId ?? '';
  if (resolvedCategoryId.isEmpty) {
    final categories = await ref.read(categoriesFutureProvider.future);
    final match = categories
        .where((c) => c.type.toLowerCase() == recurring.type.toLowerCase())
        .firstOrNull;
    resolvedCategoryId =
        match?.id ?? (categories.isNotEmpty ? categories.first.id : '');
  }

  final transaction = Transaction(
    id: const Uuid().v4(),
    accountId: recurring.accountId,
    categoryId: resolvedCategoryId,
    amount: amountCents,
    type: recurring.type,
    description: recurring.description ?? 'Recurring ${recurring.type}',
    source: 'manual',
    trackerId: resolvedTrackerId,
    createdAt: paidAt,
    updatedAt: DateTime.now(),
  );

  await repo.recordMarkedPayment(
    transaction: transaction,
    recurringId: recurring.id,
    amount: amountCents,
    paidAt: paidAt,
    deductBalance: deductBalance,
    completeCycle: completeCycle,
  );

  ref.invalidate(monthlyTotalsProvider);
  ref.invalidate(budgetProgressProvider);

  final isIncome = recurring.type.toLowerCase() == 'income';
  final isPartial =
      !completeCycle &&
      (recurring.currentPeriodPaid + amountCents) < recurring.amount;
  final remainingAfter =
      (recurring.amount - recurring.currentPeriodPaid - amountCents).clamp(
        0,
        recurring.amount,
      );

  if (context.mounted) {
    CustomToast.show(
      context,
      message: isPartial
          ? 'Partial ${isIncome ? 'receipt' : 'payment'} recorded • ${CurrencyFormatter.formatCents(remainingAfter)} left'
          : (isIncome ? 'Payday settled & recorded' : 'Bill payment recorded'),
      type: ToastType.success,
    );
  }
}
