import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';
import 'package:pesaflow/core/utils/icon_helpers.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/repositories/savings_goal_repository.dart';
import 'package:pesaflow/data/repositories/transaction_repository.dart';
import 'package:pesaflow/presentation/common/widgets/amount_text.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/presentation/common/widgets/motion/haptic_pattern.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pesaflow/presentation/common/widgets/staggered_animation.dart';
import 'package:pesaflow/presentation/common/widgets/modern_dialog.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';

import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/error_state.dart';
import 'package:go_router/go_router.dart';

class SavingsGoalDetailSheet extends ConsumerStatefulWidget {
  final SavingsGoal goal;
  const SavingsGoalDetailSheet({required this.goal, super.key});

  @override
  ConsumerState<SavingsGoalDetailSheet> createState() =>
      _SavingsGoalDetailSheetState();
}

class _SavingsGoalDetailSheetState
    extends ConsumerState<SavingsGoalDetailSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _selectedAccountId;
  bool _deductFromWallet = false;
  bool _isOperationLoading = false;

  int _calculateDaysRemaining(DateTime targetDate) {
    final diff = targetDate.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  Future<void> _handleContribution(bool isDeposit) async {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return;

    final amountCents = CurrencyFormatter.parseToCents(amountText);
    if (amountCents <= 0) return;

    setState(() => _isOperationLoading = true);

    try {
      final repo = ref.read(savingsGoalRepositoryProvider);
      final trackerId = ref.read(activeTrackerIdProvider);

      // Log virtual goal contribution
      final contributionAmount = isDeposit ? amountCents : -amountCents;

      await repo.addContribution(
        savingsGoalId: widget.goal.id,
        amount: contributionAmount,
        notes: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      );

      // If user checked wallet deduction, create a real transaction
      if (_deductFromWallet && _selectedAccountId != null) {
        final txRepo = ref.read(transactionRepositoryProvider);
        final categories = ref.watch(categoriesFutureProvider).value ?? [];
        if (categories.isEmpty) return;

        // Find Savings category or default category
        final savingsCategory = categories.firstWhere(
          (c) => c.name.toLowerCase() == 'savings' || c.icon == 'piggy-bank',
          orElse: () => categories.first,
        );

        final uuid = const Uuid();
        final tx = Transaction(
          id: uuid.v4(),
          accountId: _selectedAccountId!,
          categoryId: savingsCategory.id,
          trackerId: trackerId,
          amount: amountCents,
          type: isDeposit ? 'expense' : 'income',
          description: isDeposit
              ? 'Saved: ${widget.goal.name}'
              : 'Withdrawal: ${widget.goal.name}',
          source: 'manual',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        await txRepo.createTransaction(tx);

        // Invalidate transaction state
        ref.invalidate(recentTransactionsStreamProvider);
        ref.invalidate(filteredTransactionsStreamProvider);
        ref.invalidate(accountsStreamProvider);
        ref.invalidate(netWorthProvider);
      }

      // Invalidate savings goal state
      ref.invalidate(savingsGoalsStreamProvider);
      ref.invalidate(savingsGoalsTotalSavedProvider);

      if (mounted) {
        context.pop(); // pop amount modal
        if (isDeposit) {
          CustomToast.show(
            context,
            message:
                'Successfully deposited ${CurrencyFormatter.formatCents(amountCents)}!',
            type: ToastType.success,
          );
        } else {
          CustomToast.show(
            context,
            message:
                'Successfully withdrew ${CurrencyFormatter.formatCents(amountCents)}!',
            type: ToastType.error,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        CustomToast.show(context, message: 'Error: $e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _isOperationLoading = false);
    }
  }

  void _showAddMoneySheet(BuildContext context, bool isDeposit) {
    _amountController.clear();
    _noteController.clear();
    _deductFromWallet = false;
    _selectedAccountId = null;

    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    if (accounts.isNotEmpty) {
      _selectedAccountId = accounts.first.id;
    }

    showSpringSheet(
      context,
      isScrollControlled: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final onSurface = theme.colorScheme.onSurface;
        final accentColor = isDeposit
            ? context.appColors.incomeColor
            : context.appColors.expenseColor;

        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          expand: false,
          builder: (context, scrollController) => Container(
            color: theme.colorScheme.surface,
            child: StatefulBuilder(
              builder: (context, setModalState) {
                return Form(
                  key: _formKey,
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
                                // Header
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(kSpacing10),
                                      decoration: BoxDecoration(
                                        color: accentColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.squircleRadius(42),
                                        ),
                                      ),
                                      child: Icon(
                                        isDeposit
                                            ? PesaFlowIcons.savings
                                            : PesaFlowIcons.wallet,
                                        color: accentColor,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: kSpacing14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isDeposit
                                                ? 'Deposit Savings'
                                                : 'Withdraw Savings',
                                            style: context.ts(
                                              22,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: kSpacing2),
                                          Text(
                                            isDeposit
                                                ? 'Add money to your savings goal'
                                                : 'Take money out of your savings goal',
                                            style: context.ts(
                                              12,
                                              color: onSurface.withValues(
                                                alpha: 0.6,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: kSpacing24),

                                // Amount Entry
                                Text(
                                  'AMOUNT',
                                  style: context.ts(11, letterSpacing: 0.5),
                                ),
                                const SizedBox(height: kSpacing8),
                                Container(
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusCard,
                                    ),
                                    border: Border.all(
                                      color: onSurface.withValues(alpha: 0.07),
                                    ),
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
                                          color: accentColor,
                                        ),
                                      ),
                                      const SizedBox(width: kSpacing12),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _amountController,
                                          keyboardType: TextInputType.number,
                                          autofocus: true,
                                          inputFormatters: [
                                            ThousandsSeparatorInputFormatter(),
                                          ],
                                          validator: (v) {
                                            final val =
                                                CurrencyFormatter.parseToCents(
                                                  v ?? '',
                                                );
                                            if (val <= 0) {
                                              return 'Enter a valid amount';
                                            }
                                            return null;
                                          },
                                          style: theme.textTheme.headlineMedium!
                                              .copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: onSurface,
                                              ),
                                          decoration: context.inputDecoration(
                                            hintText: '0',
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: kSpacing16,
                                                  vertical: kSpacing12,
                                                ),
                                          ),
                                        ),
                                      ),
                                      if (_amountController.text.isNotEmpty)
                                        GestureDetector(
                                          onTap: () {
                                            _amountController.clear();
                                            setModalState(() {});
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(
                                              kSpacing4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: onSurface.withValues(
                                                alpha: 0.07,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppTheme.squircleRadius(26),
                                                  ),
                                            ),
                                            child: Icon(
                                              PesaFlowIcons.close,
                                              size: 18,
                                              color: onSurface.withValues(
                                                alpha: 0.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: kSpacing8),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _buildSheetPresetPill(
                                        label: '+10K',
                                        onTap: () {
                                          final cur =
                                              CurrencyFormatter.parseToCents(
                                                _amountController.text,
                                              );
                                          _amountController.text =
                                              ThousandsSeparatorInputFormatter
                                                  .format(
                                                    ((cur + 1000000) ~/ 100)
                                                        .toString(),
                                                  );
                                          setModalState(() {});
                                        },
                                        theme: theme,
                                      ),
                                      const SizedBox(width: kSpacing6),
                                      _buildSheetPresetPill(
                                        label: '+50K',
                                        onTap: () {
                                          final cur =
                                              CurrencyFormatter.parseToCents(
                                                _amountController.text,
                                              );
                                          _amountController.text =
                                              ThousandsSeparatorInputFormatter
                                                  .format(
                                                    ((cur + 5000000) ~/ 100)
                                                        .toString(),
                                                  );
                                          setModalState(() {});
                                        },
                                        theme: theme,
                                      ),
                                      const SizedBox(width: kSpacing6),
                                      _buildSheetPresetPill(
                                        label: '+100K',
                                        onTap: () {
                                          final cur =
                                              CurrencyFormatter.parseToCents(
                                                _amountController.text,
                                              );
                                          _amountController.text =
                                              ThousandsSeparatorInputFormatter
                                                  .format(
                                                    ((cur + 10000000) ~/ 100)
                                                        .toString(),
                                                  );
                                          setModalState(() {});
                                        },
                                        theme: theme,
                                      ),
                                      const SizedBox(width: kSpacing6),
                                      _buildSheetPresetPill(
                                        label: '+500K',
                                        onTap: () {
                                          final cur =
                                              CurrencyFormatter.parseToCents(
                                                _amountController.text,
                                              );
                                          _amountController.text =
                                              ThousandsSeparatorInputFormatter
                                                  .format(
                                                    ((cur + 50000000) ~/ 100)
                                                        .toString(),
                                                  );
                                          setModalState(() {});
                                        },
                                        theme: theme,
                                      ),
                                      if (isDeposit &&
                                          widget.goal.targetAmount >
                                              widget.goal.currentAmount) ...[
                                        const SizedBox(width: kSpacing6),
                                        _buildSheetPresetPill(
                                          label: 'Remaining Target',
                                          accentColor: accentColor,
                                          onTap: () {
                                            final remaining =
                                                widget.goal.targetAmount -
                                                widget.goal.currentAmount;
                                            _amountController.text =
                                                ThousandsSeparatorInputFormatter
                                                    .format(
                                                      (remaining ~/ 100)
                                                          .toString(),
                                                    );
                                            setModalState(() {});
                                          },
                                          theme: theme,
                                        ),
                                      ] else if (!isDeposit &&
                                          widget.goal.currentAmount > 0) ...[
                                        const SizedBox(width: kSpacing6),
                                        _buildSheetPresetPill(
                                          label: 'Full Balance',
                                          accentColor: accentColor,
                                          onTap: () {
                                            _amountController.text =
                                                ThousandsSeparatorInputFormatter
                                                    .format(
                                                      (widget.goal
                                                                  .currentAmount ~/
                                                              100)
                                                          .toString(),
                                                    );
                                            setModalState(() {});
                                          },
                                          theme: theme,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: kSpacing20),

                                // Note
                                Text(
                                  'MEMO',
                                  style: context.ts(11, letterSpacing: 0.5),
                                ),
                                const SizedBox(height: kSpacing8),
                                TextFormField(
                                  controller: _noteController,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  style: context.ts(15, color: onSurface),
                                  decoration: context.inputDecoration(
                                    hintText: 'Add an optional note (e.g. Salary bonus)',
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

                                // Wallet deduct toggle
                                Container(
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.radiusCard,
                                    ),
                                    border: Border.all(
                                      color: onSurface.withValues(alpha: 0.07),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: kSpacing16,
                                          vertical: kSpacing12,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    isDeposit
                                                        ? 'Deduct from Wallet'
                                                        : 'Refund to Wallet',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium!
                                                        .copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: onSurface,
                                                        ),
                                                  ),
                                                  const SizedBox(
                                                    height: kSpacing2,
                                                  ),
                                                  Text(
                                                    'Updates real balance & logs a transaction',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelMedium!
                                                        .copyWith(
                                                          color: onSurface
                                                              .withValues(
                                                                alpha: 0.38,
                                                              ),
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            CupertinoSwitch(
                                              value: _deductFromWallet,
                                              activeTrackColor: accentColor,
                                              onChanged: (v) {
                                                PesaHaptics.light();
                                                setModalState(() {
                                                  _deductFromWallet = v;
                                                });
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                      AnimatedSize(
                                        duration: MotionTokens.durationNormal,
                                        curve: MotionTokens.curveStandard,
                                        child: _deductFromWallet
                                            ? Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Divider(
                                                    height: 0.5,
                                                    thickness: 0.5,
                                                    color: onSurface.withValues(
                                                      alpha: 0.07,
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal:
                                                              kSpacing16,
                                                          vertical: kSpacing8,
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          PesaFlowIcons.wallet,
                                                          size: 18,
                                                          color: onSurface
                                                              .withValues(
                                                                alpha: 0.38,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: kSpacing10,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            'Source Account',
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .bodyMedium!
                                                                    .copyWith(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w500,
                                                                    ),
                                                          ),
                                                        ),
                                                        DropdownButton<String>(
                                                          value:
                                                              _selectedAccountId,
                                                          dropdownColor: theme
                                                              .colorScheme
                                                              .surface,
                                                          underline:
                                                              const SizedBox(),
                                                          icon: Icon(
                                                            PesaFlowIcons
                                                                .chevronDown,
                                                            size: 20,
                                                            color: onSurface
                                                                .withValues(
                                                                  alpha: 0.5,
                                                                ),
                                                          ),
                                                          style:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .titleSmall!
                                                                  .copyWith(
                                                                    color:
                                                                        onSurface,
                                                                  ),
                                                          items: accounts.map((
                                                            acc,
                                                          ) {
                                                            return DropdownMenuItem<
                                                              String
                                                            >(
                                                              value: acc.id,
                                                              child: Text(
                                                                '${acc.name} (${CurrencyFormatter.formatCents(acc.balance)})',
                                                              ),
                                                            );
                                                          }).toList(),
                                                          onChanged: (v) {
                                                            PesaHaptics.selection();
                                                            setModalState(() {
                                                              _selectedAccountId =
                                                                  v;
                                                            });
                                                          },
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: kSpacing28),

                                // Action Submit Button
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
                                      boxShadow: !_isOperationLoading
                                          ? [
                                              BoxShadow(
                                                color: accentColor.withValues(
                                                  alpha: 0.3,
                                                ),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ]
                                          : [],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: _isOperationLoading
                                          ? null
                                          : () {
                                              if (!_formKey.currentState!
                                                  .validate()) {
                                                return;
                                              }
                                              _handleContribution(isDeposit);
                                            },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: accentColor,
                                        foregroundColor:
                                            theme.colorScheme.onPrimary,
                                        disabledBackgroundColor: onSurface
                                            .withValues(alpha: 0.05),
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: kSpacing14,
                                        ),
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: MotionTokens.durationMicro,
                                        child: _isOperationLoading
                                            ? SizedBox(
                                                key: const ValueKey('loading'),
                                                width: 22,
                                                height: 22,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2.5,
                                                  color:
                                                      context.appColors.onBgColor,
                                                ),
                                              )
                                            : Row(
                                                key: const ValueKey('label'),
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    isDeposit
                                                        ? PesaFlowIcons.add
                                                        : PesaFlowIcons.remove,
                                                    size: 18,
                                                    color: context
                                                        .appColors
                                                        .onBgColor
                                                        .withValues(alpha: 0.8),
                                                  ),
                                                  const SizedBox(
                                                    width: kSpacing8,
                                                  ),
                                                  Text(
                                                    isDeposit
                                                        ? 'Confirm Deposit'
                                                        : 'Confirm Withdrawal',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium!
                                                        .copyWith(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                  ),
                                                ],
                                              ),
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
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final goalColor = hexToColor(widget.goal.color);

    final contributionsAsync = ref.watch(
      savingsGoalContributionsStreamProvider(widget.goal.id),
    );

    final remainingDays = _calculateDaysRemaining(widget.goal.targetDate);
    final pct = widget.goal.targetAmount > 0
        ? (widget.goal.currentAmount / widget.goal.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final percentInt = (pct * 100).round();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusHero)),
      ),
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        children: [
          const SizedBox(height: kSpacing12),

          // Goal Header Details
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing20),
            child: Row(
              children: [
                // Goal Icon circle
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: goalColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(
                      AppTheme.squircleRadius(56),
                    ),
                    border: Border.all(
                      color: goalColor.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    getGoalIcon(widget.goal.icon),
                    color: goalColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: kSpacing16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.goal.name,
                        style: context.ts(22, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: kSpacing4),
                      Text(
                        'Target deadline: ${widget.goal.targetDate.day}/${widget.goal.targetDate.month}/${widget.goal.targetDate.year} ($remainingDays days remaining)',
                        style: context.ts(
                          11,
                          color: context.appColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: kSpacing16),

          // Main scrolling body containing dashboard progress and ledger list
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: kSpacing16),
              child: Column(
                children: [
                  // Progress Card bento
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(kSpacing20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(
                        color: onSurface.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Apple watch style circular progress ring
                        SizedBox(
                          height: 80,
                          width: 80,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PieChart(
                                PieChartData(
                                  startDegreeOffset: -90,
                                  sectionsSpace: 0,
                                  centerSpaceRadius: 28,
                                  sections: [
                                    PieChartSectionData(
                                      value: pct * 100,
                                      color: goalColor,
                                      radius: 6,
                                      showTitle: false,
                                    ),
                                    PieChartSectionData(
                                      value: (1.0 - pct) * 100,
                                      color: goalColor.withValues(alpha: 0.18),
                                      radius: 6,
                                      showTitle: false,
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(kSpacing8),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$percentInt%',
                                    style: context.ts(
                                      15,
                                      fontWeight: FontWeight.w700,
                                      color: goalColor,
                                      tabular: true,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: kSpacing20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TOTAL SAVED',
                                style: context.ts(
                                  11,
                                  color: context.appColors.textMedium,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const SizedBox(height: kSpacing4),
                              AmountText(
                                amountInCents: widget.goal.currentAmount,
                                animate: true,
                                useMonospace: false,
                                style: context.ts(
                                  22,
                                  fontWeight: FontWeight.w800,
                                  color: onSurface,
                                ),
                              ),
                              const SizedBox(height: kSpacing4),
                              Text(
                                'Goal target: ${CurrencyFormatter.formatCents(widget.goal.targetAmount)}',
                                style: context.ts(
                                  11,
                                  color: context.appColors.textMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing16),

                  // Deposit and Withdraw buttons row
                  Row(
                    children: [
                      Expanded(
                        child: TactileSpringContainer(
                          onTap: () {
                            _showAddMoneySheet(context, true);
                          },
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: context.appColors.incomeColor.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusInput,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  PesaFlowIcons.add,
                                  color: context.appColors.incomeColor,
                                  size: 18,
                                ),
                                const SizedBox(width: kSpacing6),
                                Text(
                                  'Add Money',
                                  style: context.ts(
                                    13,
                                    fontWeight: FontWeight.bold,
                                    color: context.appColors.incomeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: kSpacing12),
                      Expanded(
                        child: TactileSpringContainer(
                          onTap: () {
                            _showAddMoneySheet(context, false);
                          },
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: context.appColors.expenseColor.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusInput,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  PesaFlowIcons.remove,
                                  color: context.appColors.expenseColor,
                                  size: 18,
                                ),
                                const SizedBox(width: kSpacing6),
                                Text(
                                  'Withdraw',
                                  style: context.ts(
                                    13,
                                    fontWeight: FontWeight.bold,
                                    color: context.appColors.expenseColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: kSpacing24),

                  // Contribution Ledger list
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'CONTRIBUTION LEDGER',
                      style: context.ts(
                        11,
                        color: context.appColors.textMedium,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: kSpacing8),

                  contributionsAsync.when(
                    data: (logs) {
                      if (logs.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: kSpacing32,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'No deposits or withdrawals logged yet.',
                            style: context.ts(
                              13,
                              color: context.appColors.textMedium,
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: logs.length,
                        separatorBuilder: (_, _) => Divider(
                          color: onSurface.withValues(alpha: 0.12),
                          height: 1,
                        ),
                        itemBuilder: (context, idx) {
                          final log = logs[idx];
                          final isPos = log.amount >= 0;

                          return StaggeredFadeSlide(
                            index: idx,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: kSpacing12,
                              ),
                              child: Row(
                                children: [
                                  // Dot indicator
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: isPos
                                          ? context.appColors.incomeColor
                                          : context.appColors.expenseColor,
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.squircleRadius(8),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: kSpacing14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isPos
                                              ? 'Savings Deposit'
                                              : 'Savings Withdrawal',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall!
                                              .copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        if (log.notes != null) ...[
                                          const SizedBox(height: kSpacing4),
                                          Text(
                                            log.notes!,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall!
                                                .copyWith(
                                                  color: context
                                                      .appColors
                                                      .textMedium,
                                                ),
                                          ),
                                        ],
                                        const SizedBox(height: kSpacing2),
                                        Text(
                                          '${log.createdAt.day}/${log.createdAt.month}/${log.createdAt.year} ${log.createdAt.hour}:${log.createdAt.minute.toString().padLeft(2, '0')}',
                                          style: context.ts(
                                            11,
                                            color: context.appColors.textMedium,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        (isPos ? '+' : '-') +
                                            CurrencyFormatter.formatCents(
                                              log.amount.abs(),
                                            ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall!
                                            .copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: isPos
                                                  ? context
                                                        .appColors
                                                        .incomeColor
                                                  : context
                                                        .appColors
                                                        .expenseColor,
                                            ),
                                      ),
                                      const SizedBox(height: kSpacing2),
                                      GestureDetector(
                                        onTap: () async {
                                          final confirm =
                                              await ModernDialog.show<bool>(
                                                context: context,
                                                title: Text(
                                                  'Delete Contribution?',
                                                ),
                                                titleIcon:
                                                    PesaFlowIcons.warning,
                                                content: Text(
                                                  'This will undo this deposit/withdrawal from this visual savings goal balance.',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () {
                                                      PesaHaptics.light();
                                                      Navigator.of(context)
                                                          .pop(false);
                                                    },
                                                    child: Text(
                                                      context.l10n.cancel_2,
                                                    ),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      PesaHaptics.heavy();
                                                      Navigator.of(context)
                                                          .pop(true);
                                                    },
                                                    child: Text(
                                                      'Delete',
                                                      style: TextStyle(
                                                        color: context
                                                            .appColors
                                                            .expenseColor,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );

                                          if (confirm == true) {
                                            await ref
                                                .read(
                                                  savingsGoalRepositoryProvider,
                                                )
                                                .deleteContribution(log.id);
                                            ref.invalidate(
                                              savingsGoalsStreamProvider,
                                            );
                                            ref.invalidate(
                                              savingsGoalsTotalSavedProvider,
                                            );
                                          }
                                        },
                                        child: Icon(
                                          PesaFlowIcons.delete,
                                          size: 16,
                                          color: context.appColors.expenseColor
                                              .withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CupertinoActivityIndicator()),
                    error: (_, _) => const ErrorState(
                      title: 'Could not load data',
                      message: 'Please try again in a moment.',
                    ),
                  ),
                  const SizedBox(height: kSpacing20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetPresetPill({
    required String label,
    required VoidCallback onTap,
    required ThemeData theme,
    Color? accentColor,
  }) {
    final isCustomColor = accentColor != null;
    return TactileSpringContainer(
      haptic: HapticType.selection,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing10,
          vertical: kSpacing5,
        ),
        decoration: BoxDecoration(
          color: isCustomColor
              ? accentColor.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          border: Border.all(
            color: isCustomColor
                ? accentColor.withValues(alpha: 0.5)
                : context.appColors.hairline,
            width: isCustomColor ? 1.4 : 1,
          ),
        ),
        child: Text(
          label,
          style: context.ts(
            11,
            fontWeight: FontWeight.w600,
            color: isCustomColor
                ? accentColor
                : theme.colorScheme.onSurface.withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }
}
