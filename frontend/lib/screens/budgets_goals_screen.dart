import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/savings_goal.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';

class BudgetsGoalsScreen extends StatefulWidget {
  final bool openGoalForm;
  const BudgetsGoalsScreen({super.key, this.openGoalForm = false});

  @override
  State<BudgetsGoalsScreen> createState() => _BudgetsGoalsScreenState();
}

class _BudgetsGoalsScreenState extends State<BudgetsGoalsScreen> {
  bool _showGoalForm = false;
  bool _showArchived = true;
  final _goalTitleController = TextEditingController();
  final _goalTargetController = TextEditingController();
  final _goalFocusNode = FocusNode();

  static const _capCategories = [
    'food',
    'transport',
    'studies',
    'leisure',
    'health',
    'housing',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.openGoalForm) {
      _showGoalForm = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goalFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _goalTitleController.dispose();
    _goalTargetController.dispose();
    _goalFocusNode.dispose();
    super.dispose();
  }

  IconData _categoryIcon(String category) => switch (category.toLowerCase()) {
        'food' => Icons.restaurant_rounded,
        'transport' => Icons.directions_bus_rounded,
        'studies' => Icons.school_outlined,
        'leisure' => Icons.movie_outlined,
        'health' => Icons.favorite_border_rounded,
        'housing' => Icons.home_outlined,
        _ => Icons.category_outlined,
      };

  void _openGoalForm() {
    setState(() => _showGoalForm = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _goalFocusNode.requestFocus();
    });
  }

  Future<void> _submitGoal(
    BudgetProvider budget,
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    final title = _goalTitleController.text.trim();
    final targetEntered = double.tryParse(
          _goalTargetController.text.trim().replaceAll(',', '.'),
        ) ??
        0;
    if (title.isEmpty || targetEntered <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isFr
                ? 'Entrez un titre et un montant valides.'
                : s.isAr
                    ? 'أدخل عنوانًا ومبلغًا صحيحين.'
                    : 'Enter a valid goal title and amount.',
          ),
        ),
      );
      return;
    }
    await budget.addGoal(
      title: title,
      targetMad: settings.convertToMad(targetEntered),
      icon: 'flag',
    );
    if (!mounted) return;
    _goalTitleController.clear();
    _goalTargetController.clear();
    FocusScope.of(context).unfocus();
    setState(() => _showGoalForm = false);
  }

  Future<void> _confirmDeleteGoal(
    BuildContext context,
    BudgetProvider budget,
    SavingsGoal goal,
    MizaStrings s,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final theme = Theme.of(ctx);
        final colors = theme.colorScheme;
        return AlertDialog(
          backgroundColor: isDark ? MizaColors.darkCard : MizaColors.lightCard,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: isDark ? MizaColors.darkOutline : MizaColors.lightOutline,
            ),
          ),
          title: Text(s.deleteGoalTitle, style: theme.textTheme.titleLarge),
          content: Text(
            s.isFr
                ? 'Supprimer définitivement "${goal.title}" ?'
                : s.isAr
                    ? 'هل تريد حذف "${goal.title}" نهائيًا؟'
                    : 'Are you sure you want to permanently delete "${goal.title}"?',
            style: theme.textTheme.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(s.delete),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) await budget.deleteGoal(goal.id);
  }

  Future<void> _showEditMonthlyLimitDialog(
    BudgetProvider budget,
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditMonthlyLimitDialog(
        budget: budget,
        settings: settings,
        s: s,
      ),
    );
  }

  Future<void> _showAddOrEditCapDialog(
    BudgetProvider budget,
    SettingsProvider settings,
    MizaStrings s, {
    String? initialCategory,
    double? initialLimitMad,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditCategoryCapDialog(
        budget: budget,
        settings: settings,
        s: s,
        categories: _capCategories,
        initialCategory: initialCategory,
        initialLimitMad: initialLimitMad,
      ),
    );
  }

  Future<void> _showGoalAchievedModal(
    BudgetProvider budget,
    SettingsProvider settings,
    SavingsGoal goal,
    MizaStrings s, {
    bool autoDismiss = true,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    var dialogOpen = true;
    Timer? autoCloseTimer;

    if (autoDismiss) {
      autoCloseTimer = Timer(const Duration(milliseconds: 3500), () {
        if (dialogOpen && mounted) {
          Navigator.of(context, rootNavigator: true).maybePop();
        }
      });
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: s.goalAchieved,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      pageBuilder: (ctx, _, __) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Center(
          child: Container(
            width: 310,
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? MizaColors.darkCard : MizaColors.lightCard,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark ? MizaColors.darkOutline : MizaColors.lightOutline,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: MizaColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events_outlined,
                      color: MizaColors.onPrimary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: MizaColors.secondary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 14,
                          color: MizaColors.onSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          s.isFr
                              ? '100% Atteint'
                              : s.isAr
                                  ? 'مكتمل 100%'
                                  : '100% Reached',
                          style: const TextStyle(
                            color: MizaColors.onSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.goalAchieved,
                    style: TextStyle(
                      color: isDark ? MizaColors.darkText : MizaColors.lightText,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.isFr
                        ? 'Vous avez atteint ${settings.formatFromMad(goal.targetMad)} pour ${goal.title}.'
                        : s.isAr
                            ? 'وصلت إلى ${settings.formatFromMad(goal.targetMad)} لهدف ${goal.title}.'
                            : 'You reached ${settings.formatFromMad(goal.targetMad)} for ${goal.title}. Alert saved to Notifications.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark ? MizaColors.darkMuted : MizaColors.lightMuted,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: MizaColors.secondary,
                        foregroundColor: MizaColors.onSecondary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () {
                        autoCloseTimer?.cancel();
                        Navigator.of(ctx).pop();
                        _openGoalForm();
                      },
                      child: Text(
                        s.isFr
                            ? 'Nouvel objectif'
                            : s.isAr
                                ? 'هدف جديد'
                                : 'Start Next Goal',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark
                            ? MizaColors.darkElevated
                            : MizaColors.lightElevated,
                        foregroundColor:
                            isDark ? MizaColors.darkText : MizaColors.lightText,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () async {
                        autoCloseTimer?.cancel();
                        Navigator.of(ctx).pop();
                        await budget.archiveGoal(goal.id);
                      },
                      child: Text(
                        s.isFr
                            ? 'Archiver'
                            : s.isAr
                                ? 'أرشفة الهدف'
                                : 'Archive Goal',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    dialogOpen = false;
    autoCloseTimer?.cancel();
  }

  Future<void> _deposit(
    BudgetProvider budget,
    SettingsProvider settings,
    SavingsGoal goal,
    double amountMad,
    MizaStrings s,
  ) async {
    final wasCompleted = goal.isCompleted;
    await budget.addToGoal(goal.id, amountMad);
    if (!mounted) return;
    final updated = budget.goals.where((g) => g.id == goal.id).firstOrNull;
    if (!wasCompleted && updated != null && updated.isCompleted) {
      await _showGoalAchievedModal(
        budget,
        settings,
        updated,
        s,
        autoDismiss: true,
      );
    }
  }

  Future<void> _showCustomGoalDepositSheet(
    BudgetProvider budget,
    SettingsProvider settings,
    SavingsGoal goal,
    MizaStrings s,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? MizaColors.darkCard : MizaColors.lightCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(
          color: isDark ? MizaColors.darkOutline : MizaColors.lightOutline,
        ),
      ),
      builder: (_) => _GoalDepositSheet(
        goal: goal,
        settings: settings,
        s: s,
      ),
    );
    if (amount == null || amount <= 0 || !mounted) return;
    await _deposit(
      budget,
      settings,
      goal,
      settings.convertToMad(amount),
      s,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? MizaColors.darkSurface : MizaColors.lightSurface;
    final card = isDark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = isDark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final text = isDark ? MizaColors.darkText : MizaColors.lightText;
    final muted = isDark ? MizaColors.darkMuted : MizaColors.lightMuted;
    final outline = isDark ? MizaColors.darkOutline : MizaColors.lightOutline;

    final settings = context.watch<SettingsProvider>();
    final budget = context.watch<BudgetProvider>();
    final expenses = context.watch<ExpenseProvider>().expenses;
    final s = MizaStrings.of(context);
    final spent = budget.spentThisMonth(expenses);
    final remaining = budget.remainingThisMonth(expenses);
    final spentRatio = budget.monthlyLimit <= 0
        ? 0.0
        : (spent / budget.monthlyLimit).clamp(0.0, 1.0);
    final capEntries = budget.categoryCaps.entries.toList();

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            Row(
              children: [
                Material(
                  color: card,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: text,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    s.budgetsAndGoals,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: text,
                          fontSize: 18,
                        ),
                  ),
                ),
                Material(
                  color: isDark ? Colors.white : MizaColors.dockBg,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: _openGoalForm,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.add_rounded,
                        size: 22,
                        color: isDark ? MizaColors.dockBg : Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: MizaColors.primary,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        s.isFr
                            ? 'Budget mensuel'
                            : s.isAr
                                ? 'الميزانية الشهرية'
                                : 'Monthly Budget',
                        style: const TextStyle(
                          color: MizaColors.onPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () =>
                            _showEditMonthlyLimitDialog(budget, settings, s),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: MizaColors.dockBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            s.isFr
                                ? 'Modifier'
                                : s.isAr
                                    ? 'تعديل'
                                    : 'Edit Limit',
                            style: const TextStyle(
                              color: MizaColors.onDock,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    settings.formatFromMad(budget.monthlyLimit),
                    style: const TextStyle(
                      color: MizaColors.onPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 30,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: spentRatio,
                      minHeight: 7,
                      backgroundColor: Colors.black.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        MizaColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.isFr
                        ? '${settings.formatFromMad(spent)} dépensés · ${settings.formatFromMad(remaining)} restants'
                        : s.isAr
                            ? 'مصروف ${settings.formatFromMad(spent)} · متبقي ${settings.formatFromMad(remaining)}'
                            : '${settings.formatFromMad(spent)} spent · ${settings.formatFromMad(remaining)} remaining',
                    style: const TextStyle(
                      color: MizaColors.onPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Text(
                  s.isFr
                      ? 'Plafonds par catégorie'
                      : s.isAr
                          ? 'سقوف الفئات'
                          : 'Category Caps',
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => _showAddOrEditCapDialog(budget, settings, s),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      s.isFr
                          ? '+ Plafond'
                          : s.isAr
                              ? '+ إضافة سقف'
                              : '+ Add Cap',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (capEntries.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: outline.withValues(alpha: 0.6)),
                ),
                child: Text(
                  s.isFr
                      ? 'Aucun plafond. Touchez + Plafond pour limiter une catégorie.'
                      : s.isAr
                          ? 'لا توجد سقوف بعد. اضغط + إضافة سقف.'
                          : 'No category caps yet. Tap + Add Cap to limit spending.',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: capEntries.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.55,
                ),
                itemBuilder: (context, index) {
                  final entry = capEntries[index];
                  final catKey = entry.key;
                  final capLimit = entry.value;
                  final catSpent = budget.categorySpentThisMonth(expenses, catKey);
                  final progress = budget.categoryProgress(expenses, catKey);
                  final pct = (progress * 100).round();
                  final isExceeded = progress >= 1.0;
                  final isWarning = progress >= 0.8 && !isExceeded;
                  return Material(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      onTap: () => _showAddOrEditCapDialog(
                        budget,
                        settings,
                        s,
                        initialCategory: catKey,
                        initialLimitMad: capLimit,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isExceeded
                                ? MizaColors.error.withValues(alpha: 0.6)
                                : isWarning
                                    ? MizaColors.secondary.withValues(alpha: 0.7)
                                    : outline.withValues(
                                        alpha: isDark ? 0.9 : 0.6,
                                      ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(_categoryIcon(catKey), size: 18, color: text),
                                const Spacer(),
                                Text(
                                  '$pct%',
                                  style: TextStyle(
                                    color: isExceeded
                                        ? MizaColors.error
                                        : isWarning
                                            ? MizaColors.secondary
                                            : text,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.categoryName(catKey),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: text,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${settings.formatAmountOnly(catSpent, decimals: 0)} / ${settings.formatFromMad(capLimit, decimals: 0)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 11.8,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  s.isFr
                      ? 'Objectifs d’épargne'
                      : s.isAr
                          ? 'أهداف الادخار'
                          : 'Savings Goals',
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    setState(() => _showGoalForm = !_showGoalForm);
                    if (_showGoalForm) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _goalFocusNode.requestFocus();
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      _showGoalForm
                          ? (s.isFr
                              ? 'Fermer'
                              : s.isAr
                                  ? 'إغلاق'
                                  : 'Close')
                          : '+ ${s.quickAddGoal}',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_showGoalForm) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: outline.withValues(alpha: isDark ? 0.9 : 0.6),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _goalTitleController,
                            focusNode: _goalFocusNode,
                            textInputAction: TextInputAction.next,
                            style: TextStyle(color: text, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: s.isFr
                                  ? 'Titre'
                                  : s.isAr
                                      ? 'اسم الهدف'
                                      : 'Goal title',
                              hintStyle: TextStyle(color: muted),
                              filled: true,
                              fillColor: elevated,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _goalTargetController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) =>
                                _submitGoal(budget, settings, s),
                            style: TextStyle(color: text, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText:
                                  '${s.isFr ? 'Cible' : s.isAr ? 'المبلغ' : 'Target'} (${settings.currencySymbol})',
                              hintStyle: TextStyle(color: muted),
                              filled: true,
                              fillColor: elevated,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              isDark ? Colors.white : MizaColors.dockBg,
                          foregroundColor:
                              isDark ? MizaColors.dockBg : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => _submitGoal(budget, settings, s),
                        child: Text(
                          s.createGoal,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (budget.goals.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: outline.withValues(alpha: 0.6)),
                ),
                child: Text(
                  s.isFr
                      ? 'Aucun objectif actif.'
                      : s.isAr
                          ? 'لا توجد أهداف نشطة بعد.'
                          : 'No active goals. Tap + Add Goal to start saving.',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              )
            else
              ...budget.goals.map(
                (goal) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _GoalCard(
                    goal: goal,
                    settings: settings,
                    s: s,
                    isDark: isDark,
                    card: card,
                    elevated: elevated,
                    text: text,
                    muted: muted,
                    outline: outline,
                    onDeposit: () => _showCustomGoalDepositSheet(
                      budget,
                      settings,
                      goal,
                      s,
                    ),
                    onAchievedTap: () => _showGoalAchievedModal(
                      budget,
                      settings,
                      goal,
                      s,
                      autoDismiss: false,
                    ),
                    onDelete: () =>
                        _confirmDeleteGoal(context, budget, goal, s),
                  ),
                ),
              ),
            if (budget.archivedGoals.isNotEmpty) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: () => setState(() => _showArchived = !_showArchived),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.archive_outlined, size: 17, color: muted),
                      const SizedBox(width: 8),
                      Text(
                        '${s.archivedGoals} ( ${budget.archivedGoals.length} )',
                        style: TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        _showArchived
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: muted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showArchived) ...[
                const SizedBox(height: 8),
                ...budget.archivedGoals.map(
                  (goal) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _GoalCard(
                      goal: goal,
                      settings: settings,
                      s: s,
                      isArchived: true,
                      isDark: isDark,
                      card: card,
                      elevated: elevated,
                      text: text,
                      muted: muted,
                      outline: outline,
                      onDelete: () =>
                          _confirmDeleteGoal(context, budget, goal, s),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final SavingsGoal goal;
  final SettingsProvider settings;
  final MizaStrings s;
  final bool isArchived;
  final bool isDark;
  final Color card, elevated, text, muted, outline;
  final VoidCallback? onDeposit, onAchievedTap;
  final VoidCallback onDelete;

  const _GoalCard({
    required this.goal,
    required this.settings,
    required this.s,
    this.isArchived = false,
    required this.isDark,
    required this.card,
    required this.elevated,
    required this.text,
    required this.muted,
    required this.outline,
    this.onDeposit,
    this.onAchievedTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final achieved = goal.isCompleted || isArchived;
    final quickStepLabel = s.isFr
        ? '+ Ajouter'
        : s.isAr
            ? '+ إضافة'
            : '+ Add';
    return Opacity(
      opacity: isArchived ? 0.72 : 1.0,
      child: GestureDetector(
        onTap: achieved ? null : onDeposit,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: outline.withValues(alpha: isDark ? 0.9 : 0.6),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: elevated,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  goalIconData(goal.icon),
                  size: 19,
                  color: isArchived ? muted : text,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: text,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${settings.formatAmountOnly(goal.savedMad, decimals: 0)} / ${settings.formatFromMad(goal.targetMad, decimals: 0)}',
                      style: TextStyle(color: muted, fontSize: 12.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (achieved)
                InkWell(
                  onTap: isArchived ? null : onAchievedTap,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: MizaColors.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 14,
                          color: MizaColors.onPrimary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          s.isFr
                              ? 'Atteint'
                              : s.isAr
                                  ? 'مكتمل'
                                  : 'Achieved',
                          style: const TextStyle(
                            color: MizaColors.onPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                InkWell(
                  onTap: onDeposit,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: MizaColors.secondary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      quickStepLabel,
                      style: const TextStyle(
                        color: MizaColors.onSecondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: elevated,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 17,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalDepositSheet extends StatefulWidget {
  final SavingsGoal goal;
  final SettingsProvider settings;
  final MizaStrings s;

  const _GoalDepositSheet({
    required this.goal,
    required this.settings,
    required this.s,
  });

  @override
  State<_GoalDepositSheet> createState() => _GoalDepositSheetState();
}

class _GoalDepositSheetState extends State<_GoalDepositSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final entered = double.tryParse(
          _controller.text.trim().replaceAll(',', '.'),
        ) ??
        0;
    if (entered <= 0) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(entered);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = widget.goal;
    final settings = widget.settings;
    final s = widget.s;
    final remainingMad =
        (goal.targetMad - goal.savedMad).clamp(0.0, goal.targetMad);
    final remainingInCur = settings.convertFromMad(remainingMad);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.isFr
                      ? 'Ajouter à ${goal.title}'
                      : s.isAr
                          ? 'إضافة إلى ${goal.title}'
                          : 'Add to ${goal.title}',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (remainingInCur > 0)
                TextButton(
                  onPressed: () {
                    _controller.text = remainingInCur.toStringAsFixed(
                      settings.currency == 'MAD' ? 0 : 2,
                    );
                  },
                  child: Text(
                    s.isFr
                        ? 'Compléter (${settings.formatFromMad(remainingMad, decimals: 0)})'
                        : s.isAr
                            ? 'إكمال (${settings.formatFromMad(remainingMad, decimals: 0)})'
                            : 'Complete (${settings.formatFromMad(remainingMad, decimals: 0)})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: s.isFr
                  ? 'Montant (${settings.currency})'
                  : s.isAr
                      ? 'المبلغ (${settings.currency})'
                      : 'Amount (${settings.currency})',
              suffixText: settings.currency,
            ),
            autofocus: true,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: MizaColors.secondary,
                foregroundColor: MizaColors.onSecondary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const StadiumBorder(),
              ),
              onPressed: _submit,
              child: Text(
                s.isFr
                    ? 'Ajouter'
                    : s.isAr
                        ? 'إضافة'
                        : 'Add',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditMonthlyLimitDialog extends StatefulWidget {
  final BudgetProvider budget;
  final SettingsProvider settings;
  final MizaStrings s;
  const _EditMonthlyLimitDialog({
    required this.budget,
    required this.settings,
    required this.s,
  });
  @override
  State<_EditMonthlyLimitDialog> createState() =>
      _EditMonthlyLimitDialogState();
}

class _EditMonthlyLimitDialogState extends State<_EditMonthlyLimitDialog> {
  late final TextEditingController _controller;
  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.settings
          .convertFromMad(widget.budget.monthlyLimit)
          .toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final symbol = widget.settings.currencySymbol;
    return AlertDialog(
      backgroundColor: isDark ? MizaColors.darkCard : MizaColors.lightCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        widget.s.monthlyLimit,
        style: TextStyle(
          color: isDark ? MizaColors.darkText : MizaColors.lightText,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: '${widget.s.monthlyLimit} ($symbol)',
          suffixText: symbol,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.s.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MizaColors.primary,
            foregroundColor: MizaColors.onPrimary,
          ),
          onPressed: () async {
            final value =
                double.tryParse(_controller.text.trim().replaceAll(',', '.')) ??
                    0;
            if (value > 0) {
              final newLimitMad = widget.settings.convertToMad(value);
              final expenses = context.read<ExpenseProvider>().expenses;
              final spentMad = widget.budget.spentThisMonth(expenses);
              if (newLimitMad + 0.01 < spentMad) {
                if (context.mounted) {
                  final minFormatted =
                      widget.settings.formatFromMad(spentMad, decimals: 2);
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          widget.s.isFr
                              ? 'Impossible : vous avez d\u00e9j\u00e0 d\u00e9pens\u00e9 $minFormatted ce mois-ci.'
                              : widget.s.isAr
                                  ? '\u0644\u0627 \u064a\u0645\u0643\u0646 \u062a\u0642\u0644\u064a\u0644 \u0627\u0644\u0645\u064a\u0632\u0627\u0646\u064a\u0629 \u0639\u0646 \u0627\u0644\u0645\u0635\u0631\u0648\u0641 \u0627\u0644\u062d\u0627\u0644\u064a ($minFormatted).'
                                  : 'Budget cannot be lower than already spent ($minFormatted).',
                        ),
                      ),
                    );
                }
                return;
              }
              await widget.budget.setMonthlyLimit(
                newLimitMad,
                minAllowedMad: spentMad,
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(widget.s.save),
        ),
      ],
    );
  }
}

class _EditCategoryCapDialog extends StatefulWidget {
  final BudgetProvider budget;
  final SettingsProvider settings;
  final MizaStrings s;
  final List<String> categories;
  final String? initialCategory;
  final double? initialLimitMad;
  const _EditCategoryCapDialog({
    required this.budget,
    required this.settings,
    required this.s,
    required this.categories,
    this.initialCategory,
    this.initialLimitMad,
  });
  @override
  State<_EditCategoryCapDialog> createState() =>
      _EditCategoryCapDialogState();
}

class _EditCategoryCapDialogState extends State<_EditCategoryCapDialog> {
  late final TextEditingController _limitController;
  late final List<String> _options;
  late String _selectedCategory;
  @override
  void initState() {
    super.initState();
    _options = widget.initialCategory != null &&
            !widget.categories.contains(widget.initialCategory)
        ? [widget.initialCategory!, ...widget.categories]
        : widget.categories;
    _selectedCategory = widget.initialCategory ?? _options.first;
    _limitController = TextEditingController(
      text: widget.initialLimitMad != null
          ? widget.settings
              .convertFromMad(widget.initialLimitMad!)
              .toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final symbol = widget.settings.currencySymbol;
    return AlertDialog(
      backgroundColor: isDark ? MizaColors.darkCard : MizaColors.lightCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        widget.initialCategory == null
            ? (widget.s.isFr
                ? 'Ajouter un plafond'
                : widget.s.isAr
                    ? 'إضافة سقف فئة'
                    : 'Add Category Cap')
            : (widget.s.isFr
                ? 'Modifier le plafond'
                : widget.s.isAr
                    ? 'تعديل سقف الفئة'
                    : 'Edit Category Cap'),
        style: TextStyle(
          color: isDark ? MizaColors.darkText : MizaColors.lightText,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            items: _options
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(widget.s.categoryName(c)),
                  ),
                )
                .toList(),
            onChanged: widget.initialCategory != null
                ? null
                : (val) {
                    if (val != null) setState(() => _selectedCategory = val);
                  },
            decoration: InputDecoration(labelText: widget.s.category),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _limitController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '${widget.s.monthlyLimit} ($symbol)',
              suffixText: symbol,
            ),
          ),
        ],
      ),
      actions: [
        if (widget.initialCategory != null)
          TextButton(
            onPressed: () async {
              await widget.budget.deleteCategoryCap(widget.initialCategory!);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: Text(
              widget.s.delete,
              style: const TextStyle(color: MizaColors.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.s.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MizaColors.primary,
            foregroundColor: MizaColors.onPrimary,
          ),
          onPressed: () async {
            final val = double.tryParse(
                  _limitController.text.trim().replaceAll(',', '.'),
                ) ??
                0;
            if (val > 0) {
              await widget.budget.setCategoryCap(
                _selectedCategory,
                widget.settings.convertToMad(val),
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(widget.s.save),
        ),
      ],
    );
  }
}