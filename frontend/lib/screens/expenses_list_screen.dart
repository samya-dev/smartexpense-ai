import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import 'add_expense_screen.dart';

class ExpensesListScreen extends StatefulWidget {
  const ExpensesListScreen({super.key});

  @override
  State<ExpensesListScreen> createState() => _ExpensesListScreenState();
}

class _ExpensesListScreenState extends State<ExpensesListScreen> {
  static const Color _violetCard = Color(0xFF8B5CF6);
  static const Color _amberCard = Color(0xFFF5A623);

  final _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  IconData _catIcon(String category) => switch (category) {
        'food' => Icons.restaurant_rounded,
        'transport' => Icons.directions_bus_rounded,
        'studies' => Icons.menu_book_rounded,
        'housing' => Icons.home_rounded,
        'leisure' => Icons.movie_rounded,
        'health' => Icons.local_hospital_rounded,
        _ => Icons.receipt_long_rounded,
      };

  String _timeSubtitle(Expense e, MizaStrings s) {
    final now = DateTime.now();
    final isToday = e.date.year == now.year &&
        e.date.month == now.month &&
        e.date.day == now.day;
    final yest = now.subtract(const Duration(days: 1));
    final isYesterday = e.date.year == yest.year &&
        e.date.month == yest.month &&
        e.date.day == yest.day;
    final hh = e.date.hour.toString().padLeft(2, '0');
    final mm = e.date.minute.toString().padLeft(2, '0');
    final prefix = isToday
        ? '$hh:$mm'
        : isYesterday
            ? s.yesterday
            : '${e.date.day}/${e.date.month}';
    return '$prefix • ${s.categoryName(e.category)}';
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? MizaColors.darkSurface : MizaColors.lightSurface;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = dark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final outline = dark ? MizaColors.darkOutline : MizaColors.lightOutline;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final settings = context.watch<SettingsProvider>();
    final expenseProvider = context.watch<ExpenseProvider>();
    final budget = context.watch<BudgetProvider>();
    final s = MizaStrings.of(context);
    final all = expenseProvider.expenses;
    final monthSpent = budget.spentThisMonth(all);

    final filtered = all.where((e) {
      final matchesCat =
          _selectedCategory == 'all' || e.category == _selectedCategory;
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          e.description.toLowerCase().contains(q) ||
          categoryLabel(e.category).toLowerCase().contains(q) ||
          s.categoryName(e.category).toLowerCase().contains(q);
      return matchesCat && matchesQuery;
    }).toList();

    final filterChips = ['all', ...expenseCategories];

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
          children: [
            // ---- Top Bar ----
            Row(
              children: [
                Text(
                  s.navExpenses,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: dark ? Colors.white : MizaColors.dockBg,
                    foregroundColor: dark ? MizaColors.lightText : Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(
                    s.isFr
                        ? 'Nouveau'
                        : s.isAr
                            ? 'جديد'
                            : 'New',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ---- Solid Violet & Amber KPI Pair ----
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _violetCard,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.isFr
                              ? 'Ce mois'
                              : s.isAr
                                  ? 'هذا الشهر'
                                  : 'This Month',
                          style: const TextStyle(
                            color: MizaColors.lightText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          settings.formatFromMad(monthSpent, decimals: 0),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: MizaColors.lightText),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _amberCard,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.isFr
                              ? 'Transactions'
                              : s.isAr
                                  ? 'المعاملات'
                                  : 'Transactions',
                          style: const TextStyle(
                            color: MizaColors.lightText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          filtered.length == 1
                              ? '1 Expense'
                              : '${filtered.length} Expenses',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: MizaColors.lightText),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ---- Search Bar ----
            Container(
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: outline),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(color: text, fontSize: 14),
                decoration: InputDecoration(
                  hintText: s.isFr
                      ? 'Rechercher un commerçant ou une catégorie...'
                      : s.isAr
                          ? 'ابحث عن متجر أو فئة...'
                          : 'Search merchant or category...',
                  hintStyle: TextStyle(color: muted, fontSize: 13.5),
                  prefixIcon: Icon(Icons.search_rounded, color: muted, size: 19),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            color: muted,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: false,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ---- Filter Pills ----
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filterChips.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = filterChips[index];
                  final active = cat == _selectedCategory;
                  return InkWell(
                    onTap: () => setState(() => _selectedCategory = cat),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? (dark ? Colors.white : MizaColors.dockBg)
                            : card,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: active ? Colors.transparent : outline,
                        ),
                      ),
                      child: Text(
                        cat == 'all' ? s.all : s.categoryName(cat),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (dark ? MizaColors.lightText : Colors.white)
                              : text,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // ---- Clean Bento Transaction List ----
            if (filtered.isEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: outline),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 38,
                      color: muted.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      all.isEmpty
                          ? (s.isFr
                              ? 'Aucune dépense enregistrée'
                              : s.isAr
                                  ? 'لا توجد مصاريف مسجلة بعد'
                                  : 'No expenses recorded yet')
                          : (s.isFr
                              ? 'Aucune dépense correspondante'
                              : s.isAr
                                  ? 'لا توجد نتائج مطابقة'
                                  : 'No matching expenses'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      all.isEmpty
                          ? (s.isFr
                              ? 'Appuyez sur + Nouveau pour ajouter votre première dépense en ${settings.currency}.'
                              : s.isAr
                                  ? 'اضغط + جديد لإضافة أول مصروف بعملة ${settings.currency}.'
                                  : 'Tap + New to add your first ${settings.currency} expense.')
                          : (s.isFr
                              ? 'Essayez un autre mot-clé ou une autre catégorie.'
                              : s.isAr
                                  ? 'جرّب كلمة بحث أو فئة أخرى.'
                                  : 'Try another search term or category.'),
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: outline),
                ),
                child: Column(
                  children: filtered.map((e) {
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(existingExpense: e),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: elevated,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _catIcon(e.category),
                              size: 19,
                              color: text,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _timeSubtitle(e, s),
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            settings.formatFromMad(e.amountMad, decimals: 2),
                            style: TextStyle(
                              color: text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await expenseProvider.deleteExpense(e.id);
                              messenger.clearSnackBars();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    s.isFr
                                        ? 'D\u00e9pense supprim\u00e9e'
                                        : s.isAr
                                            ? '\u062a\u0645 \u062d\u0630\u0641 \u0627\u0644\u0645\u0635\u0631\u0648\u0641'
                                            : 'Expense deleted',
                                  ),
                                  action: SnackBarAction(
                                    label: s.isFr
                                        ? 'Annuler'
                                        : s.isAr
                                            ? '\u062a\u0631\u0627\u062c\u0639'
                                            : 'Undo',
                                    onPressed: () {
                                      expenseProvider.restoreExpense(e);
                                    },
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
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
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}