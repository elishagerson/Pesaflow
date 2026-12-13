import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/presentation/common/widgets/ios_date_picker_sheet.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/presentation/common/widgets/pesa_segmented_control.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/motion/pesa_loader.dart';
import 'package:pesaflow/presentation/common/widgets/add_category_dialog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/icon_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';

import 'package:pesaflow/data/database/app_database.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:pesaflow/presentation/common/widgets/floating_top_bar.dart';
import 'package:pesaflow/presentation/common/widgets/modern_dialog.dart';
import 'package:pesaflow/presentation/common/widgets/modern_numpad.dart';
import 'package:pesaflow/presentation/common/ios/ios_sheet.dart';
import 'package:pesaflow/data/repositories/settings_repository.dart';
import 'package:pesaflow/data/repositories/transaction_repository.dart';
import 'package:pesaflow/presentation/common/widgets/spring_sheet_route.dart';
import 'package:pesaflow/presentation/common/widgets/error_state.dart';
import 'package:pesaflow/presentation/common/widgets/shake_widget.dart';

class TransactionFormScreen extends ConsumerStatefulWidget {
  final String? transactionId;
  final String? initialType;
  final String? prefillDescription;
  final int? prefillAmountCents;
  final String? prefillCategoryId;
  final String? prefillAccountId;
  final String? prefillReference;

  const TransactionFormScreen({
    super.key,
    this.transactionId,
    this.initialType,
    this.prefillDescription,
    this.prefillAmountCents,
    this.prefillCategoryId,
    this.prefillAccountId,
    this.prefillReference,
  });

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  String _transactionType = 'Expense';
  String? _selectedAccountId;
  String? _selectedDestinationAccountId;
  String? _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();
  final _formKey = GlobalKey<FormState>();

  final _descriptionController = TextEditingController();
  final _referenceController = TextEditingController();
  final _amountController = TextEditingController();

  static final Map<String, String?> _lastCategoryByType = {};

  bool _isEditMode = false;
  bool _isLoadingExisting = false;
  bool _isSaving = false;
  bool _isDirty = false;
  bool _shakeFields = false;
  bool _suppressDirtyTracking = false;
  Transaction? _existingTransaction;

  @override
  void initState() {
    super.initState();
    _amountController.addListener(() {
      if (mounted && !_suppressDirtyTracking) setState(() => _isDirty = true);
    });
    _descriptionController.addListener(() {
      if (mounted && !_suppressDirtyTracking) setState(() => _isDirty = true);
    });
    _referenceController.addListener(() {
      if (mounted && !_suppressDirtyTracking) setState(() => _isDirty = true);
    });
    _isEditMode = widget.transactionId != null;
    if (_isEditMode) {
      _isLoadingExisting = true;
      _loadExistingTransaction();
    } else {
      if (widget.initialType != null) {
        final type = widget.initialType!.trim().toLowerCase();
        if (type == 'expense') {
          _transactionType = 'Expense';
        } else if (type == 'income') {
          _transactionType = 'Income';
        } else if (type == 'transfer') {
          _transactionType = 'Transfer';
        }
      }
      if (widget.prefillCategoryId != null) {
        _selectedCategoryId = widget.prefillCategoryId;
      } else {
        _selectedCategoryId = _lastCategoryByType[_transactionType];
      }
      if (widget.prefillAccountId != null) {
        _selectedAccountId = widget.prefillAccountId;
      }
      if (widget.prefillDescription != null &&
          widget.prefillDescription!.isNotEmpty) {
        _descriptionController.text = widget.prefillDescription!;
      }
      if (widget.prefillReference != null &&
          widget.prefillReference!.isNotEmpty) {
        _referenceController.text = widget.prefillReference!;
      }
      if (widget.prefillAmountCents != null && widget.prefillAmountCents! > 0) {
        final double baseValue = widget.prefillAmountCents! / 100.0;
        _amountController.text = baseValue % 1 == 0
            ? baseValue.toInt().toString()
            : baseValue.toString();
      }

      _loadLastUsedValues();
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _referenceController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _loadLastUsedValues() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final lastAccountId = await settingsRepo.getLastAccountId();
    final lastCategoryId = await settingsRepo.getLastCategoryId(
      _transactionType.toLowerCase(),
    );
    if (!mounted) return;
    setState(() {
      if (_selectedAccountId == null && lastAccountId != null) {
        _selectedAccountId = lastAccountId;
      }
      if (_selectedCategoryId == null && lastCategoryId != null) {
        _selectedCategoryId = lastCategoryId;
      }
    });
  }

  Future<void> _loadExistingTransaction() async {
    _suppressDirtyTracking = true;
    if (!mounted) return;
    try {
      final repo = ref.read(transactionRepositoryProvider);
      final match = await repo.getTransactionById(widget.transactionId!);
      if (!mounted) return;
      if (match == null) throw StateError('Transaction not found');

      _existingTransaction = match.transaction;

      final double baseValue = match.transaction.amount / 100.0;
      _amountController.text = baseValue % 1 == 0
          ? baseValue.toInt().toString()
          : baseValue.toString();

      _descriptionController.text = match.transaction.description;
      _referenceController.text = match.transaction.reference ?? '';
      _selectedAccountId = match.transaction.accountId;
      _selectedDestinationAccountId = match.transaction.destinationAccountId;
      _selectedCategoryId = match.transaction.categoryId;
      _transactionType =
          match.transaction.type[0].toUpperCase() +
          match.transaction.type.substring(1).toLowerCase();
      _selectedDate = match.transaction.createdAt;

      if (!mounted) return;
      setState(() => _isLoadingExisting = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingExisting = false);
      CustomToast.show(
        context,
        message: 'Failed to load transaction',
        type: ToastType.error,
      );
    } finally {
      _suppressDirtyTracking = false;
    }
  }

  Future<void> _saveTransaction() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) {
      setState(() => _shakeFields = true);
      Future.delayed(MotionTokens.durationSlow, () {
        if (mounted) setState(() => _shakeFields = false);
      });
      return;
    }

    final cents = CurrencyFormatter.parseToCents(_amountController.text);
    if (_selectedAccountId == null) {
      CustomToast.show(
        context,
        message: 'Please select a source account.',
        type: ToastType.error,
      );
      return;
    }
    if (_transactionType == 'Transfer' &&
        _selectedDestinationAccountId == null) {
      CustomToast.show(
        context,
        message: 'Please select a destination account.',
        type: ToastType.error,
      );
      return;
    }
    if (_transactionType == 'Transfer' &&
        _selectedDestinationAccountId == _selectedAccountId) {
      CustomToast.show(
        context,
        message: 'Source and destination accounts must be different.',
        type: ToastType.error,
      );
      return;
    }
    if (_selectedCategoryId == null) {
      CustomToast.show(
        context,
        message: 'Please select a category.',
        type: ToastType.error,
      );
      return;
    }

    final repo = ref.read(transactionRepositoryProvider);
    final existingTransaction = _isEditMode ? _existingTransaction : null;
    final trackerId = ref.read(activeTrackerIdProvider);

    final newTransaction = Transaction(
      id: existingTransaction?.id ?? const Uuid().v4(),
      accountId: _selectedAccountId!,
      destinationAccountId: _transactionType == 'Transfer'
          ? _selectedDestinationAccountId
          : null,
      categoryId: _selectedCategoryId!,
      trackerId: existingTransaction?.trackerId ?? trackerId,
      amount: cents,
      type: _transactionType.toLowerCase(),
      description: _descriptionController.text.trim(),
      reference: _referenceController.text.trim().isEmpty
          ? null
          : _referenceController.text.trim(),
      source: 'manual',
      createdAt: _selectedDate,
      updatedAt: DateTime.now(),
    );

    setState(() => _isSaving = true);

    try {
      if (existingTransaction != null) {
        await repo.updateTransaction(newTransaction);
      } else {
        await repo.createTransaction(newTransaction);
      }

      final settingsRepo = ref.read(settingsRepositoryProvider);
      if (_selectedAccountId != null && _selectedAccountId!.isNotEmpty) {
        settingsRepo.setLastAccountId(_selectedAccountId!);
      }
      if (_selectedCategoryId != null && _selectedCategoryId!.isNotEmpty) {
        settingsRepo.setLastCategoryId(
          _transactionType.toLowerCase(),
          _selectedCategoryId!,
        );
      }

      PesaHaptics.success();

      if (mounted) {
        CustomToast.show(
          context,
          message: 'Transaction saved!',
          type: ToastType.success,
        );
        context.pop();
      }
    } catch (e) {
      PesaHaptics.error();
      if (!mounted) return;
      setState(() => _isSaving = false);
      CustomToast.show(
        context,
        message: 'Failed to save transaction: $e',
        type: ToastType.error,
      );
    }
  }

  void _showAccountPickerSheet(
    BuildContext context,
    List<Account> accounts, {
    required bool isDestination,
  }) {
    final currentSelectedId = isDestination
        ? _selectedDestinationAccountId
        : _selectedAccountId;
    final title = isDestination ? 'To Account' : 'From Account';

    showSpringSheet(
      context,
      isScrollControlled: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final onSurface = theme.colorScheme.onSurface;
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.75,
          minChildSize: 0.3,
          expand: false,
          builder: (context, scrollController) => Container(
            color: theme.colorScheme.surface,
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                const SizedBox(height: kSpacing12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kSpacing20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(kSpacing8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.1,
                          ),
                          borderRadius: BorderRadius.circular(
                            AppTheme.squircleRadius(34),
                          ),
                        ),
                        child: Icon(
                          PesaFlowIcons.wallet,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: kSpacing12),
                      Text(
                        title,
                        style: context.ts(16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing12),
                Expanded(
                  child: RawScrollbar(
                    controller: scrollController,
                    child: ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: kSpacing20,
                      ),
                      itemCount: accounts.length,
                      itemBuilder: (listCtx, index) {
                        final account = accounts[index];
                        final isSelected = account.id == currentSelectedId;
                        final isDisabled =
                            isDestination && account.id == _selectedAccountId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: kSpacing8),
                          child: GestureDetector(
                            onTap: isDisabled
                                ? null
                                : () {
                                    setState(() {
                                      _isDirty = true;
                                      if (isDestination) {
                                        _selectedDestinationAccountId =
                                            account.id;
                                      } else {
                                        _selectedAccountId = account.id;
                                      }
                                    });
                                    Navigator.pop(ctx);
                                  },
                            child: AnimatedContainer(
                              duration: MotionTokens.durationExit,
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.all(kSpacing16),
                              decoration: BoxDecoration(
                                color: isDisabled
                                    ? theme.colorScheme.onSurface.withValues(
                                        alpha: 0.02,
                                      )
                                    : isSelected
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.08,
                                      )
                                    : theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusCard,
                                ),
                                border: Border.all(
                                  color: isSelected
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: 0.4,
                                        )
                                      : theme.colorScheme.onSurface.withValues(
                                          alpha: 0.07,
                                        ),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(kSpacing8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? theme.colorScheme.primary
                                                .withValues(alpha: 0.15)
                                          : theme.colorScheme.onSurface
                                                .withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.squircleRadius(36),
                                      ),
                                    ),
                                    child: Icon(
                                      isSelected
                                          ? PesaFlowIcons.success
                                          : PesaFlowIcons.wallet,
                                      size: 20,
                                      color: isDisabled
                                          ? theme.colorScheme.onSurface
                                                .withValues(alpha: 0.2)
                                          : isSelected
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurface
                                                .withValues(alpha: 0.55),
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
                                          style: context.ts(
                                            15,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isDisabled
                                                ? theme.colorScheme.onSurface
                                                      .withValues(alpha: 0.25)
                                                : isSelected
                                                ? theme.colorScheme.primary
                                                : onSurface.withValues(
                                                    alpha: 0.87,
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(height: kSpacing2),
                                        Text(
                                          'Balance: ${CurrencyFormatter.formatCents(account.balance)}',
                                          style: context.ts(
                                            13,
                                            color: isDisabled
                                                ? theme.colorScheme.onSurface
                                                      .withValues(alpha: 0.12)
                                                : onSurface.withValues(
                                                    alpha: 0.38,
                                                  ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isDisabled)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: kSpacing8,
                                      ),
                                      child: Text(
                                        'Source',
                                        style: context.ts(
                                          11,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.2),
                                        ),
                                      ),
                                    ),
                                  if (isSelected)
                                    Container(
                                      padding: const EdgeInsets.all(kSpacing4),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.squircleRadius(24),
                                        ),
                                      ),
                                      child: Icon(
                                        PesaFlowIcons.check,
                                        size: 16,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTab(String title, Color activeColor, ThemeData theme) {
    final isSelected = _transactionType == title;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!isSelected) {
            PesaHaptics.selection();
            setState(() {
              _isDirty = true;
              _transactionType = title;
              _selectedCategoryId = _lastCategoryByType[title];
              if (title != 'Transfer') {
                _selectedDestinationAccountId = null;
              }
            });
          }
        },
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: MotionTokens.durationExit,
            style: context.ts(
              13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? activeColor : context.appColors.textMedium,
            ),
            child: Text(title),
          ),
        ),
      ),
    );
  }

  void _showCategorySheet(
    BuildContext context,
    ThemeData theme,
    AsyncValue<List<dynamic>> categoriesAsync,
  ) {
    IosBottomSheet.show(
      context: context,
      initialChildSize: 0.6,
      maxChildSize: 0.8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kSpacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: kSpacing16),
            Text(
              'Select Category',
              style: context.ts(20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: kSpacing24),
            categoriesAsync.when(
              data: (categories) {
                final filteredCategories = categories.where((cat) {
                  return cat.type.toLowerCase() ==
                      _transactionType.toLowerCase();
                }).toList();

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: kSpacing24,
                    crossAxisSpacing: kSpacing16,
                    childAspectRatio: 0.7,
                  ),
                  itemCount: filteredCategories.length + 1,
                  itemBuilder: (context, index) {
                    if (index == filteredCategories.length) {
                      return GestureDetector(
                        onTap: () async {
                          final newCat = await showAddCategoryDialog(
                            context,
                            ref,
                            initialType: _transactionType,
                          );
                          if (newCat != null) {
                            setState(() {
                              _isDirty = true;
                              _lastCategoryByType[_transactionType] = newCat.id;
                              _selectedCategoryId = newCat.id;
                            });
                            if (context.mounted) context.pop();
                          }
                        },
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.05,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTheme.squircleRadius(56),
                                ),
                              ),
                              child: Icon(
                                PesaFlowIcons.add,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: kSpacing8),
                            Text(
                              'Custom',
                              style: context.ts(
                                12,
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final cat = filteredCategories[index];
                    final color = hexToColor(cat.color);
                    final isSelected = cat.id == _selectedCategoryId;

                    return GestureDetector(
                      onTap: () {
                        PesaHaptics.light();
                        setState(() {
                          _isDirty = true;
                          _lastCategoryByType[_transactionType] = cat.id;
                          _selectedCategoryId = cat.id;
                        });
                        context.pop();
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? color.withValues(alpha: 0.2)
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.03,
                                    ),
                              borderRadius: BorderRadius.circular(
                                AppTheme.squircleRadius(56),
                              ),
                              border: isSelected
                                  ? Border.all(color: color, width: 2)
                                  : null,
                            ),
                            child: Icon(
                              getCategoryIcon(cat.icon),
                              color: isSelected
                                  ? color
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.7,
                                    ),
                            ),
                          ),
                          const SizedBox(height: kSpacing8),
                          Text(
                            cat.name,
                            style: context.ts(
                              11,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.6,
                                    ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => Semantics(
                label: context.l10n.loading,
                child: Center(
                  child: PesaLoader(
                    size: 44,
                    reduceMotion: context.isReducedMotion,
                  ),
                ),
              ),
              error: (e, _) => Center(
                child: ErrorState(title: 'Could not load data', message: '$e'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showNoteSheet(BuildContext context, ThemeData theme) {
    IosBottomSheet.show(
      context: context,
      initialChildSize: 0.4,
      maxChildSize: 0.6,
      child: Padding(
        padding: EdgeInsets.only(
          left: kSpacing16,
          right: kSpacing16,
          top: kSpacing16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + kSpacing16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Add a Note',
              style: context.ts(20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: kSpacing24),
            TextFormField(
              controller: _descriptionController,
              textCapitalization: TextCapitalization.sentences,
              autofocus: true,
              style: context.ts(16),
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'What was this for?',
                filled: true,
                fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: kSpacing24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                ),
                child: Text(
                  'Done',
                  style: context.ts(16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDatePickerSheet(BuildContext context) async {
    final picked = await showIosDatePicker(
      context,
      initialDate: _selectedDate,
      title: 'Select Date',
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Widget _buildActionPill({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
    required Color textColor,
    Color? borderColor,
  }) {
    return TactileSpringContainer(
      onTap: onTap,
      selectedColor: Theme.of(context).colorScheme.onSurface,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing14,
          vertical: kSpacing8,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: borderColor != null
              ? Border.all(color: borderColor, width: 0.8)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: kSpacing6),
            Text(
              label,
              style: context.ts(
                13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final categoriesAsync = ref.watch(categoriesFutureProvider);

    final selectedCatObj = _selectedCategoryId != null
        ? categoriesAsync.value
              ?.where((c) => c.id == _selectedCategoryId)
              .firstOrNull
        : null;

    final amt = _amountController.text.isEmpty
        ? '0'
        : NumberFormat('#,###')
              .format(int.tryParse(_amountController.text) ?? 0);
    final amtColor = _transactionType == 'Expense'
        ? context.appColors.expenseColor
        : (_transactionType == 'Income'
              ? context.appColors.incomeColor
              : context.appColors.transferColor);

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await ModernDialog.show<bool>(
          context: context,
          title: Text(context.l10n.discard_changes),
          titleIcon: PesaFlowIcons.warning,
          iconColor: context.appColors.expenseColor,
          content: const Text(
            'You have unsaved changes. Are you sure you want to go back?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                PesaHaptics.light();
                Navigator.of(context, rootNavigator: true).pop(false);
              },
              child: Text(context.l10n.keep_editing),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appColors.expenseColor,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: () {
                PesaHaptics.heavy();
                Navigator.of(context, rootNavigator: true).pop(true);
              },
              child: Text(context.l10n.discard_2),
            ),
          ],
        );
        if (shouldPop == true && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                FloatingTopBar(
                  title: _isEditMode ? 'Edit Transaction' : 'New Transaction',
                  padding: const EdgeInsets.fromLTRB(
                    kSpacing20,
                    kSpacing8,
                    kSpacing20,
                    kSpacing16,
                  ),
                ),
                // TOP HALF: Display & Context
                Expanded(
                  child: _isLoadingExisting
                      ? Semantics(
                          label: context.l10n.loading,
                          child: Center(
                            child: PesaLoader(
                              size: 44,
                              reduceMotion: context.isReducedMotion,
                            ),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // Segmented control
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: kSpacing32,
                              ),
                              height: 44,
                              decoration: PesaSegmentedControl.trackDecoration(
                                context,
                              ),
                              padding: const EdgeInsets.all(kSpacing4),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final tabWidth = constraints.maxWidth / 3;
                                  final selectedIndex =
                                      _transactionType == 'Expense'
                                      ? 0
                                      : (_transactionType == 'Income' ? 1 : 2);

                                  return Stack(
                                    children: [
                                      AnimatedPositioned(
                                        duration: MotionTokens.durationNormal,
                                        curve: Curves.easeOutCubic,
                                        left: selectedIndex * tabWidth,
                                        top: 0,
                                        bottom: 0,
                                        width: tabWidth,
                                        child: Container(
                                          decoration:
                                              PesaSegmentedControl.activePillDecoration(
                                                context,
                                              ),
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          _buildTab(
                                            'Expense',
                                            context.appColors.expenseColor,
                                            theme,
                                          ),
                                          _buildTab(
                                            'Income',
                                            context.appColors.incomeColor,
                                            theme,
                                          ),
                                          _buildTab(
                                            'Transfer',
                                            context.appColors.transferColor,
                                            theme,
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),

                            const Spacer(),

                            // Massive Hero Amount
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: kSpacing24,
                              ),
                              child: ShakeWidget(
                                shaking: _shakeFields,
                                child: FormField<String>(
                                  validator: (_) {
                                    final cents =
                                        CurrencyFormatter.parseToCents(
                                          _amountController.text,
                                        );
                                    if (cents <= 0) {
                                      return 'Enter a valid amount';
                                    }
                                    return null;
                                  },
                                  builder: (state) {
                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            amt,
                                            style: context.ts(
                                              96,
                                              fontWeight: FontWeight.w900,
                                              color: amtColor,
                                              letterSpacing: -2,
                                            ),
                                          ),
                                        ),
                                        AnimatedSize(
                                          duration: MotionTokens.durationMicro,
                                          curve: MotionTokens.curveStandard,
                                          child: state.hasError
                                              ? Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: kSpacing8,
                                                      ),
                                                  child: Text(
                                                    state.errorText!,
                                                    style: context.ts(
                                                      14,
                                                      color: theme
                                                          .colorScheme
                                                          .error,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),

                            const SizedBox(height: kSpacing16),

                            // Category Pill
                            TactileSpringContainer(
                              onTap: () => _showCategorySheet(
                                context,
                                theme,
                                categoriesAsync,
                              ),
                              selectedColor: Theme.of(context)
                                  .colorScheme
                                  .onSurface,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing20,
                                  vertical: kSpacing10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusCard,
                                  ),
                                  border: Border.all(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.08),
                                    width: 0.6,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (selectedCatObj != null) ...[
                                      Icon(
                                        getCategoryIcon(selectedCatObj.icon),
                                        color: hexToColor(selectedCatObj.color),
                                        size: 18,
                                      ),
                                      const SizedBox(width: kSpacing8),
                                      Text(
                                        selectedCatObj.name,
                                        style: context.ts(
                                          14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ] else ...[
                                      Icon(
                                        PesaFlowIcons.category,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                        size: 18,
                                      ),
                                      const SizedBox(width: kSpacing8),
                                      Text(
                                        'Category',
                                        style: context.ts(
                                          14,
                                          fontWeight: FontWeight.w600,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(width: kSpacing4),
                                    Icon(
                                      PesaFlowIcons.chevronDown,
                                      size: 16,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: kSpacing24),

                            // Quick Action Pills
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: kSpacing24,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  _buildActionPill(
                                    context: context,
                                    icon: PesaFlowIcons.calendar,
                                    label:
                                        (_selectedDate.year ==
                                                DateTime.now().year &&
                                            _selectedDate.month ==
                                                DateTime.now().month &&
                                            _selectedDate.day ==
                                                DateTime.now().day)
                                        ? 'Today'
                                        : DateFormat('MMM d')
                                              .format(_selectedDate),
                                    onTap: () => _showDatePickerSheet(context),
                                    backgroundColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.08),
                                    iconColor: theme.colorScheme.primary,
                                    textColor: theme.colorScheme.primary,
                                    borderColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.12),
                                  ),
                                  const SizedBox(width: kSpacing8),
                                  _buildActionPill(
                                    context: context,
                                    icon: PesaFlowIcons.label,
                                    label: _descriptionController.text.isEmpty
                                        ? 'Note'
                                        : 'Note Added',
                                    onTap: () => _showNoteSheet(context, theme),
                                    backgroundColor:
                                        _descriptionController.text.isNotEmpty
                                        ? theme.colorScheme.primary.withValues(
                                            alpha: 0.12,
                                          )
                                        : theme.colorScheme.primary.withValues(
                                            alpha: 0.08,
                                          ),
                                    iconColor: theme.colorScheme.primary,
                                    textColor: theme.colorScheme.primary,
                                    borderColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.12),
                                  ),
                                  const SizedBox(width: kSpacing8),
                                  _buildActionPill(
                                    context: context,
                                    icon: PesaFlowIcons.wallet,
                                    label:
                                        accounts
                                            .where(
                                              (a) => a.id == _selectedAccountId,
                                            )
                                            .firstOrNull
                                            ?.name ??
                                        'Account',
                                    onTap: () => _showAccountPickerSheet(
                                      context,
                                      accounts,
                                      isDestination: false,
                                    ),
                                    backgroundColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.08),
                                    iconColor: theme.colorScheme.primary,
                                    textColor: theme.colorScheme.primary,
                                    borderColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.12),
                                  ),
                                  AnimatedSize(
                                    duration: MotionTokens.durationMicro,
                                    curve: MotionTokens.curveStandard,
                                    child: _transactionType == 'Transfer'
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              left: kSpacing8,
                                            ),
                                            child: _buildActionPill(
                                              context: context,
                                              icon: PesaFlowIcons.arrowForward,
                                              label:
                                                  accounts
                                                      .where(
                                                        (a) =>
                                                            a.id ==
                                                            _selectedDestinationAccountId,
                                                      )
                                                      .firstOrNull
                                                      ?.name ??
                                                  'To Account',
                                              onTap: () =>
                                                  _showAccountPickerSheet(
                                                    context,
                                                    accounts,
                                                    isDestination: true,
                                                  ),
                                              backgroundColor: context
                                                  .appColors
                                                  .transferColor
                                                  .withValues(alpha: 0.08),
                                              iconColor: context
                                                  .appColors
                                                  .transferColor,
                                              textColor: context
                                                  .appColors
                                                  .transferColor,
                                              borderColor: context
                                                  .appColors
                                                  .transferColor
                                                  .withValues(alpha: 0.12),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: kSpacing16),
                          ],
                        ),
                ),

                // BOTTOM HALF: Integrated Numpad
                ModernNumpad(
                  controller: _amountController,
                  isDoneLoading: _isSaving,
                  doneLabel: 'Save',
                  onDone: _isSaving ? null : _saveTransaction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
