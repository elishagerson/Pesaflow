import 'package:pesaflow/presentation/common/widgets/motion/pesa_spinner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/repositories/account_repository.dart';
import 'package:pesaflow/data/repositories/category_repository.dart';
import 'package:pesaflow/data/repositories/loan_repository.dart';
import 'package:pesaflow/data/repositories/settings_repository.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/track_ring.dart';

import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/presentation/common/widgets/milestone_celebration.dart';

class LoanProgressRing extends StatelessWidget {
  final Loan loan;
  final int remainingCents;

  const LoanProgressRing({
    super.key,
    required this.loan,
    required this.remainingCents,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final totalInstallments = loan.totalInstallments ?? 0;
    final paidInstallments = loan.paidInstallments ?? 0;
    final totalAmount = loan.amount;
    final paidAmount = totalAmount - remainingCents;
    final paidFraction = totalAmount > 0
        ? (paidAmount / totalAmount).clamp(0.0, 1.0)
        : 0.0;

    return Row(
      children: [
        SizedBox(
          width: 72,
          height: 72,
          child: TrackRing(
            value: paidFraction,
            size: 72,
            thickness: 5,
            color: context.appColors.incomeColor,
            trackColor: onSurface.withValues(alpha: 0.14),
            child: Text(
              '${(paidFraction * 100).round()}%',
              style: context.ts(12, fontWeight: FontWeight.w700, tabular: true),
            ),
          ),
        ),
        const SizedBox(width: kSpacing16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Paid',
                    style: context.ts(12, color: context.appColors.textMedium),
                  ),
                  Text(
                    CurrencyFormatter.formatCents(paidAmount),
                    style: context.ts(
                      12,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.incomeColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: kSpacing4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Remaining',
                    style: context.ts(12, color: context.appColors.textMedium),
                  ),
                  Text(
                    CurrencyFormatter.formatCents(remainingCents),
                    style: context.ts(
                      12,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.expenseColor,
                    ),
                  ),
                ],
              ),
              if (totalInstallments > 0) ...[
                const SizedBox(height: kSpacing4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Installments',
                      style: context.ts(
                        12,
                        color: context.appColors.textMedium,
                      ),
                    ),
                    Text(
                      '$paidInstallments/$totalInstallments',
                      style: context.ts(12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class LoanPayoffSimulatorCard extends StatelessWidget {
  final Loan loan;
  final int paymentCents;

  const LoanPayoffSimulatorCard({
    super.key,
    required this.loan,
    required this.paymentCents,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final totalAmount = loan.amount;
    final currentRemaining = loan.remaining;
    final currentPaid = (totalAmount - currentRemaining).clamp(0, totalAmount);
    final projectedPaid = (currentPaid + paymentCents).clamp(0, totalAmount);
    final projectedRemaining = (totalAmount - projectedPaid).clamp(
      0,
      totalAmount,
    );

    final currentFraction = totalAmount > 0
        ? (currentPaid / totalAmount).clamp(0.0, 1.0)
        : 0.0;
    final projectedFraction = totalAmount > 0
        ? (projectedPaid / totalAmount).clamp(0.0, 1.0)
        : 0.0;
    final isFullPayoff = paymentCents > 0 && projectedRemaining == 0;

    return Container(
      padding: const EdgeInsets.all(kSpacing16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: isFullPayoff
              ? context.appColors.incomeColor.withValues(alpha: 0.4)
              : onSurface.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'REPAYMENT STATUS',
                style: context.ts(
                  10,
                  fontWeight: FontWeight.w700,
                  color: context.appColors.textMedium,
                  letterSpacing: 0.5,
                ),
              ),
              if (paymentCents > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpacing8,
                    vertical: kSpacing2,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (isFullPayoff
                                ? context.appColors.incomeColor
                                : theme.colorScheme.primary)
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  ),
                  child: Text(
                    isFullPayoff
                        ? 'FULL PAYOFF'
                        : '+${((projectedFraction - currentFraction) * 100).round()}% JUMP',
                    style: context.ts(
                      10,
                      fontWeight: FontWeight.w700,
                      color: isFullPayoff
                          ? context.appColors.incomeColor
                          : theme.colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: kSpacing12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: Container(
              height: 8,
              width: double.infinity,
              color: onSurface.withValues(alpha: 0.08),
              child: Stack(
                children: [
                  FractionallySizedBox(
                    widthFactor: projectedFraction,
                    child: Container(
                      color: context.appColors.incomeColor.withValues(
                        alpha: 0.4,
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: currentFraction,
                    child: Container(color: context.appColors.incomeColor),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: kSpacing12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Paid: ${(currentFraction * 100).round()}%',
                    style: context.ts(11, color: context.appColors.textMedium),
                  ),
                  const SizedBox(height: kSpacing2),
                  Text(
                    CurrencyFormatter.formatCents(currentPaid),
                    style: context.ts(
                      13,
                      fontWeight: FontWeight.w700,
                      color: context.appColors.incomeColor,
                    ),
                  ),
                ],
              ),
              if (paymentCents > 0) ...[
                Icon(
                  PesaFlowIcons.chevronRight,
                  size: 16,
                  color: onSurface.withValues(alpha: 0.3),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isFullPayoff ? 'Remaining: TSh 0' : 'New Remaining',
                      style: context.ts(
                        11,
                        color: context.appColors.textMedium,
                      ),
                    ),
                    const SizedBox(height: kSpacing2),
                    Text(
                      CurrencyFormatter.formatCents(projectedRemaining),
                      style: context.ts(
                        13,
                        fontWeight: FontWeight.w700,
                        color: isFullPayoff
                            ? context.appColors.incomeColor
                            : context.appColors.expenseColor,
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Remaining',
                      style: context.ts(
                        11,
                        color: context.appColors.textMedium,
                      ),
                    ),
                    const SizedBox(height: kSpacing2),
                    Text(
                      CurrencyFormatter.formatCents(currentRemaining),
                      style: context.ts(
                        13,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.expenseColor,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class QuickAmountChip extends StatelessWidget {
  final String label;
  final int amount;
  final bool isActive;
  final VoidCallback onTap;

  const QuickAmountChip({
    super.key,
    required this.label,
    required this.amount,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionTokens.durationExit,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: kSpacing10),
          decoration: BoxDecoration(
            color: isActive
                ? context.appColors.incomeColor.withValues(alpha: 0.15)
                : onSurface.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppTheme.radiusInput),
            border: Border.all(
              color: isActive
                  ? context.appColors.incomeColor.withValues(alpha: 0.5)
                  : onSurface.withValues(alpha: 0.07),
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: context.ts(
                  13,
                  fontWeight: FontWeight.w700,
                  color: isActive
                      ? context.appColors.incomeColor
                      : onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: kSpacing2),
              Text(
                CurrencyFormatter.formatCents(amount),
                style: context.ts(
                  10,
                  fontWeight: FontWeight.w500,
                  color: context.appColors.textMedium,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showPaymentSheet(BuildContext context, WidgetRef ref, Loan loan) {
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();
  final theme = Theme.of(context);
  final onSurface = theme.colorScheme.onSurface;
  final remainingCents = loan.remaining;

  showSpringSheet(
    context,
    isScrollControlled: true,
    builder: (sheetContext) {
      String? selectedAccountId;
      bool sheetIsProcessing = false;

      int paymentAmount() =>
          CurrencyFormatter.parseToCents(amountController.text);

      void adjustAmount(int addTsh) {
        PesaHaptics.selection();
        final cur = paymentAmount();
        final newCents = cur + (addTsh * 100);
        amountController.text = ThousandsSeparatorInputFormatter.format(
          (newCents ~/ 100).toString(),
        );
      }

      return StatefulBuilder(
        builder: (context, setSheetState) {
          final canSubmit = paymentAmount() > 0 && selectedAccountId != null;

          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            minChildSize: 0.5,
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
                                    PesaFlowIcons.cash,
                                    color: context.appColors.incomeColor,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: kSpacing14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Make a Payment',
                                      style: context.ts(
                                        22,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: kSpacing2),
                                    Text(
                                      'Remaining: ${CurrencyFormatter.formatCents(remainingCents)}',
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
                              style: context.ts(10, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: kSpacing8),
                            _buildAmountField(
                              context: context,
                              theme: theme,
                              amountController: amountController,
                              paymentAmount: paymentAmount,
                              setSheetState: setSheetState,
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
                              style: context.ts(10, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: kSpacing8),
                            TextField(
                              controller: descriptionController,
                              textCapitalization: TextCapitalization.sentences,
                              style: context.ts(14, color: onSurface),
                              decoration: context.inputDecoration(
                                hintText: 'Add a note (optional)',
                                prefixIcon: Icon(
                                  PesaFlowIcons.edit,
                                  size: 20,
                                  color: onSurface.withValues(alpha: 0.32),
                                ),
                              ),
                            ),
                            const SizedBox(height: kSpacing24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'FROM ACCOUNT',
                                  style: context.ts(10, letterSpacing: 0.5),
                                ),
                                if (selectedAccountId != null)
                                  GestureDetector(
                                    onTap: () => setSheetState(
                                      () => selectedAccountId = null,
                                    ),
                                    child: Text(
                                      'Clear',
                                      style: context.ts(
                                        12,
                                        color: context.appColors.expenseColor
                                            .withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: kSpacing8),
                            FutureBuilder<List<Account>>(
                              future: ref
                                  .read(accountRepositoryProvider)
                                  .getAllAccounts(),
                              builder: (context, snapshot) {
                                final accounts = snapshot.data ?? [];
                                if (accounts.isEmpty) {
                                  return Container(
                                    padding: const EdgeInsets.all(kSpacing16),
                                    decoration: BoxDecoration(
                                      color: context.appColors.expenseColor
                                          .withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusCard,
                                      ),
                                      border: Border.all(
                                        color: context.appColors.expenseColor
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          PesaFlowIcons.warning,
                                          size: 18,
                                          color: context.appColors.expenseColor,
                                        ),
                                        const SizedBox(width: kSpacing10),
                                        Text(
                                          'No accounts available. Create one first.',
                                          style: context.ts(
                                            12,
                                            color: context
                                                .appColors
                                                .expenseColor
                                                .withValues(alpha: 0.9),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                return Column(
                                  children: accounts.map((account) {
                                    final isSelected =
                                        account.id == selectedAccountId;
                                    final balanceCents = account.balance;
                                    final hasFunds =
                                        balanceCents >= paymentAmount();
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: kSpacing8,
                                      ),
                                      child: GestureDetector(
                                        onTap: () => setSheetState(
                                          () => selectedAccountId = account.id,
                                        ),
                                        child: AnimatedContainer(
                                          duration: MotionTokens.durationExit,
                                          curve: Curves.easeOutCubic,
                                          padding: const EdgeInsets.all(
                                            kSpacing14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? context.appColors.incomeColor
                                                      .withValues(alpha: 0.12)
                                                : theme.colorScheme.surface,
                                            borderRadius: BorderRadius.circular(
                                              AppTheme.radiusCard,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? context
                                                        .appColors
                                                        .incomeColor
                                                        .withValues(alpha: 0.5)
                                                  : onSurface.withValues(
                                                      alpha: 0.07,
                                                    ),
                                              width: isSelected ? 1.5 : 1,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isSelected
                                                      ? context
                                                            .appColors
                                                            .incomeColor
                                                            .withValues(
                                                              alpha: 0.2,
                                                            )
                                                      : onSurface.withValues(
                                                          alpha: 0.05,
                                                        ),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AppTheme.squircleRadius(
                                                          36,
                                                        ),
                                                      ),
                                                ),
                                                child: Icon(
                                                  isSelected
                                                      ? PesaFlowIcons.success
                                                      : PesaFlowIcons.wallet,
                                                  size: 20,
                                                  color: isSelected
                                                      ? context
                                                            .appColors
                                                            .incomeColor
                                                      : onSurface.withValues(
                                                          alpha: 0.55,
                                                        ),
                                                ),
                                              ),
                                              const SizedBox(width: kSpacing12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      account.name,
                                                      style: theme
                                                          .textTheme
                                                          .bodyMedium!
                                                          .copyWith(
                                                            color: isSelected
                                                                ? context
                                                                      .appColors
                                                                      .incomeColor
                                                                : onSurface,
                                                          ),
                                                    ),
                                                    const SizedBox(
                                                      height: kSpacing2,
                                                    ),
                                                    Row(
                                                      children: [
                                                        Text(
                                                          'Balance: ${CurrencyFormatter.formatCents(balanceCents)}',
                                                          style: theme
                                                              .textTheme
                                                              .labelMedium!
                                                              .copyWith(
                                                                color: onSurface
                                                                    .withValues(
                                                                      alpha:
                                                                          0.38,
                                                                    ),
                                                              ),
                                                        ),
                                                        if (selectedAccountId !=
                                                                null &&
                                                            !hasFunds &&
                                                            paymentAmount() >
                                                                0) ...[
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      kSpacing6,
                                                                  vertical:
                                                                      kSpacing2,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: context
                                                                  .appColors
                                                                  .expenseColor
                                                                  .withValues(
                                                                    alpha: 0.12,
                                                                  ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    4,
                                                                  ),
                                                            ),
                                                            child: Text(
                                                              'Insufficient',
                                                              style: theme
                                                                  .extension<
                                                                    AppTypographyTheme
                                                                  >()!
                                                                  .labelMicro
                                                                  .copyWith(
                                                                    color: Color(
                                                                      0xFFE53935,
                                                                    ),
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (isSelected)
                                                Container(
                                                  padding: const EdgeInsets.all(
                                                    4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: context
                                                        .appColors
                                                        .incomeColor
                                                        .withValues(
                                                          alpha: 0.15,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          AppTheme.squircleRadius(
                                                            24,
                                                          ),
                                                        ),
                                                  ),
                                                  child: Icon(
                                                    PesaFlowIcons.check,
                                                    size: 16,
                                                    color: context
                                                        .appColors
                                                        .incomeColor,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                            const SizedBox(height: kSpacing24),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: AnimatedContainer(
                                duration: MotionTokens.durationNormal,
                                curve: Curves.easeOutCubic,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  boxShadow: canSubmit
                                      ? [
                                          BoxShadow(
                                            color: context.appColors.incomeColor
                                                .withValues(alpha: 0.3),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ]
                                      : [],
                                ),
                                child: ElevatedButton(
                                  onPressed: canSubmit && !sheetIsProcessing
                                      ? () async {
                                          final desc = descriptionController
                                              .text
                                              .trim();
                                          setSheetState(() {
                                            sheetIsProcessing = true;
                                          });
                                          final success = await processPayment(
                                            context: context,
                                            ref: ref,
                                            loan: loan,
                                            amount: paymentAmount(),
                                            description: desc.isNotEmpty
                                                ? desc
                                                : 'Manual loan payment',
                                            accountId: selectedAccountId!,
                                          );
                                          if (success) {
                                            if (sheetContext.mounted) {
                                              CustomToast.show(
                                                sheetContext,
                                                message: 'Payment recorded!',
                                                type: ToastType.success,
                                              );
                                              // Show celebration if loan is now fully paid
                                              if (remainingCents -
                                                      paymentAmount() <=
                                                  0) {
                                                MilestoneCelebration.show(
                                                  sheetContext,
                                                  goalName:
                                                      loan.description ??
                                                      'Loan',
                                                  amount: loan.amount / 100.0,
                                                );
                                              }
                                              if (sheetContext.mounted) {
                                                Navigator.of(sheetContext)
                                                    .pop();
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
                                    foregroundColor:
                                        theme.colorScheme.onPrimary,
                                    disabledBackgroundColor: onSurface
                                        .withValues(alpha: 0.05),
                                    disabledForegroundColor: onSurface
                                        .withValues(alpha: 0.25),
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
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if (paymentAmount() > 0 &&
                                                selectedAccountId != null)
                                              Icon(
                                                PesaFlowIcons.lock,
                                                size: 16,
                                                color: context
                                                    .appColors
                                                    .onBgColor
                                                    .withValues(alpha: 0.8),
                                              ),
                                            if (paymentAmount() > 0 &&
                                                selectedAccountId != null)
                                              const SizedBox(width: kSpacing8),
                                            Text(
                                              paymentAmount() <= 0
                                                  ? 'Enter an amount'
                                                  : selectedAccountId == null
                                                  ? 'Select an account'
                                                  : 'Pay ${CurrencyFormatter.formatCents(paymentAmount())}',
                                              style: theme
                                                  .textTheme
                                                  .titleMedium!
                                                  .copyWith(
                                                    fontWeight: FontWeight.bold,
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

Widget _buildAmountField({
  required BuildContext context,
  required ThemeData theme,
  required TextEditingController amountController,
  required int Function() paymentAmount,
  required StateSetter setSheetState,
}) {
  final onSurface = theme.colorScheme.onSurface;
  return Container(
    decoration: BoxDecoration(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      border: Border.all(color: onSurface.withValues(alpha: 0.07)),
    ),
    padding: const EdgeInsets.symmetric(
      horizontal: kSpacing16,
      vertical: kSpacing4,
    ),
    child: Row(
      children: [
        Text(
          'TSh',
          style: context.ts(
            16,
            fontWeight: FontWeight.w600,
            color: context.appColors.textMedium,
          ),
        ),
        const SizedBox(width: kSpacing12),
        Expanded(
          child: TextField(
            controller: amountController,
            keyboardType: TextInputType.number,
            autofocus: true,
            inputFormatters: [ThousandsSeparatorInputFormatter()],
            style: context.ts(
              28,
              fontWeight: FontWeight.bold,
              color: onSurface,
            ),
            decoration: context.inputDecoration(hintText: 'Enter amount'),
            onChanged: (val) {
              setSheetState(() {});
            },
          ),
        ),
        if (paymentAmount() > 0)
          GestureDetector(
            onTap: () {
              amountController.clear();
              setSheetState(() {});
            },
            child: Container(
              padding: const EdgeInsets.all(kSpacing4),
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(
                  AppTheme.squircleRadius(26),
                ),
              ),
              child: Icon(
                PesaFlowIcons.close,
                size: 18,
                color: onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
      ],
    ),
  );
}

Future<bool> processPayment({
  required BuildContext context,
  required WidgetRef ref,
  required Loan loan,
  required int amount,
  required String description,
  required String accountId,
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
      accountId: accountId,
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
