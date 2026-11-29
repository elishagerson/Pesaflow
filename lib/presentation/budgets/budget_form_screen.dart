import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/color_helpers.dart';
import 'package:pesaflow/core/utils/currency_formatter.dart';
import 'package:pesaflow/core/utils/thousands_separator_input_formatter.dart';
import 'package:pesaflow/presentation/common/widgets/motion/haptic_pattern.dart';
import 'package:pesaflow/core/utils/icon_helpers.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/data/repositories/budget_repository.dart';
import 'package:pesaflow/presentation/common/ios/ios_list_section.dart';
import 'package:pesaflow/presentation/common/widgets/glass_card.dart';
import 'package:pesaflow/presentation/common/widgets/modern_date_selector.dart';
import 'package:pesaflow/presentation/common/widgets/staggered_animation.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/presentation/common/widgets/custom_toast.dart';
import 'package:pesaflow/presentation/common/widgets/squircle_border.dart';
import 'package:pesaflow/presentation/common/widgets/modern_dialog.dart';
import 'package:pesaflow/presentation/common/widgets/shake_widget.dart';

import 'package:pesaflow/data/database/daos/budget_group_dao.dart';
import 'package:pesaflow/presentation/common/widgets/floating_top_bar.dart';
import 'package:pesaflow/presentation/common/widgets/error_state.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

class BudgetFormScreen extends ConsumerStatefulWidget {
  final String? budgetId;
  final String? groupId;
  const BudgetFormScreen({this.budgetId, this.groupId, super.key});

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _capController = TextEditingController();
  String? _selectedCategoryId;
  String? _selectedGroupId;
  String _period = 'monthly';
  bool _rollover = false;
  String _rolloverType = 'none';
  double _threshold = 0.8;
  bool _isSaving = false;
  bool _shakeFields = false;
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);

  /// Comma-grouped shilling amount for editable fields (no currency prefix,
  /// because the field label already carries "Tsh"). Mirrors
  /// `BudgetSetupScreen._incomeInputText`.
  String _formatAmountInput(int cents) {
    if (cents <= 0) return '';
    return CurrencyFormatter.formatCents(cents)
        .replaceFirst(CurrencyFormatter.currencyPrefix, '')
        .trim();
  }

  bool get _isDirty {
    if (_isSaving) return false;
    return _nameController.text.trim().isNotEmpty ||
        _amountController.text.trim().isNotEmpty ||
        _selectedCategoryId != null;
  }

  void _onNameChanged() => setState(() {});
  void _onAmountChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.groupId;
    _nameController.addListener(_onNameChanged);
    _amountController.addListener(_onAmountChanged);
    if (widget.budgetId != null) {
      _loadExistingBudget();
    }
  }

  Future<void> _loadExistingBudget() async {
    final budget = await ref
        .read(budgetRepositoryProvider)
        .getBudgetById(widget.budgetId!);
    if (budget != null && mounted) {
      setState(() {
        _nameController.text = budget.name;
        _amountController.text = _formatAmountInput(budget.amount);
        _selectedCategoryId = budget.categoryId;
        _period = budget.period;
        _rollover = budget.rollover;
        _rolloverType = budget.rolloverType;
        _threshold = budget.notificationThreshold;
        _startDate = budget.period == 'monthly'
            ? DateTime(budget.startDate.year, budget.startDate.month, 1)
            : budget.startDate;
        if (budget.groupId != null) {
          _selectedGroupId = budget.groupId;
        }
        if (budget.rolloverCap != null) {
          _capController.text = _formatAmountInput(budget.rolloverCap!);
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _amountController.removeListener(_onAmountChanged);
    _nameController.dispose();
    _amountController.dispose();
    _capController.dispose();
    super.dispose();
  }

  Widget _buildLeadingIcon(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(kSpacing8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.125),
        borderRadius: BorderRadius.circular(AppTheme.radiusCompact),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) {
      PesaHaptics.error();
      setState(() => _shakeFields = true);
      Future.delayed(MotionTokens.durationSlow, () {
        if (mounted) setState(() => _shakeFields = false);
      });
      return;
    }

    final amountCents = CurrencyFormatter.parseToCents(_amountController.text);

    if (_selectedCategoryId == null) {
      CustomToast.show(
        context,
        message: 'Please select a category',
        type: ToastType.error,
      );
      return;
    }

    // A capped rollover without a cap silently falls back to uncapped in
    // BudgetEngine.computeRollover — require an explicit positive cap.
    if (_rollover &&
        _rolloverType == 'capped' &&
        (_capController.text.trim().isEmpty ||
            CurrencyFormatter.parseToCents(_capController.text) <= 0)) {
      CustomToast.show(
        context,
        message: 'Enter a rollover cap',
        type: ToastType.error,
      );
      return;
    }

    final repo = ref.read(budgetRepositoryProvider);
    int? rolloverCap;
    if (_rollover &&
        _rolloverType == 'capped' &&
        _capController.text.isNotEmpty) {
      rolloverCap = CurrencyFormatter.parseToCents(_capController.text);
    }

    setState(() => _isSaving = true);

    try {
      if (widget.budgetId != null) {
        final existing = await repo.getBudgetById(widget.budgetId!);
        if (existing != null) {
          await repo.updateBudgetWithPeriodAllocation(
            existing.copyWith(
              name: _nameController.text.trim(),
              categoryId: _selectedCategoryId!,
              groupId: Value(_selectedGroupId),
              period: _period,
              amount: amountCents,
              rollover: _rollover,
              rolloverType: _rolloverType,
              rolloverCap: Value(rolloverCap),
              notificationThreshold: _threshold,
            ),
          );
        }
      } else {
        await repo.createBudget(
          name: _nameController.text.trim(),
          categoryId: _selectedCategoryId!,
          groupId: _selectedGroupId,
          period: _period,
          amount: amountCents,
          rollover: _rollover,
          rolloverType: _rolloverType,
          rolloverCap: rolloverCap,
          startDate: _period == 'monthly'
              ? DateTime(_startDate.year, _startDate.month, 1)
              : _startDate,
          notificationThreshold: _threshold,
        );
      }
      ref.invalidate(budgetProgressProvider);
      ref.invalidate(activeBudgetsStreamProvider);
      ref.invalidate(budgetGroupsProvider);
      ref.invalidate(standaloneBudgetsProvider);
      if (mounted) {
        CustomToast.show(
          context,
          message: widget.budgetId != null
              ? 'Budget updated'
              : 'Budget created',
          type: ToastType.success,
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        CustomToast.show(context, message: 'Error: $e', type: ToastType.error);
      }
      setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteBudget() async {
    if (widget.budgetId == null) return;
    final confirm = await ModernDialog.show<bool>(
      context: context,
      title: Text(context.l10n.delete_budget),
      titleIcon: PesaFlowIcons.delete,
      iconColor: context.appColors.expenseColor,
      content: const Text(
        'This will permanently remove this budget and all its history.',
      ),
      actions: [
        TextButton(
          onPressed: () {
            PesaHaptics.light();
            Navigator.of(context, rootNavigator: true).pop(false);
          },
          child: Text(context.l10n.cancel_2),
        ),
        TextButton(
          onPressed: () {
            PesaHaptics.heavy();
            Navigator.of(context, rootNavigator: true).pop(true);
          },
          child: Text(
            'Delete',
            style: TextStyle(color: context.appColors.expenseColor),
          ),
        ),
      ],
    );

    if (confirm != true || !mounted) return;

    final repo = ref.read(budgetRepositoryProvider);
    final budgetId = widget.budgetId!;
    final name = _nameController.text.trim();

    // Pop the edit form immediately
    context.pop();

    try {
      await repo.deleteBudget(budgetId);
      ref.invalidate(budgetProgressProvider);
      ref.invalidate(activeBudgetsStreamProvider);
      ref.invalidate(budgetGroupsProvider);
      ref.invalidate(standaloneBudgetsProvider);
      if (mounted) {
        CustomToast.show(
          context,
          message: '"$name" deleted',
          type: ToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Error deleting budget: $e',
          type: ToastType.error,
        );
      }
    }
  }

  Widget _buildCategorySelector(List<dynamic> categories, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: kSpacing4,
            bottom: kSpacing10,
            top: kSpacing12,
          ),
          child: Text(
            'SELECT CATEGORY',
            style: context.ts(
              10,
              fontWeight: FontWeight.bold,
              color: context.appColors.textMedium,
              letterSpacing: 0.5,
            ),
          ),
        ),
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              final isSelected = cat.id == _selectedCategoryId;
              final color = hexToColor(cat.color);

              return Padding(
                padding: const EdgeInsets.only(right: kSpacing12),
                child: TactileSpringContainer(
                  haptic: HapticType.soft,
                  onTap: () {
                    PesaHaptics.light();
                    setState(() {
                      _selectedCategoryId = cat.id;
                    });
                  },
                  selectedColor: theme.colorScheme.onSurface,
                  child: AnimatedContainer(
                    duration: MotionTokens.durationExit,
                    width: 76,
                    decoration: ShapeDecoration(
                      color: isSelected
                          ? color.withValues(alpha: 0.15)
                          : theme.colorScheme.onSurface.withValues(alpha: 0.03),
                      shape: SquircleBorder(
                        side: BorderSide(
                          color: isSelected
                              ? color
                              : theme.colorScheme.outlineVariant,
                          width: isSelected ? 1.5 : 0.8,
                        ),
                        borderRadius: 14.0,
                      ),
                      shadows: isSelected
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.25),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          getCategoryIcon(cat.icon),
                          color: isSelected
                              ? color
                              : theme.colorScheme.onSurface,
                          size: 20,
                        ),
                        const SizedBox(height: kSpacing6),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: kSpacing4,
                          ),
                          child: Text(
                            cat.name,
                            style: context.ts(
                              10,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.7,
                                    ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
        AnimatedSize(
          duration: context.motionDuration(MotionTokens.durationNormal),
          curve: MotionTokens.curveStandard,
          alignment: Alignment.topCenter,
          child:
              categories
                  .where((c) => c.id == _selectedCategoryId)
                  .any((c) => c.name.toLowerCase() == 'emergencies')
              ? Padding(
                  padding: const EdgeInsets.only(top: kSpacing8),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: kSpacing16),
                    padding: const EdgeInsets.all(kSpacing10),
                    decoration: BoxDecoration(
                      color: context.appColors.dangerColor.withValues(
                        alpha: 0.08,
                      ),
                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                      border: Border.all(
                        color: context.appColors.dangerColor.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          PesaFlowIcons.emergency,
                          size: 16,
                          color: context.appColors.dangerColor,
                        ),
                        const SizedBox(width: kSpacing8),
                        Expanded(
                          child: Text(
                            'Unused emergency budget will automatically be moved to your savings at the end of the period.',
                            style: context.ts(
                              11,
                              fontWeight: FontWeight.w500,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: kSpacing12),
      ],
    );
  }

  Widget _buildBudgetHero(ThemeData theme, List<dynamic> categories) {
    final selectedCat = categories
        .where((c) => c.id == _selectedCategoryId)
        .firstOrNull;
    final themeColor = selectedCat != null
        ? hexToColor(selectedCat.color)
        : theme.colorScheme.primary;

    final int amountCents = CurrencyFormatter.parseToCents(
      _amountController.text,
    );
    final String formattedVal = CurrencyFormatter.formatCents(amountCents);

    final now = DateTime.now();
    final daysInPeriod = () {
      switch (_period) {
        case 'weekly':
          return 7;
        case 'biweekly':
          return 14;
        case 'monthly':
          return DateTime(now.year, now.month + 1, 0).day;
        case 'quarterly':
          return 90;
        case 'yearly':
          return 365;
        default:
          return 30;
      }
    }();

    final dailyAllowance = amountCents > 0
        ? (amountCents / daysInPeriod).round()
        : 0;
    final formattedDaily = CurrencyFormatter.formatCents(dailyAllowance);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(
        horizontal: kSpacing16,
        vertical: kSpacing12,
      ),
      padding: const EdgeInsets.all(kSpacing16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTheme.radiusDialog),
        border: Border.all(
          color: themeColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: themeColor.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.2 : 0.08,
            ),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppTheme.radiusCompact),
                  border: Border.all(color: themeColor.withValues(alpha: 0.3)),
                ),
                child: Center(
                  child: Icon(
                    selectedCat != null
                        ? getCategoryIcon(selectedCat.icon)
                        : PesaFlowIcons.budgets,
                    color: themeColor,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: kSpacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nameController.text.trim().isEmpty
                          ? 'New Budget'
                          : _nameController.text.trim(),
                      style: context.ts(16, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: kSpacing2),
                    Text(
                      selectedCat != null
                          ? selectedCat.name
                          : 'Select a category below',
                      style: context.ts(
                        12,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.55,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: kSpacing10,
                  vertical: kSpacing4,
                ),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  border: Border.all(color: themeColor.withValues(alpha: 0.25)),
                ),
                child: Text(
                  _period.toUpperCase(),
                  style: context.ts(
                    11,
                    fontWeight: FontWeight.w700,
                    color: themeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Allocation: ',
                style: context.ts(12, color: context.appColors.textMedium),
              ),
              Text(
                formattedVal,
                style: AppTheme.getMonospaceStyle(
                  context.ts(24, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          if (amountCents > 0) ...[
            const SizedBox(height: kSpacing10),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpacing12,
                vertical: kSpacing8,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(AppTheme.radiusCompact),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.2,
                  ),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Icon(PesaFlowIcons.lightbulb, size: 15, color: themeColor),
                    const SizedBox(width: kSpacing8),
                    Text(
                      'Daily spending allowance: ',
                      style: context.ts(
                        11,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                    Text(
                      '~$formattedDaily / day',
                      style: context.ts(
                        12,
                        fontWeight: FontWeight.w700,
                        color: themeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesFutureProvider);
    final isEditing = widget.budgetId != null;

    Widget sectionLabel(String label) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpacing16,
          kSpacing8,
          kSpacing16,
          kSpacing6,
        ),
        child: Text(
          label,
          style: context.ts(
            13,
            fontWeight: FontWeight.w600,
            color: context.appColors.textMedium,
            letterSpacing: 0.3,
          ),
        ),
      );
    }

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
              onPressed: () =>
                  Navigator.of(context, rootNavigator: true).pop(false),
              child: Text(context.l10n.keep_editing),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appColors.expenseColor,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: () =>
                  Navigator.of(context, rootNavigator: true).pop(true),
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
          child: Column(
            children: [
              FloatingTopBar(
                title: isEditing ? 'Edit Budget' : 'New Budget',
                padding: const EdgeInsets.fromLTRB(
                  kSpacing20,
                  kSpacing8,
                  kSpacing20,
                  kSpacing16,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        categoriesAsync.maybeWhen(
                          data: (cats) => _buildBudgetHero(theme, cats),
                          orElse: () => _buildBudgetHero(theme, []),
                        ),
                        const SizedBox(height: kSpacing16),
                        sectionLabel('BUDGET DETAILS'),
                        StaggeredFadeSlide(
                          index: 0,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: GlassCard(
                              padding: const EdgeInsets.all(kSpacing16),
                              borderRadius: AppTheme.radiusCard,
                              child: Column(
                                children: [
                                  ShakeWidget(
                                    shaking: _shakeFields,
                                    child: _InteractiveInputRow(
                                      controller: _nameController,
                                      label: 'Budget Name',
                                      hint: 'e.g. Monthly Food',
                                      icon: PesaFlowIcons.label,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      validator: (v) {
                                        if (v == null || v.trim().isEmpty) {
                                          return 'Enter a budget name';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: kSpacing16),
                                  categoriesAsync.when(
                                    data: (cats) =>
                                        _buildCategorySelector(cats, theme),
                                    loading: () => const SizedBox(
                                      height: 48,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                    error: (e, _) => ErrorState(
                                      title: 'Could not load categories',
                                      message: '$e',
                                    ),
                                  ),
                                  const SizedBox(height: kSpacing8),
                                  ShakeWidget(
                                    shaking: _shakeFields,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _InteractiveInputRow(
                                          controller: _amountController,
                                          label: 'Budget Amount (Tsh)',
                                          hint: 'e.g. 300,000',
                                          icon: PesaFlowIcons.cash,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            ThousandsSeparatorInputFormatter(),
                                          ],
                                          validator: (v) {
                                            if (v == null || v.isEmpty) {
                                              return 'Enter a valid amount';
                                            }
                                            final val =
                                                CurrencyFormatter.parseToCents(
                                                  v,
                                                );
                                            if (val <= 0) {
                                              return 'Enter a valid amount';
                                            }
                                            return null;
                                          },
                                          style: context.ts(
                                            14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: kSpacing10),
                                        SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: [
                                              ...[
                                                50000,
                                                100000,
                                                250000,
                                                500000,
                                                1000000,
                                              ].map((tsh) {
                                                final label = tsh >= 1000000
                                                    ? '+${tsh ~/ 1000000}M'
                                                    : '+${tsh ~/ 1000}K';
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        right: kSpacing8,
                                                      ),
                                                  child: InkWell(
                                                    onTap: () {
                                                      PesaHaptics.selection();
                                                      final currentCents =
                                                          CurrencyFormatter.parseToCents(
                                                            _amountController
                                                                .text,
                                                          );
                                                      _amountController.text =
                                                          _formatAmountInput(
                                                            currentCents +
                                                                (tsh * 100),
                                                          );
                                                      setState(() {});
                                                    },
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          AppTheme.radiusPill,
                                                        ),
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal:
                                                                kSpacing10,
                                                            vertical: kSpacing5,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: theme
                                                            .colorScheme
                                                            .surfaceContainerHighest
                                                            .withValues(
                                                              alpha: 0.4,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              AppTheme
                                                                  .radiusPill,
                                                            ),
                                                        border: Border.all(
                                                          color: theme
                                                              .colorScheme
                                                              .outlineVariant
                                                              .withValues(
                                                                alpha: 0.20,
                                                              ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        label,
                                                        style: context.ts(
                                                          11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: theme
                                                              .colorScheme
                                                              .onSurface,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }),
                                              if (_amountController
                                                  .text
                                                  .isNotEmpty)
                                                InkWell(
                                                  onTap: () {
                                                    PesaHaptics.light();
                                                    _amountController.clear();
                                                    setState(() {});
                                                  },
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AppTheme.radiusPill,
                                                      ),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal:
                                                              kSpacing10,
                                                          vertical: kSpacing5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: theme
                                                          .colorScheme
                                                          .error
                                                          .withValues(
                                                            alpha: 0.1,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            AppTheme.radiusPill,
                                                          ),
                                                      border: Border.all(
                                                        color: theme
                                                            .colorScheme
                                                            .error
                                                            .withValues(
                                                              alpha: 0.25,
                                                            ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'Clear',
                                                      style: context.ts(
                                                        11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: theme
                                                            .colorScheme
                                                            .error,
                                                      ),
                                                    ),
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
                          ),
                        ),
                        const SizedBox(height: kSpacing8),
                        sectionLabel('PERIOD'),
                        StaggeredFadeSlide(
                          index: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: GlassCard(
                              padding: const EdgeInsets.all(kSpacing6),
                              borderRadius: AppTheme.radiusCard,
                              child: SizedBox(
                                width: double.infinity,
                                child: CupertinoSlidingSegmentedControl<String>(
                                  groupValue: _period,
                                  backgroundColor: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.05),
                                  thumbColor: theme.colorScheme.surface,
                                  children: {
                                    'weekly': Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: kSpacing10,
                                        vertical: kSpacing8,
                                      ),
                                      child: Text(
                                        'Week',
                                        style: context.ts(
                                          12,
                                          fontWeight: FontWeight.bold,
                                          color: _period == 'weekly'
                                              ? theme.colorScheme.primary
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    'biweekly': Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: kSpacing10,
                                        vertical: kSpacing8,
                                      ),
                                      child: Text(
                                        '2 Wk',
                                        style: context.ts(
                                          12,
                                          fontWeight: FontWeight.bold,
                                          color: _period == 'biweekly'
                                              ? theme.colorScheme.primary
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    'monthly': Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: kSpacing10,
                                        vertical: kSpacing8,
                                      ),
                                      child: Text(
                                        'Month',
                                        style: context.ts(
                                          12,
                                          fontWeight: FontWeight.bold,
                                          color: _period == 'monthly'
                                              ? theme.colorScheme.primary
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    'yearly': Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: kSpacing10,
                                        vertical: kSpacing8,
                                      ),
                                      child: Text(
                                        'Year',
                                        style: context.ts(
                                          12,
                                          fontWeight: FontWeight.bold,
                                          color: _period == 'yearly'
                                              ? theme.colorScheme.primary
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  },
                                  onValueChanged: (v) {
                                    if (v != null) {
                                      PesaHaptics.selection();
                                      setState(() {
                                        _period = v;
                                        if (v == 'monthly') {
                                          _startDate = DateTime(
                                            _startDate.year,
                                            _startDate.month,
                                            1,
                                          );
                                        }
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: kSpacing8),
                        ref
                            .watch(budgetGroupsProvider)
                            .maybeWhen(
                              data: (groups) {
                                if (groups.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    sectionLabel('BUDGET GROUP'),
                                    _buildGroupSelector(groups, theme),
                                    const SizedBox(height: kSpacing8),
                                  ],
                                );
                              },
                              orElse: () => const SizedBox.shrink(),
                            ),
                        sectionLabel('START DATE'),
                        StaggeredFadeSlide(
                          index: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: GlassCard(
                              padding: const EdgeInsets.all(kSpacing8),
                              borderRadius: AppTheme.radiusCard,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ModernDateSelector(
                                    labelText: _period == 'monthly'
                                        ? 'Start Month (Starts 1st)'
                                        : 'Start Date',
                                    value: _startDate,
                                    prefixIcon: PesaFlowIcons.calendar,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2030),
                                    onChanged: (d) => setState(
                                      () => _startDate = _period == 'monthly'
                                          ? DateTime(d.year, d.month, 1)
                                          : d,
                                    ),
                                  ),
                                  if (_period == 'monthly')
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: kSpacing4,
                                        left: kSpacing8,
                                        bottom: kSpacing4,
                                      ),
                                      child: Text(
                                        'Tracking automatically starts from the 1st day of the month',
                                        style: context.ts(
                                          11,
                                          color: context.appColors.textMedium,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: kSpacing8),
                        IosListSection(
                          header: 'ROLLOVER',
                          rows: [
                            IosListRow(
                              leading: _buildLeadingIcon(
                                PesaFlowIcons.replay,
                                context.appColors.transferColor,
                              ),
                              title: Text(context.l10n.enable_rollover),
                              subtitle: const Text(
                                'Unused budget carries to next period',
                              ),
                              trailing: CupertinoSwitch(
                                value: _rollover,
                                activeTrackColor: theme.colorScheme.primary,
                                onChanged: (v) {
                                  PesaHaptics.light();
                                  setState(() {
                                    _rollover = v;
                                    if (v && _rolloverType == 'none') {
                                      _rolloverType = 'all';
                                    }
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        AnimatedSize(
                          duration: context.motionDuration(
                            MotionTokens.durationNormal,
                          ),
                          curve: MotionTokens.curveStandard,
                          alignment: Alignment.topCenter,
                          child: _rollover
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    left: kSpacing16,
                                    right: kSpacing16,
                                    top: kSpacing8,
                                  ),
                                  child: GlassCard(
                                    padding: const EdgeInsets.all(kSpacing6),
                                    borderRadius: AppTheme.radiusCard,
                                    child: Column(
                                      children: [
                                        SizedBox(
                                          width: double.infinity,
                                          child: CupertinoSlidingSegmentedControl<String>(
                                            groupValue: _rolloverType == 'none'
                                                ? 'all'
                                                : _rolloverType,
                                            backgroundColor: theme
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.05),
                                            thumbColor:
                                                theme.colorScheme.surface,
                                            children: {
                                              'all': Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: kSpacing12,
                                                      vertical: kSpacing8,
                                                    ),
                                                child: Text(
                                                  'All',
                                                  style: context.ts(
                                                    12,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        _rolloverType == 'all'
                                                        ? theme
                                                              .colorScheme
                                                              .primary
                                                        : theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                              'capped': Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: kSpacing12,
                                                      vertical: kSpacing8,
                                                    ),
                                                child: Text(
                                                  'Capped',
                                                  style: context.ts(
                                                    12,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        _rolloverType ==
                                                            'capped'
                                                        ? theme
                                                              .colorScheme
                                                              .primary
                                                        : theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                            },
                                            onValueChanged: (v) {
                                              if (v != null) {
                                                PesaHaptics.selection();
                                                setState(
                                                  () => _rolloverType = v,
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                        AnimatedSize(
                                          duration: context.motionDuration(
                                            MotionTokens.durationNormal,
                                          ),
                                          curve: MotionTokens.curveStandard,
                                          alignment: Alignment.topCenter,
                                          child: _rolloverType == 'capped'
                                              ? Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: kSpacing10,
                                                      ),
                                                  child: ShakeWidget(
                                                    shaking: _shakeFields,
                                                    child: _InteractiveInputRow(
                                                      controller:
                                                          _capController,
                                                      label:
                                                          'Max Rollover (Tsh)',
                                                      hint: 'e.g. 50,000',
                                                      icon: PesaFlowIcons
                                                          .upcoming,
                                                      keyboardType:
                                                          TextInputType.number,
                                                      inputFormatters: [
                                                        ThousandsSeparatorInputFormatter(),
                                                      ],
                                                      validator: (v) {
                                                        if (_rollover &&
                                                            _rolloverType ==
                                                                'capped' &&
                                                            (v == null ||
                                                                v
                                                                    .trim()
                                                                    .isEmpty ||
                                                                CurrencyFormatter.parseToCents(
                                                                      v,
                                                                    ) <=
                                                                    0)) {
                                                          return 'Enter a rollover cap';
                                                        }
                                                        return null;
                                                      },
                                                      style: context.ts(
                                                        14,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: kSpacing8),
                        sectionLabel('ALERT THRESHOLD'),
                        StaggeredFadeSlide(
                          index: 4,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: GlassCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: kSpacing16,
                                vertical: kSpacing12,
                              ),
                              borderRadius: AppTheme.radiusCard,
                              elevation: CardElevation.medium,
                              child: Builder(
                                builder: (context) {
                                  final Color thresholdColor =
                                      _threshold >= 0.85
                                      ? context.appColors.expenseColor
                                      : (_threshold >= 0.75
                                            ? context.appColors.transferColor
                                            : context.appColors.incomeColor);

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          _buildLeadingIcon(
                                            PesaFlowIcons.notification,
                                            thresholdColor,
                                          ),
                                          const SizedBox(width: kSpacing12),
                                          Expanded(
                                            child: Text(
                                              'Notify when spending reaches',
                                              style: context.ts(
                                                12,
                                                fontWeight: FontWeight.w500,
                                                color: theme
                                                    .colorScheme
                                                    .onSurface
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                          ),
                                          AnimatedDefaultTextStyle(
                                            duration: MotionTokens.durationExit,
                                            style: context.ts(
                                              14,
                                              fontWeight: FontWeight.w700,
                                              color: thresholdColor,
                                            ),
                                            child: Text(
                                              '${(_threshold * 100).round()}%',
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: kSpacing12),
                                      SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 4,
                                          activeTrackColor: thresholdColor,
                                          inactiveTrackColor: thresholdColor
                                              .withValues(alpha: 0.2),
                                          thumbColor: thresholdColor,
                                          overlayColor: thresholdColor
                                              .withValues(alpha: 0.1),
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                enabledThumbRadius: 8,
                                              ),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                overlayRadius: 16,
                                              ),
                                          valueIndicatorShape:
                                              const RectangularSliderValueIndicatorShape(),
                                          valueIndicatorColor: thresholdColor,
                                          valueIndicatorTextStyle: context.ts(
                                            12,
                                            color: context.appColors.onBgColor,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        child: Slider(
                                          value: _threshold,
                                          min: 0.5,
                                          max: 1.0,
                                          divisions: 10,
                                          label:
                                              '${(_threshold * 100).round()}%',
                                          onChanged: (v) {
                                            if (v != _threshold) {
                                              PesaHaptics.selection();
                                              setState(() => _threshold = v);
                                            }
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: kSpacing32),
                        StaggeredFadeSlide(
                          index: 5,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: TactileSpringContainer(
                              onTap: _isSaving
                                  ? null
                                  : () {
                                      PesaHaptics.medium();
                                      _save();
                                    },
                              selectedColor: theme.colorScheme.onSurface,
                              child: AnimatedOpacity(
                                duration: MotionTokens.durationFast,
                                opacity: _isSaving ? 0.7 : 1.0,
                                child: Container(
                                  width: double.infinity,
                                  height: 50,
                                  alignment: Alignment.center,
                                  decoration: ShapeDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        theme.colorScheme.primary,
                                        theme.colorScheme.primary.withValues(
                                          alpha: 0.8,
                                        ),
                                      ],
                                    ),
                                    shape: const SquircleBorder(
                                      borderRadius: 24.0,
                                    ),
                                    shadows: [
                                      BoxShadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.3),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: MotionTokens.durationMicro,
                                    child: _isSaving
                                        ? SizedBox(
                                            key: const ValueKey('loading'),
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color:
                                                  context.appColors.onBgColor,
                                            ),
                                          )
                                        : Text(
                                            isEditing
                                                ? 'Update Budget'
                                                : 'Create Budget',
                                            key: const ValueKey('label'),
                                            style: context.ts(
                                              14,
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  context.appColors.onBgColor,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (isEditing) ...[
                          const SizedBox(height: kSpacing16),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpacing16,
                            ),
                            child: TactileSpringContainer(
                              onTap: () {
                                PesaHaptics.heavy();
                                _deleteBudget();
                              },
                              selectedColor: theme.colorScheme.onSurface,
                              child: Container(
                                width: double.infinity,
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: context.appColors.expenseColor
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusDialog,
                                  ),
                                  border: Border.all(
                                    color: context.appColors.expenseColor
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      PesaFlowIcons.delete,
                                      size: 18,
                                      color: context.appColors.expenseColor,
                                    ),
                                    const SizedBox(width: kSpacing8),
                                    Text(
                                      'Delete Budget',
                                      style: context.ts(
                                        15,
                                        fontWeight: FontWeight.w600,
                                        color: context.appColors.expenseColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: kSpacing40),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupSelector(
    List<BudgetGroupWithChildren> groups,
    ThemeData theme,
  ) {
    return StaggeredFadeSlide(
      index: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kSpacing16),
        child: GlassCard(
          padding: const EdgeInsets.all(kSpacing12),
          borderRadius: AppTheme.radiusCard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: kSpacing8,
                runSpacing: kSpacing8,
                children: [
                  ChoiceChip(
                    label: Text(context.l10n.none_standalone),
                    selected: _selectedGroupId == null,
                    onSelected: (selected) {
                      if (selected) {
                        PesaHaptics.selection();
                        setState(() => _selectedGroupId = null);
                      }
                    },
                    selectedColor: theme.colorScheme.primary.withValues(
                      alpha: 0.15,
                    ),
                  ),
                  for (final g in groups)
                    ChoiceChip(
                      avatar: Icon(
                        _getGroupIcon(g.group.groupType),
                        size: 16,
                        color: hexToColor(g.group.color),
                      ),
                      label: Text(g.group.name),
                      selected: _selectedGroupId == g.group.id,
                      onSelected: (selected) {
                        PesaHaptics.selection();
                        setState(() {
                          _selectedGroupId = selected ? g.group.id : null;
                        });
                      },
                      selectedColor: hexToColor(g.group.color)
                          .withValues(alpha: 0.15),
                    ),
                ],
              ),
              if (_selectedGroupId != null) ...[
                const SizedBox(height: kSpacing8),
                Builder(
                  builder: (context) {
                    final selectedGroup = groups
                        .where((g) => g.group.id == _selectedGroupId)
                        .firstOrNull;
                    if (selectedGroup == null) return const SizedBox.shrink();
                    final remaining =
                        selectedGroup.group.allocatedAmount -
                        selectedGroup.totalAllocated;
                    return Text(
                      'Group budget: ${CurrencyFormatter.formatCents(selectedGroup.group.allocatedAmount)} (${remaining >= 0 ? "${CurrencyFormatter.formatCents(remaining)} available" : "over-allocated"})',
                      style: context.ts(
                        11,
                        color: context.appColors.textMedium,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _getGroupIcon(String type) {
    return switch (type) {
      'needs' => PesaFlowIcons.home,
      'wants' => PesaFlowIcons.shoppingBag,
      'investments' => PesaFlowIcons.income,
      _ => PesaFlowIcons.budgets,
    };
  }
}

class _InteractiveInputRow extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final String? Function(String?)? validator;
  final TextStyle? style;
  final List<TextInputFormatter>? inputFormatters;

  const _InteractiveInputRow({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
    this.style,
    this.inputFormatters,
  });

  @override
  State<_InteractiveInputRow> createState() => _InteractiveInputRowState();
}

class _InteractiveInputRowState extends State<_InteractiveInputRow> {
  bool _isFocused = false;
  bool _showClear = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_updateClearState);
    _showClear = widget.controller.text.isNotEmpty;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_updateClearState);
    super.dispose();
  }

  void _updateClearState() {
    final show = widget.controller.text.isNotEmpty;
    if (show != _showClear) {
      setState(() => _showClear = show);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Focus(
      onFocusChange: (hasFocus) {
        setState(() => _isFocused = hasFocus);
      },
      child: AnimatedContainer(
        duration: MotionTokens.durationExit,
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacing16,
          vertical: kSpacing6,
        ),
        decoration: ShapeDecoration(
          color: _isFocused
              ? theme.colorScheme.primary.withValues(alpha: 0.04)
              : theme.colorScheme.onSurface.withValues(alpha: 0.03),
          shape: SquircleBorder(
            side: BorderSide(
              color: _isFocused
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: _isFocused ? 1.8 : 0.8,
            ),
            borderRadius: 24.0,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: MotionTokens.durationExit,
              padding: const EdgeInsets.all(kSpacing10),
              decoration: ShapeDecoration(
                color: _isFocused
                    ? theme.colorScheme.primary.withValues(alpha: 0.1)
                    : theme.colorScheme.onSurface.withValues(alpha: 0.04),
                shape: const SquircleBorder(borderRadius: 14.0),
              ),
              child: Icon(
                widget.icon,
                color: _isFocused
                    ? theme.colorScheme.primary
                    : onSurface.withValues(alpha: 0.6),
                size: 18,
              ),
            ),
            const SizedBox(width: kSpacing14),
            Expanded(
              child: TextFormField(
                controller: widget.controller,
                keyboardType: widget.keyboardType,
                inputFormatters: widget.inputFormatters,
                textCapitalization: widget.textCapitalization,
                style:
                    widget.style ?? context.ts(15, fontWeight: FontWeight.w600),
                validator: widget.validator,
                decoration: InputDecoration(
                  filled: false,
                  labelText: widget.label,
                  labelStyle: context.ts(
                    12,
                    color: _isFocused
                        ? theme.colorScheme.primary
                        : onSurface.withValues(alpha: 0.5),
                    fontWeight: FontWeight.bold,
                  ),
                  hintText: widget.hint,
                  hintStyle: context.ts(
                    14,
                    color: context.appColors.textMedium,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: kSpacing6,
                  ),
                ),
              ),
            ),
            if (_showClear && _isFocused)
              TactileSpringContainer(
                haptic: HapticType.soft,
                onTap: () {
                  widget.controller.clear();
                },
                selectedColor: theme.colorScheme.onSurface,
                child: Padding(
                  padding: const EdgeInsets.all(kSpacing6),
                  child: Icon(
                    PesaFlowIcons.cancel,
                    color: onSurface.withValues(alpha: 0.3),
                    size: 18,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
