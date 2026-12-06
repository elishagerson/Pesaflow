import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/frequency_helpers.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/data/repositories/recurring_transaction_repository.dart';
import 'package:pesaflow/presentation/common/widgets/amount_text.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/modern_dialog.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/presentation/common/widgets/undo_delete.dart';
import 'package:pesaflow/presentation/recurring/utils/recurring_schedule_helpers.dart';
import 'package:pesaflow/presentation/recurring/widgets/mark_recurring_payment_sheet.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';

/// Shows a tactile quick-actions sheet for a [RecurringTransaction] (typically
/// triggered via long-press or the tile's more button).
///
/// Provides 1-tap access to completion (Mark Paid / Settle Payday), skipping
/// the current cycle, pausing/resuming, editing, and deleting with undo.
Future<void> showRecurringFlowActionsSheet({
  required BuildContext context,
  required WidgetRef ref,
  required RecurringTransaction recurring,
  required String accountName,
  bool isDue = false,
  VoidCallback? onConfirmedDelete,
}) async {
  final theme = Theme.of(context);
  final isIncome = recurring.type.toLowerCase() == 'income';
  final isPaused = recurring.status == 'paused';
  final accentColor = isIncome
      ? context.appColors.incomeColor
      : theme.colorScheme.primary;
  final projectedNext = projectNextRecurringDate(recurring);
  final dateFmt = DateFormat('d MMM yyyy');
  final shortFmt = DateFormat('d MMM');

  PesaHaptics.medium();

  await showSpringSheet(
    context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusDialog),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(
            kSpacing20,
            kSpacing8,
            kSpacing20,
            kSpacing20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(kSpacing2),
                  ),
                ),
              ),
              const SizedBox(height: kSpacing16),

              // Flow summary header card
              Container(
                padding: const EdgeInsets.all(kSpacing16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.25,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                              AppTheme.squircleRadius(40),
                            ),
                          ),
                          child: Icon(
                            isIncome
                                ? PesaFlowIcons.arrowDown
                                : PesaFlowIcons.arrowUp,
                            color: accentColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: kSpacing12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                recurring.description ??
                                    'Recurring ${recurring.type}',
                                style: context.ts(
                                  16,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: kSpacing2),
                              Text(
                                '${frequencyLabel(recurring.frequency, recurring.intervalValue)} • $accountName',
                                style: context.ts(
                                  12,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: kSpacing8),
                        AmountText(
                          amountInCents: recurring.amount,
                          type: isIncome
                              ? AmountType.income
                              : AmountType.expense,
                          useMonospace: true,
                          style: context.ts(16, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing12),
                    Row(
                      children: [
                        Icon(
                          PesaFlowIcons.calendar,
                          size: 13,
                          color: isDue
                              ? context.appColors.transferColor
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                        ),
                        const SizedBox(width: kSpacing6),
                        Text(
                          'Next due: ${dateFmt.format(recurring.nextDate)}',
                          style: context.ts(
                            12,
                            fontWeight: isDue
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isDue
                                ? context.appColors.transferColor
                                : theme.colorScheme.onSurface.withValues(
                                    alpha: 0.65,
                                  ),
                          ),
                        ),
                        const Spacer(),
                        if (isPaused)
                          _StatusTag(
                            label: 'PAUSED',
                            color: context.appColors.transferColor,
                          )
                        else if (isDue)
                          _StatusTag(
                            label: 'DUE NOW',
                            color: context.appColors.transferColor,
                          ),
                      ],
                    ),
                    if (isPartiallyPaid(recurring)) ...[
                      const SizedBox(height: kSpacing10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Cycle paid: ${CurrencyFormatter.formatCents(recurring.currentPeriodPaid)}',
                            style: context.ts(
                              11,
                              fontWeight: FontWeight.w600,
                              color: context.appColors.warningColor,
                            ),
                          ),
                          Text(
                            '${CurrencyFormatter.formatCents(remainingAmountFor(recurring))} left',
                            style: context.ts(
                              11,
                              fontWeight: FontWeight.w700,
                              color: context.appColors.warningColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: kSpacing6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: recurring.amount > 0
                              ? (recurring.currentPeriodPaid / recurring.amount)
                                    .clamp(0.0, 1.0)
                              : 0.0,
                          minHeight: 4,
                          backgroundColor: theme.colorScheme.onSurface
                              .withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            context.appColors.warningColor,
                          ),
                        ),
                      ),
                    ],
                    if (recurring.paymentCount > 0) ...[
                      const SizedBox(height: kSpacing8),
                      Text(
                        '${recurring.paymentCount} completed • ${CurrencyFormatter.formatCents(recurring.totalPaid)} total',
                        style: context.ts(
                          11,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: kSpacing16),

              // Primary completion CTA
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    PesaHaptics.medium();
                    Navigator.of(sheetContext).pop();
                    showMarkRecurringPaymentSheet(
                      context: context,
                      ref: ref,
                      recurring: recurring,
                      accountName: accountName,
                    );
                  },
                  icon: const Icon(PesaFlowIcons.success, size: 18),
                  label: Text(
                    isPartiallyPaid(recurring)
                        ? (isIncome
                              ? 'Settle Remaining Payday'
                              : 'Pay Remaining Balance')
                        : (isIncome ? 'Settle Payday' : 'Mark Bill Paid'),
                  ),
                ),
              ),
              const SizedBox(height: kSpacing12),

              // Secondary quick actions
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.2,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    if (projectedNext != null) ...[
                      _ActionRow(
                        icon: PesaFlowIcons.arrowForward,
                        iconColor: theme.colorScheme.primary,
                        title: 'Skip This Cycle',
                        subtitle:
                            'Advance to ${shortFmt.format(projectedNext)} without recording',
                        onTap: () async {
                          PesaHaptics.medium();
                          Navigator.of(sheetContext).pop();
                          try {
                            await ref
                                .read(recurringTransactionRepositoryProvider)
                                .markAsProcessed(recurring.id, projectedNext);
                            if (context.mounted) {
                              CustomToast.show(
                                context,
                                message:
                                    'Cycle skipped • Next due ${shortFmt.format(projectedNext)}',
                                type: ToastType.info,
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              CustomToast.show(
                                context,
                                message: 'Failed to skip cycle: $e',
                                type: ToastType.error,
                              );
                            }
                          }
                        },
                      ),
                      _hairline(context),
                    ],
                    _ActionRow(
                      icon: isPaused
                          ? PesaFlowIcons.success
                          : PesaFlowIcons.pause,
                      iconColor: isPaused
                          ? context.appColors.incomeColor
                          : context.appColors.transferColor,
                      title: isPaused ? 'Resume Flow' : 'Pause Flow',
                      subtitle: isPaused
                          ? 'Re-enable reminders and due tracking'
                          : 'Temporarily pause reminders and due alerts',
                      onTap: () async {
                        PesaHaptics.medium();
                        Navigator.of(sheetContext).pop();
                        await ref
                            .read(recurringTransactionRepositoryProvider)
                            .toggleStatus(recurring.id);
                        if (context.mounted) {
                          CustomToast.show(
                            context,
                            message: isPaused
                                ? 'Recurring flow resumed'
                                : 'Recurring flow paused',
                            type: ToastType.info,
                          );
                        }
                      },
                    ),
                    _hairline(context),
                    _ActionRow(
                      icon: PesaFlowIcons.edit,
                      iconColor: theme.colorScheme.onSurface,
                      title: 'Edit Details',
                      subtitle: 'Update amount, schedule, or keywords',
                      onTap: () {
                        PesaHaptics.selection();
                        Navigator.of(sheetContext).pop();
                        context.push('/recurring/${recurring.id}/edit');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: kSpacing12),

              // Destructive Delete action
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(
                    color: theme.colorScheme.error.withValues(alpha: 0.2),
                  ),
                ),
                child: _ActionRow(
                  icon: PesaFlowIcons.delete,
                  iconColor: theme.colorScheme.error,
                  titleColor: theme.colorScheme.error,
                  title: 'Delete Recurring Flow',
                  subtitle: 'Keeps all previously recorded transactions',
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final label = recurring.description?.isNotEmpty == true
                        ? recurring.description!
                        : 'this recurring flow';
                    final confirmed =
                        await ModernDialog.show<bool>(
                          context: context,
                          title: Text(context.l10n.delete_recurring_flow),
                          titleIcon: PesaFlowIcons.warning,
                          iconColor: theme.colorScheme.error,
                          content: Text(
                            'Delete "$label"? Linked transaction history won\'t be affected.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () {
                                PesaHaptics.light();
                                Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pop(false);
                              },
                              child: Text(context.l10n.cancel_2),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.colorScheme.error,
                                foregroundColor: theme.colorScheme.onError,
                              ),
                              onPressed: () {
                                PesaHaptics.heavy();
                                Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pop(true);
                              },
                              child: Text(context.l10n.delete_2),
                            ),
                          ],
                        ) ??
                        false;
                    if (!confirmed || !context.mounted) return;

                    if (onConfirmedDelete != null) {
                      onConfirmedDelete();
                    } else {
                      final repo = ref.read(
                        recurringTransactionRepositoryProvider,
                      );
                      final container = ProviderScope.containerOf(context);
                      await repo.deleteRecurringTransaction(recurring.id);
                      container.invalidate(recurringTransactionsStreamProvider);
                      container.invalidate(dueRecurringTransactionsProvider);
                      if (!context.mounted) return;
                      UndoDelete.show(
                        context: context,
                        entityName: 'Recurring Flow',
                        message:
                            '${recurring.description ?? 'Recurring flow'} deleted',
                        onUndo: () async {
                          await repo.createRecurringTransaction(recurring);
                          container.invalidate(
                            recurringTransactionsStreamProvider,
                          );
                          container.invalidate(
                            dueRecurringTransactionsProvider,
                          );
                        },
                        onDelete: () {},
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _hairline(BuildContext context) {
  return Divider(
    height: 1,
    thickness: 0.5,
    indent: kSpacing16 + 32 + kSpacing12,
    color: context.appColors.hairline,
  );
}

class _StatusTag extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpacing8,
        vertical: kSpacing2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Text(
        label,
        style: context.ts(
          10,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color? titleColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.iconColor,
    this.titleColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TactileSpringContainer(
      highlightOnly: true,
      selectedColor: theme.colorScheme.onSurface,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing16,
          vertical: kSpacing12,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(
                  AppTheme.squircleRadius(32),
                ),
              ),
              child: Icon(icon, size: 17, color: iconColor),
            ),
            const SizedBox(width: kSpacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.ts(
                      14,
                      fontWeight: FontWeight.w700,
                      color: titleColor ?? theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: kSpacing2),
                  Text(
                    subtitle,
                    style: context.ts(
                      11,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              PesaFlowIcons.chevronRight,
              size: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    );
  }
}
