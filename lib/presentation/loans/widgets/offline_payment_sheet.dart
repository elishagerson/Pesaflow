import 'package:pesaflow/presentation/common/widgets/motion/pesa_spinner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/repositories/category_repository.dart';
import 'package:pesaflow/data/repositories/loan_repository.dart';
import 'package:pesaflow/data/repositories/settings_repository.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';

import 'payment_sheet.dart';

import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';

void showOfflinePaymentSheet(BuildContext context, WidgetRef ref, Loan loan) {
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();
  final theme = Theme.of(context);
  final onSurface = theme.colorScheme.onSurface;
  final remainingCents = loan.remaining;

  showSpringSheet(
    context,
    isScrollControlled: true,
    builder: (sheetContext) {
      bool sheetIsProcessing = false;

      int paymentAmount() =>
          CurrencyFormatter.parseToCents(amountController.text);

      return StatefulBuilder(
        builder: (context, setSheetState) {
          final canSubmit = paymentAmount() > 0;

          void adjustAmount(int addTsh) {
            PesaHaptics.selection();
            final cur = paymentAmount();
            final newCents = cur + (addTsh * 100);
            amountController.text = ThousandsSeparatorInputFormatter.format(
              (newCents ~/ 100).toString(),
            );
          }

          return DraggableScrollableSheet(
            initialChildSize: 0.68,
            maxChildSize: 0.90,
            minChildSize: 0.45,
            expand: false,
            builder: (ctx, scrollController) => Container(
              color: theme.colorScheme.surface,
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  const SizedBox(height: kSpacing12),
                  Expanded(
                    child: RawScrollbar(
                      controller: scrollController,
                      child: SingleChildScrollView(
                        controller: scrollController,
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          kSpacing20,
                          0,
                          kSpacing20,
                          kSpacing24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(kSpacing10),
                                  decoration: BoxDecoration(
                                    color: context.appColors.incomeColor
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.squircleRadius(42),
                                    ),
                                  ),
                                  child: Icon(
                                    PesaFlowIcons.transactions,
                                    color: context.appColors.incomeColor,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: kSpacing14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Record Offline Payment',
                                      style: context.ts(
                                        22,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: kSpacing2),
                                    Text(
                                      'No wallet account will be affected',
                                      style: context.ts(
                                        12,
                                        color: context.appColors.textMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: kSpacing20),
                            LoanPayoffSimulatorCard(
                              loan: loan,
                              paymentCents: paymentAmount(),
                            ),
                            const SizedBox(height: kSpacing20),
                            Text(
                              'PAYMENT AMOUNT',
                              style: context.ts(11, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: kSpacing8),
                            TextField(
                              controller: amountController,
                              keyboardType: TextInputType.number,
                              autofocus: true,
                              inputFormatters: [
                                ThousandsSeparatorInputFormatter(),
                              ],
                              style: context.ts(
                                28,
                                fontWeight: FontWeight.bold,
                                color: onSurface,
                              ),
                              decoration: context.inputDecoration(
                                hintText: 'Enter amount',
                                prefixText: 'TSh ',
                                suffixIcon: paymentAmount() > 0
                                    ? GestureDetector(
                                        onTap: () {
                                          amountController.clear();
                                          setSheetState(() {});
                                        },
                                        child: Container(
                                          margin: const EdgeInsets.all(
                                            kSpacing8,
                                          ),
                                          padding: const EdgeInsets.all(
                                            kSpacing4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: onSurface.withValues(
                                              alpha: 0.07,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              AppTheme.squircleRadius(26),
                                            ),
                                          ),
                                          child: Icon(
                                            PesaFlowIcons.close,
                                            size: 18,
                                            color: onSurface.withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                        ),
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing16,
                                  vertical: kSpacing16,
                                ),
                              ),
                              onChanged: (val) {
                                setSheetState(() {});
                              },
                            ),
                            const SizedBox(height: kSpacing10),
                            // Quick Increment Pills
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ...[50000, 100000, 500000, 1000000].map((
                                    tsh,
                                  ) {
                                    final label = tsh >= 1000000
                                        ? '+${tsh ~/ 1000000}M'
                                        : '+${tsh ~/ 1000}K';
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        right: kSpacing8,
                                      ),
                                      child: InkWell(
                                        onTap: () {
                                          adjustAmount(tsh);
                                          setSheetState(() {});
                                        },
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: kSpacing10,
                                            vertical: kSpacing5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme
                                                .colorScheme
                                                .surfaceContainerHighest
                                                .withValues(alpha: 0.4),
                                            borderRadius: BorderRadius.circular(
                                              AppTheme.radiusPill,
                                            ),
                                            border: Border.all(
                                              color: theme
                                                  .colorScheme
                                                  .outlineVariant
                                                  .withValues(alpha: 0.20),
                                            ),
                                          ),
                                          child: Text(
                                            label,
                                            style: context.ts(
                                              11,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  theme.colorScheme.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  if (amountController.text.isNotEmpty)
                                    InkWell(
                                      onTap: () {
                                        PesaHaptics.light();
                                        amountController.clear();
                                        setSheetState(() {});
                                      },
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusPill,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: kSpacing10,
                                          vertical: kSpacing5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.error
                                              .withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(
                                            AppTheme.radiusPill,
                                          ),
                                          border: Border.all(
                                            color: theme.colorScheme.error
                                                .withValues(alpha: 0.25),
                                          ),
                                        ),
                                        child: Text(
                                          'Clear',
                                          style: context.ts(
                                            11,
                                            fontWeight: FontWeight.w600,
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: kSpacing12),
                            Row(
                              children: [
                                QuickAmountChip(
                                  label: '25%',
                                  amount: (remainingCents * 0.25).round(),
                                  isActive:
                                      paymentAmount() ==
                                      (remainingCents * 0.25).round(),
                                  onTap: () {
                                    amountController.text =
                                        ThousandsSeparatorInputFormatter.format(
                                          ((remainingCents * 0.25).round() /
                                                  100)
                                              .toStringAsFixed(0),
                                        );
                                    amountController
                                        .selection = TextSelection.fromPosition(
                                      TextPosition(
                                        offset: amountController.text.length,
                                      ),
                                    );
                                    setSheetState(() {});
                                  },
                                ),
                                const SizedBox(width: kSpacing8),
                                QuickAmountChip(
                                  label: '50%',
                                  amount: (remainingCents * 0.5).round(),
                                  isActive:
                                      paymentAmount() ==
                                      (remainingCents * 0.5).round(),
                                  onTap: () {
                                    amountController.text =
                                        ThousandsSeparatorInputFormatter.format(
                                          ((remainingCents * 0.5).round() / 100)
                                              .toStringAsFixed(0),
                                        );
                                    amountController
                                        .selection = TextSelection.fromPosition(
                                      TextPosition(
                                        offset: amountController.text.length,
                                      ),
                                    );
                                    setSheetState(() {});
                                  },
                                ),
                                const SizedBox(width: kSpacing8),
                                QuickAmountChip(
                                  label: '75%',
                                  amount: (remainingCents * 0.75).round(),
                                  isActive:
                                      paymentAmount() ==
                                      (remainingCents * 0.75).round(),
                                  onTap: () {
                                    amountController.text =
                                        ThousandsSeparatorInputFormatter.format(
                                          ((remainingCents * 0.75).round() /
                                                  100)
                                              .toStringAsFixed(0),
                                        );
                                    amountController
                                        .selection = TextSelection.fromPosition(
                                      TextPosition(
                                        offset: amountController.text.length,
                                      ),
                                    );
                                    setSheetState(() {});
                                  },
                                ),
                                const SizedBox(width: kSpacing8),
                                QuickAmountChip(
                                  label: '100%',
                                  amount: remainingCents,
                                  isActive: paymentAmount() == remainingCents,
                                  onTap: () {
                                    amountController.text =
                                        ThousandsSeparatorInputFormatter.format(
                                          (remainingCents / 100)
                                              .toStringAsFixed(0),
                                        );
                                    amountController
                                        .selection = TextSelection.fromPosition(
                                      TextPosition(
                                        offset: amountController.text.length,
                                      ),
                                    );
                                    setSheetState(() {});
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: kSpacing24),
                            Text(
                              'MEMO',
                              style: context.ts(11, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: kSpacing8),
                            TextField(
                              controller: descriptionController,
                              textCapitalization: TextCapitalization.sentences,
                              style: context.ts(15, color: onSurface),
                              decoration: context.inputDecoration(
                                hintText: 'Add a note (optional)',
                                prefixIcon: Icon(
                                  PesaFlowIcons.edit,
                                  size: 20,
                                  color: onSurface.withValues(alpha: 0.32),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing16,
                                  vertical: kSpacing14,
                                ),
                              ),
                            ),
                            const SizedBox(height: kSpacing20),
                            Container(
                              padding: const EdgeInsets.all(kSpacing12),
                              decoration: BoxDecoration(
                                color: context.appColors.incomeColor.withValues(
                                  alpha: 0.05,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusInput,
                                ),
                                border: Border.all(
                                  color: context.appColors.incomeColor
                                      .withValues(alpha: 0.15),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    PesaFlowIcons.info,
                                    size: 16,
                                    color: context.appColors.incomeColor
                                        .withValues(alpha: 0.8),
                                  ),
                                  const SizedBox(width: kSpacing8),
                                  Expanded(
                                    child: Text(
                                      'This records the payment without deducting from any wallet account. Use this for cash or external payments.',
                                      style: context.ts(
                                        11,
                                        color: context.appColors.incomeColor
                                            .withValues(alpha: 0.8),
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: kSpacing24),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton(
                                onPressed: canSubmit && !sheetIsProcessing
                                    ? () async {
                                        final desc = descriptionController.text
                                            .trim();
                                        setSheetState(() {
                                          sheetIsProcessing = true;
                                        });
                                        final success =
                                            await processOfflinePayment(
                                              context: context,
                                              ref: ref,
                                              loan: loan,
                                              amount: paymentAmount(),
                                              description: desc.isNotEmpty
                                                  ? desc
                                                  : 'Offline loan payment',
                                            );
                                        if (success) {
                                          if (sheetContext.mounted) {
                                            CustomToast.show(
                                              sheetContext,
                                              message: 'Payment recorded!',
                                              type: ToastType.success,
                                            );
                                            if (sheetContext.mounted) {
                                              Navigator.of(sheetContext).pop();
                                            }
                                          }
                                        } else {
                                          setSheetState(() {
                                            sheetIsProcessing = false;
                                          });
                                        }
                                      }
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      context.appColors.incomeColor,
                                  foregroundColor: theme.colorScheme.onPrimary,
                                  disabledBackgroundColor: onSurface.withValues(
                                    alpha: 0.05,
                                  ),
                                  disabledForegroundColor: onSurface.withValues(
                                    alpha: 0.25,
                                  ),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: kSpacing14,
                                  ),
                                ),
                                child: sheetIsProcessing
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: PesaSpinner(
                                          size: 20,
                                          color: theme.colorScheme.onPrimary,
                                        ),
                                      )
                                    : Text(
                                        paymentAmount() <= 0
                                            ? 'Enter an amount'
                                            : 'Record ${CurrencyFormatter.formatCents(paymentAmount())}',
                                        style: context.ts(
                                          16,
                                          fontWeight: FontWeight.bold,
                                        ),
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
      );
    },
  );
}

Future<bool> processOfflinePayment({
  required BuildContext context,
  required WidgetRef ref,
  required Loan loan,
  required int amount,
  required String description,
}) async {
  try {
    final activeTrackerId =
        await ref
            .read(settingsRepositoryProvider)
            .getSetting('active_tracker_id') ??
        'default_personal';
    final loanCat = await ref
        .read(categoryRepositoryProvider)
        .resolveLoanPaymentCategory(loan.category);

    final txn = Transaction(
      id: const Uuid().v4(),
      accountId: null,
      categoryId: loanCat.id,
      trackerId: activeTrackerId,
      loanId: loan.id,
      amount: amount,
      type: 'expense',
      description: description,
      source: 'manual',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await ref
        .read(loanRepositoryProvider)
        .recordPaymentWithTransaction(
          transaction: txn,
          loanId: loan.id,
          paymentAmount: amount,
        );

    PesaHaptics.success();
    return true;
  } catch (e) {
    PesaHaptics.error();
    if (context.mounted) {
      CustomToast.show(
        context,
        message: 'Payment failed: $e',
        type: ToastType.error,
      );
    }
    return false;
  }
}
