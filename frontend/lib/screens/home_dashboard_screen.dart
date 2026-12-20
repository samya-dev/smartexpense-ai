import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../models/savings_goal.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import 'add_expense_screen.dart';
import 'ai_chat_nour_screen.dart';
import 'budgets_goals_screen.dart';
import 'expenses_list_screen.dart';
import 'notifications_screen.dart';
import 'settings_profile_screen.dart';
import 'statistics_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenExpenses;
  final VoidCallback? onOpenStats;
  final VoidCallback? onOpenProfile;

  const HomeDashboardScreen({
    super.key,
    this.onOpenExpenses,
    this.onOpenStats,
    this.onOpenProfile,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  static const Color _shieldYellow = Color(0xFFFACC15);
  static const Color _shieldInk = Color(0xFF111318);

  int _goalIndex = 0;

  String _monthName(int month, MizaStrings s) {
    const en = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const fr = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    const ar = ['يناير', 'فبراير', 'مارس', 'أبريل', 'ماي', 'يونيو', 'يوليوز', 'غشت', 'شتنبر', 'أكتوبر', 'نونبر', 'دجنبر'];
    final i = (month - 1).clamp(0, 11);
    return s.isFr ? fr[i] : s.isAr ? ar[i] : en[i];
  }

  String _firstName(String fullName, String? username, MizaStrings s) {
    final trimmed = fullName.trim();
    if (trimmed.isNotEmpty) return trimmed.split(RegExp(r'\s+')).first;
    if (username != null && username.trim().isNotEmpty) return username.trim();
    return s.isFr ? 'ami' : s.isAr ? 'بك' : 'there';
  }

  IconData _categoryIcon(String category) => switch (category.toLowerCase()) {
        'food' => Icons.restaurant_rounded,
        'transport' => Icons.directions_bus_rounded,
        'studies' => Icons.school_outlined,
        'leisure' => Icons.movie_outlined,
        'health' => Icons.favorite_border_rounded,
        'housing' => Icons.home_outlined,
        _ => Icons.receipt_long_outlined,
      };

  String _formatShortDate(DateTime date, MizaStrings s) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    final y = now.subtract(const Duration(days: 1));
    if (date.year == y.year && date.month == y.month && date.day == y.day) return s.yesterday;
    return '${date.day}/${date.month}';
  }

  bool _hasUnreadAlerts(SettingsProvider settings, BudgetProvider budget, List<Expense> expenses) {
    if (budget.goals.any((g) => g.isCompleted)) return true;
    if (!settings.budgetAlertsEnabled) return false;
    return budget.categoryAlerts(expenses).isNotEmpty;
  }

  String _compactAmount(SettingsProvider settings, double amountMad) {
    final val = settings.convertFromMad(amountMad);
    if (val >= 1000) {
      final k = val / 1000;
      return '${k % 1 == 0 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
    }
    return val.toStringAsFixed(0);
  }

  String _expenseCountLabel(int count, MizaStrings s) {
    if (s.isFr) return count == 1 ? '1 Dépense' : '$count Dépenses';
    if (s.isAr) return count == 1 ? 'مصروف واحد' : '$count مصاريف';
    return count == 1 ? '1 Expense' : '$count Expenses';
  }

  void _openAiChat() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AiChatNourScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final card = scheme.surface;
    final elevated = theme.inputDecorationTheme.fillColor ??
        (isDark ? MizaColors.darkElevated : MizaColors.lightElevated);
    final text = scheme.onSurface;
    final muted = theme.textTheme.bodySmall?.color ??
        (isDark ? MizaColors.darkMuted : MizaColors.lightMuted);
    final outline = scheme.outline;

    final settings = context.watch<SettingsProvider>();
    final budget = context.watch<BudgetProvider>();
    final expenses = context.watch<ExpenseProvider>().expenses;
    final s = MizaStrings.of(context);

    final spent = budget.spentThisMonth(expenses);
    final remaining = budget.remainingThisMonth(expenses);
    final safeDaily = budget.safeDaily(expenses);
    final daysLeft = budget.remainingDaysInMonth();
    final spentPct = budget.monthlyLimit <= 0 ? 0 : ((spent / budget.monthlyLimit) * 100).round();
    final onTrack = remaining >= 0;

    final activeGoals = budget.goals;
    final totalSaved = activeGoals.fold<double>(0, (sum, g) => sum + g.savedMad);
    final totalTarget = activeGoals.fold<double>(0, (sum, g) => sum + g.targetMad);
    final goalsRatio = totalTarget <= 0 ? 0.0 : (totalSaved / totalTarget).clamp(0.0, 1.0);
    final goalsPct = (goalsRatio * 100).round();
    final SavingsGoal? shownGoal = activeGoals.isEmpty ? null : activeGoals[_goalIndex % activeGoals.length];

    final firstName = _firstName(settings.displayName, settings.currentUsername, s);
    final showDot = _hasUnreadAlerts(settings, budget, expenses);
    final hasPhoto = settings.hasProfilePhoto;
    final recent = [...expenses]..sort((a, b) => b.date.compareTo(a.date));
    final visibleRecent = recent.take(3).toList();
    final monthName = _monthName(DateTime.now().month, s);

    final openStats = widget.onOpenStats ?? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatisticsScreen()));
    final openExpenses = widget.onOpenExpenses ?? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpensesListScreen()));
    final openProfile = widget.onOpenProfile ?? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsProfileScreen()));

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            Row(
              children: [
                Material(
                  color: card,
                  shape: StadiumBorder(
                    side: BorderSide(color: outline.withValues(alpha: 0.45)),
                  ),
                  child: InkWell(
                    onTap: _openAiChat,
                    customBorder: const StadiumBorder(),
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomPaint(
                              size: const Size(20, 20),
                              painter: _MizaOwlPainter(color: text),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Nour AI',
                              style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                _CircleIconBtn(
                  color: card,
                  borderColor: outline.withValues(alpha: 0.45),
                  onTap: () => settings.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) =>
                        FadeTransition(opacity: anim, child: child),
                    child: Icon(
                      isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      key: ValueKey(isDark),
                      size: 20,
                      color: text,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _CircleIconBtn(
                  color: card,
                  borderColor: outline.withValues(alpha: 0.45),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(Icons.notifications_none_rounded, size: 21, color: text),
                      if (showDot)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: MizaColors.error, shape: BoxShape.circle)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: elevated,
                  shape: CircleBorder(side: BorderSide(color: outline.withValues(alpha: 0.4))),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: openProfile,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: hasPhoto ? Image.file(File(settings.profilePhotoPath!), fit: BoxFit.cover) : Icon(Icons.person_rounded, size: 21, color: muted),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              s.isFr ? 'Bonjour $firstName !' : s.isAr ? 'مرحبًا $firstName!' : 'Hello $firstName!',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(color: text, fontWeight: FontWeight.w800, fontSize: 27, letterSpacing: -0.5),
            ),
            const SizedBox(height: 3),
            Text(
              s.isFr ? 'Gérons vos ${settings.currency}.' : s.isAr ? 'لندِر ميزانيتك بعملة ${settings.currency}.' : "Let's manage your ${settings.currency}.",
              style: TextStyle(color: muted, fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  height: 76,
                  padding: const EdgeInsets.fromLTRB(18, 13, 18, 0),
                  decoration: BoxDecoration(
                    color: _shieldYellow,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: _shieldInk,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.isFr ? 'Bouclier $monthName' : s.isAr ? 'درع $monthName' : '$monthName Shield',
                        style: const TextStyle(
                          color: _shieldInk,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.8,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${s.quickBudget.toUpperCase()}  •  ${settings.formatFromMad(budget.monthlyLimit, decimals: 0)}',
                        style: TextStyle(
                          color: _shieldInk.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w800,
                          fontSize: 11.2,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 42),
                  child: Stack(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                        decoration: BoxDecoration(color: MizaColors.primary, borderRadius: BorderRadius.circular(26)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(onTrack ? Icons.verified_outlined : Icons.warning_amber_rounded, size: 15, color: MizaColors.onPrimary),
                                const SizedBox(width: 5),
                                Text(
                                  onTrack
                                      ? (s.isFr ? 'SmartPace · OK' : s.isAr ? 'SmartPace · ممتاز' : 'SmartPace · On Track')
                                      : (s.isFr ? 'SmartPace · Rapide' : s.isAr ? 'SmartPace · مرتفع' : 'SmartPace · Over Pace'),
                                  style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w700, fontSize: 11.8),
                                ),
                                const Spacer(),
                                Text(
                                  s.isFr ? '$spentPct% · ${daysLeft}J' : s.isAr ? '$spentPct% · $daysLeft ي' : '$spentPct% SPENT · ${daysLeft}D LEFT',
                                  style: TextStyle(color: MizaColors.onPrimary.withValues(alpha: 0.9), fontWeight: FontWeight.w700, fontSize: 10.6, letterSpacing: 0.3),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(s.remaining, style: TextStyle(color: MizaColors.onPrimary.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 2),
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              settings.formatAmountOnly(remaining < 0 ? 0 : remaining, decimals: 2),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w800, fontSize: 27, letterSpacing: -0.7),
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(settings.currencySymbol, style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w700, fontSize: 13.5)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(s.safeToday, style: TextStyle(color: MizaColors.onPrimary.withValues(alpha: 0.85), fontSize: 11.5, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 2),
                                    Text(settings.formatFromMad(safeDaily, decimals: 2), style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w800, fontSize: 15.5)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            FractionallySizedBox(
                              widthFactor: 0.56,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(activeGoals.length == 1 ? '1 Goal' : '${activeGoals.length} Goals', style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w700, fontSize: 11.2)),
                                      const Spacer(),
                                      Text('$goalsPct%', style: const TextStyle(color: MizaColors.onPrimary, fontWeight: FontWeight.w700, fontSize: 11.2)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: goalsRatio,
                                      minHeight: 5.5,
                                      backgroundColor: Colors.white.withValues(alpha: 0.24),
                                      valueColor: const AlwaysStoppedAnimation<Color>(_shieldYellow),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(9, 9, 0, 0),
                          decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.only(topLeft: Radius.circular(24))),
                          child: Material(
                            color: MizaColors.dockBg,
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(5, 5, 13, 5),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                      child: const Icon(Icons.add_rounded, size: 16, color: MizaColors.dockBg),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(s.addExpense, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.2)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24), border: Border.all(color: outline.withValues(alpha: 0.45))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _QuickActionItem(
                    icon: Icons.tune_rounded,
                    label: s.quickBudget,
                    circleColor: elevated,
                    iconColor: text,
                    textColor: text,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen())),
                  ),
                  _QuickActionItem(
                    customIcon: CustomPaint(
                      size: const Size(21, 21),
                      painter: _MizaOwlPainter(color: text),
                    ),
                    label: s.quickAskAi,
                    circleColor: elevated,
                    iconColor: text,
                    textColor: text,
                    onTap: _openAiChat,
                  ),
                  _QuickActionItem(
                    icon: Icons.flag_outlined,
                    label: s.quickAddGoal,
                    circleColor: elevated,
                    iconColor: text,
                    textColor: text,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen(openGoalForm: true))),
                  ),
                  _QuickActionItem(
                    icon: Icons.pie_chart_outline_rounded,
                    label: s.quickStats,
                    circleColor: elevated,
                    iconColor: text,
                    textColor: text,
                    onTap: openStats,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 98,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), border: Border.all(color: outline.withValues(alpha: 0.45))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(children: [
                          Text(s.spentMonth, style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 12)),
                          const Spacer(),
                          Icon(Icons.trending_down_rounded, size: 16, color: text),
                        ]),
                        Text(settings.formatFromMad(spent), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 20)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Material(
                    color: card,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: outline.withValues(alpha: 0.45))),
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen())),
                      borderRadius: BorderRadius.circular(22),
                      child: SizedBox(
                        height: 98,
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: shownGoal == null
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(s.isFr ? 'Objectif' : s.isAr ? 'هدف ادخار' : 'Savings Goal', style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 12)),
                                    Text('+ ${s.createGoal}', style: TextStyle(color: text, fontWeight: FontWeight.w700, fontSize: 14)),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(shownGoal.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 11.8))),
                                        if (activeGoals.length > 1) ...[
                                          _MiniArrow(icon: Icons.chevron_left_rounded, elevated: elevated, color: text, onTap: () => setState(() => _goalIndex = (_goalIndex - 1 + activeGoals.length) % activeGoals.length)),
                                          const SizedBox(width: 4),
                                          _MiniArrow(icon: Icons.chevron_right_rounded, elevated: elevated, color: text, onTap: () => setState(() => _goalIndex = (_goalIndex + 1) % activeGoals.length)),
                                        ],
                                      ],
                                    ),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(settings.formatAmountOnly(shownGoal.savedMad, decimals: 0), style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 17)),
                                        const SizedBox(width: 3),
                                        Text('/ ${_compactAmount(settings, shownGoal.targetMad)}', style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
                                        const Spacer(),
                                        Text('${(shownGoal.progress * 100).round()}%', style: TextStyle(color: text, fontWeight: FontWeight.w700, fontSize: 11.5)),
                                      ],
                                    ),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(value: shownGoal.progress, minHeight: 5, backgroundColor: elevated, valueColor: const AlwaysStoppedAnimation<Color>(MizaColors.primary)),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(26), border: Border.all(color: outline.withValues(alpha: 0.45))),
              child: Column(
                children: [
                  Container(width: 34, height: 3.5, decoration: BoxDecoration(color: outline, borderRadius: BorderRadius.circular(999))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(s.manageExpenses, style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 17)),
                      if (expenses.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: elevated,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: outline),
                          ),
                          child: Text(
                            _expenseCountLabel(expenses.length, s),
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      InkWell(
                        onTap: openExpenses,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: Text(s.isFr ? 'Voir tout' : s.isAr ? 'عرض الكل' : 'View All', style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 12.8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (visibleRecent.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(s.noExpenses, style: TextStyle(color: muted, fontSize: 13.2)))
                  else
                    Column(
                      children: [
                        for (int i = 0; i < visibleRecent.length; i++) ...[
                          _RecentExpenseRow(
                            expense: visibleRecent[i],
                            icon: _categoryIcon(visibleRecent[i].category),
                            categoryLabel: s.categoryName(visibleRecent[i].category),
                            dateLabel: _formatShortDate(visibleRecent[i].date, s),
                            amountText: settings.formatFromMad(visibleRecent[i].amountMad, decimals: 2),
                            elevated: elevated,
                            text: text,
                            muted: muted,
                          ),
                          if (i != visibleRecent.length - 1) const SizedBox(height: 13),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniArrow extends StatelessWidget {
  final IconData icon;
  final Color elevated;
  final Color color;
  final VoidCallback onTap;
  const _MiniArrow({required this.icon, required this.elevated, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(width: 20, height: 20, decoration: BoxDecoration(color: elevated, shape: BoxShape.circle), child: Icon(icon, size: 14, color: color)),
      );
}

class _CircleIconBtn extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final Widget child;
  final VoidCallback onTap;
  const _CircleIconBtn({required this.color, required this.borderColor, required this.child, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: CircleBorder(side: BorderSide(color: borderColor)),
        child: InkWell(onTap: onTap, customBorder: const CircleBorder(), child: SizedBox(width: 44, height: 44, child: Center(child: child))),
      );
}

class _QuickActionItem extends StatelessWidget {
  final IconData? icon;
  final Widget? customIcon;
  final String label;
  final Color circleColor;
  final Color iconColor;
  final Color textColor;
  final VoidCallback onTap;
  const _QuickActionItem({
    this.icon,
    this.customIcon,
    required this.label,
    required this.circleColor,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: circleColor, shape: BoxShape.circle),
                child: Center(child: customIcon ?? Icon(icon, size: 21, color: iconColor)),
              ),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.w700, fontSize: 12.2)),
            ],
          ),
        ),
      );
}

class _RecentExpenseRow extends StatelessWidget {
  final Expense expense;
  final IconData icon;
  final String categoryLabel;
  final String dateLabel;
  final String amountText;
  final Color elevated;
  final Color text;
  final Color muted;
  const _RecentExpenseRow({required this.expense, required this.icon, required this.categoryLabel, required this.dateLabel, required this.amountText, required this.elevated, required this.text, required this.muted});
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: elevated, shape: BoxShape.circle), child: Icon(icon, size: 19, color: muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(expense.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: text, fontWeight: FontWeight.w700, fontSize: 14.2)),
                const SizedBox(height: 2),
                Text('$dateLabel · $categoryLabel', style: TextStyle(color: muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(amountText, style: TextStyle(color: text, fontWeight: FontWeight.w700, fontSize: 13.5)),
        ],
      );
}

class _MizaOwlPainter extends CustomPainter {
  final Color color;
  const _MizaOwlPainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.7..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final head = Path()
      ..moveTo(w * 0.2, h * 0.22)..lineTo(w * 0.34, h * 0.32)..quadraticBezierTo(w * 0.5, h * 0.27, w * 0.66, h * 0.32)
      ..lineTo(w * 0.8, h * 0.22)..lineTo(w * 0.84, h * 0.56)..quadraticBezierTo(w * 0.82, h * 0.86, w * 0.5, h * 0.88)
      ..quadraticBezierTo(w * 0.18, h * 0.86, w * 0.16, h * 0.56)..close();
    canvas.drawPath(head, paint);
    canvas.drawCircle(Offset(w * 0.37, h * 0.52), w * 0.1, paint);
    canvas.drawCircle(Offset(w * 0.63, h * 0.52), w * 0.1, paint);
    final dot = Paint()..color = color..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.37, h * 0.52), w * 0.032, dot);
    canvas.drawCircle(Offset(w * 0.63, h * 0.52), w * 0.032, dot);
    canvas.drawPath(Path()..moveTo(w * 0.45, h * 0.62)..lineTo(w * 0.5, h * 0.72)..lineTo(w * 0.55, h * 0.62), paint);
  }
  @override
  bool shouldRepaint(covariant _MizaOwlPainter oldDelegate) => oldDelegate.color != color;
}