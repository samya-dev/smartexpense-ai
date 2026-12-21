import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import 'add_expense_screen.dart';

enum _ExpenseTimeFilter { all, today, week, month, customDate }

class _DayExpenseGroup {
  final DateTime day;
  final List<Expense> items;
  final double totalMad;

  const _DayExpenseGroup({
    required this.day,
    required this.items,
    required this.totalMad,
  });
}

class ExpensesListScreen extends StatefulWidget {
  const ExpensesListScreen({super.key});

  @override
  State<ExpensesListScreen> createState() => _ExpensesListScreenState();
}

class _ExpensesListScreenState extends State<ExpensesListScreen> {
  static const Color _violetCard = Color(0xFF8B5CF6);
  static const Color _amberCard = Color(0xFFF5A623);
  static const int _initialVisibleLimit = 6;

  final _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'all';
  _ExpenseTimeFilter _timeFilter = _ExpenseTimeFilter.all;
  late DateTime _selectedMonth;
  DateTime? _customDate;
  bool _showAllExpenses = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _mondayOf(DateTime d) {
    final day = _dateOnly(d);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isCurrentMonth(DateTime m) {
    final now = DateTime.now();
    return m.year == now.year && m.month == now.month;
  }

  void _shiftMonth(int delta) {
    final now = DateTime.now();
    final candidate =
        DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    final currentMonth = DateTime(now.year, now.month, 1);
    if (candidate.isAfter(currentMonth)) return;
    setState(() {
      _selectedMonth = candidate;
      _showAllExpenses = false;
    });
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DateTime(2020, 1, 1),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customDate = _dateOnly(picked);
      _timeFilter = _ExpenseTimeFilter.customDate;
      _showAllExpenses = false;
    });
  }

  String _monthName(int month, MizaStrings s) {
    const en = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const fr = [
      'Janvier',
      'F\u00e9vrier',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Ao\u00fbt',
      'Septembre',
      'Octobre',
      'Novembre',
      'D\u00e9cembre',
    ];
    const ar = [
      '\u064a\u0646\u0627\u064a\u0631',
      '\u0641\u0628\u0631\u0627\u064a\u0631',
      '\u0645\u0627\u0631\u0633',
      '\u0623\u0628\u0631\u064a\u0644',
      '\u0645\u0627\u064a',
      '\u064a\u0648\u0646\u064a\u0648',
      '\u064a\u0648\u0644\u064a\u0648\u0632',
      '\u063a\u0634\u062a',
      '\u0634\u062a\u0646\u0628\u0631',
      '\u0623\u0643\u062a\u0648\u0628\u0631',
      '\u0646\u0648\u0646\u0628\u0631',
      '\u062f\u062c\u0646\u0628\u0631',
    ];
    final idx = (month - 1).clamp(0, 11);
    return s.isFr ? fr[idx] : s.isAr ? ar[idx] : en[idx];
  }

  String _shortMonth(int month, MizaStrings s) {
    final full = _monthName(month, s);
    if (s.isAr) return full;
    return full.length <= 3 ? full : full.substring(0, 3);
  }

  String _activePeriodTitle(MizaStrings s) {
    switch (_timeFilter) {
      case _ExpenseTimeFilter.today:
        return s.isFr
            ? "Aujourd'hui"
            : s.isAr
                ? '\u0627\u0644\u064a\u0648\u0645'
                : 'Today';
      case _ExpenseTimeFilter.week:
        return s.isFr
            ? 'Cette semaine'
            : s.isAr
                ? '\u0647\u0630\u0627 \u0627\u0644\u0623\u0633\u0628\u0648\u0639'
                : 'This Week';
      case _ExpenseTimeFilter.month:
        final now = DateTime.now();
        final name = _monthName(_selectedMonth.month, s);
        return _selectedMonth.year == now.year
            ? name
            : '$name ${_selectedMonth.year}';
      case _ExpenseTimeFilter.customDate:
        final d = _customDate ?? DateTime.now();
        return '${_shortMonth(d.month, s)} ${d.day}, ${d.year}';
      case _ExpenseTimeFilter.all:
        return s.isFr
            ? 'Total global'
            : s.isAr
                ? '\u0627\u0644\u0625\u062c\u0645\u0627\u0644\u064a'
                : 'Total Filtered';
    }
  }

  String _groupHeaderLabel(DateTime day, MizaStrings s) {
    final now = DateTime.now();
    if (_isSameDay(day, now)) {
      return s.isFr
          ? "Aujourd'hui"
          : s.isAr
              ? '\u0627\u0644\u064a\u0648\u0645'
              : 'Today';
    }
    final yest = now.subtract(const Duration(days: 1));
    if (_isSameDay(day, yest)) {
      return s.yesterday;
    }
    final suffix = day.year == now.year ? '' : ', ${day.year}';
    return '${_shortMonth(day.month, s)} ${day.day}$suffix';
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
    final hh = e.date.hour.toString().padLeft(2, '0');
    final mm = e.date.minute.toString().padLeft(2, '0');
    return '$hh:$mm \u2022 ${s.categoryName(e.category)}';
  }

  bool _matchesTimeFilter(Expense e, DateTime now) {
    final d = _dateOnly(e.date);
    switch (_timeFilter) {
      case _ExpenseTimeFilter.all:
        return true;
      case _ExpenseTimeFilter.today:
        return _isSameDay(d, now);
      case _ExpenseTimeFilter.week:
        final monday = _mondayOf(now);
        final diff = d.difference(monday).inDays;
        return diff >= 0 && diff < 7;
      case _ExpenseTimeFilter.month:
        return e.date.year == _selectedMonth.year &&
            e.date.month == _selectedMonth.month;
      case _ExpenseTimeFilter.customDate:
        return _customDate != null && _isSameDay(d, _customDate!);
    }
  }

  List<_DayExpenseGroup> _groupByDay(List<Expense> items) {
    final sorted = [...items]..sort((a, b) => b.date.compareTo(a.date));
    final groups = <_DayExpenseGroup>[];
    for (final e in sorted) {
      final day = _dateOnly(e.date);
      if (groups.isEmpty || !_isSameDay(groups.last.day, day)) {
        groups.add(
          _DayExpenseGroup(
            day: day,
            items: [e],
            totalMad: e.amountMad,
          ),
        );
      } else {
        final prev = groups.last;
        groups[groups.length - 1] = _DayExpenseGroup(
          day: prev.day,
          items: [...prev.items, e],
          totalMad: prev.totalMad + e.amountMad,
        );
      }
    }
    return groups;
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
    final s = MizaStrings.of(context);
    final all = expenseProvider.expenses;
    final now = DateTime.now();

    final filtered = all.where((e) {
      if (!_matchesTimeFilter(e, now)) return false;
      final matchesCat =
          _selectedCategory == 'all' || e.category == _selectedCategory;
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          e.description.toLowerCase().contains(q) ||
          categoryLabel(e.category).toLowerCase().contains(q) ||
          s.categoryName(e.category).toLowerCase().contains(q);
      return matchesCat && matchesQuery;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final filteredTotal =
        filtered.fold<double>(0, (sum, e) => sum + e.amountMad);

    final hasOverflow = filtered.length > _initialVisibleLimit;
    final visibleExpenses = (hasOverflow && !_showAllExpenses)
        ? filtered.take(_initialVisibleLimit).toList()
        : filtered;
    final hiddenCount = filtered.length - _initialVisibleLimit;

    final groups = _groupByDay(visibleExpenses);
    final filterChips = ['all', ...expenseCategories];

    final timePills = <(_ExpenseTimeFilter, String)>[
      (_ExpenseTimeFilter.all, s.all),
      (
        _ExpenseTimeFilter.today,
        s.isFr
            ? "Aujourd'hui"
            : s.isAr
                ? '\u0627\u0644\u064a\u0648\u0645'
                : 'Today'
      ),
      (
        _ExpenseTimeFilter.week,
        s.isFr
            ? 'Semaine'
            : s.isAr
                ? '\u0627\u0644\u0623\u0633\u0628\u0648\u0639'
                : 'This Week'
      ),
      (
        _ExpenseTimeFilter.month,
        s.isFr
            ? 'Mois'
            : s.isAr
                ? '\u0627\u0644\u0634\u0647\u0631'
                : 'This Month'
      ),
    ];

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
                            ? '\u062c\u062f\u064a\u062f'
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
                          _activePeriodTitle(s),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MizaColors.lightText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          settings.formatFromMad(filteredTotal, decimals: 0),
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
                                  ? '\u0627\u0644\u0645\u0639\u0627\u0645\u0644\u0627\u062a'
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
                onChanged: (v) => setState(() {
                  _query = v;
                  _showAllExpenses = false;
                }),
                style: TextStyle(color: text, fontSize: 14),
                decoration: InputDecoration(
                  hintText: s.isFr
                      ? 'Rechercher un commer\u00e7ant ou une cat\u00e9gorie...'
                      : s.isAr
                          ? '\u0627\u0628\u062d\u062b \u0639\u0646 \u0645\u062a\u062c\u0631 \u0623\u0648 \u0641\u0626\u0629...'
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
                            setState(() {
                              _query = '';
                              _showAllExpenses = false;
                            });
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

            // ---- Time Filter Pills + Specific Date Picker ----
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ...timePills.map((entry) {
                    final filter = entry.$1;
                    final label = entry.$2;
                    final active = _timeFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        onTap: () => setState(() {
                          _timeFilter = filter;
                          _showAllExpenses = false;
                        }),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? _violetCard : card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: active ? Colors.transparent : outline,
                            ),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : text,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  InkWell(
                    onTap: _pickCustomDate,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _timeFilter == _ExpenseTimeFilter.customDate
                            ? _violetCard
                            : card,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _timeFilter == _ExpenseTimeFilter.customDate
                              ? Colors.transparent
                              : outline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: _timeFilter == _ExpenseTimeFilter.customDate
                                ? Colors.white
                                : text,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _timeFilter == _ExpenseTimeFilter.customDate &&
                                    _customDate != null
                                ? '${_shortMonth(_customDate!.month, s)} ${_customDate!.day}'
                                : (s.isFr
                                    ? 'Date'
                                    : s.isAr
                                        ? '\u062a\u0627\u0631\u064a\u062e'
                                        : 'Pick Date'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color:
                                  _timeFilter == _ExpenseTimeFilter.customDate
                                      ? Colors.white
                                      : text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_timeFilter == _ExpenseTimeFilter.month) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.isFr
                        ? 'Mois affich\u00e9'
                        : s.isAr
                            ? '\u0627\u0644\u0634\u0647\u0631 \u0627\u0644\u0645\u0639\u0631\u0648\u0636'
                            : 'Viewing Month',
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: outline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(999),
                          ),
                          onTap: () => _shiftMonth(-1),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
                            child: Icon(
                              Icons.chevron_left_rounded,
                              size: 16,
                              color: text,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '${_monthName(_selectedMonth.month, s)} ${_selectedMonth.year}',
                            style: TextStyle(
                              color: text,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(999),
                          ),
                          onTap: _isCurrentMonth(_selectedMonth)
                              ? null
                              : () => _shiftMonth(1),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 5, 8, 5),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: _isCurrentMonth(_selectedMonth)
                                  ? muted.withValues(alpha: 0.35)
                                  : text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            // ---- Category Filter Pills ----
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
                    onTap: () => setState(() {
                      _selectedCategory = cat;
                      _showAllExpenses = false;
                    }),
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

            // ---- Date-Grouped Bento Transaction List ----
            if (groups.isEmpty)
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
                              ? 'Aucune d\u00e9pense enregistr\u00e9e'
                              : s.isAr
                                  ? '\u0644\u0627 \u062a\u0648\u062c\u062f \u0645\u0635\u0627\u0631\u064a\u0641 \u0645\u0633\u062c\u0644\u0629 \u0628\u0639\u062f'
                                  : 'No expenses recorded yet')
                          : (s.isFr
                              ? 'Aucune d\u00e9pense correspondante'
                              : s.isAr
                                  ? '\u0644\u0627 \u062a\u0648\u062c\u062f \u0646\u062a\u0627\u0626\u062c \u0645\u0637\u0627\u0628\u0642\u0629'
                                  : 'No matching expenses'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      all.isEmpty
                          ? (s.isFr
                              ? 'Appuyez sur + Nouveau pour ajouter votre premi\u00e8re d\u00e9pense en ${settings.currency}.'
                              : s.isAr
                                  ? '\u0627\u0636\u063a\u0637 + \u062c\u062f\u064a\u062f \u0644\u0625\u0636\u0627\u0641\u0629 \u0623\u0648\u0644 \u0645\u0635\u0631\u0648\u0641 \u0628\u0639\u0645\u0644\u0629 ${settings.currency}.'
                                  : 'Tap + New to add your first ${settings.currency} expense.')
                          : (s.isFr
                              ? 'Essayez une autre p\u00e9riode, cat\u00e9gorie ou recherche.'
                              : s.isAr
                                  ? '\u062c\u0631\u0651\u0628 \u0641\u062a\u0631\u0629 \u0623\u0648 \u0641\u0626\u0629 \u0623\u0648 \u0643\u0644\u0645\u0629 \u0628\u062d\u062b \u0623\u062e\u0631\u0649.'
                                  : 'Try another time range, category, or search term.'),
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              )
            else ...[
              ...groups.map((group) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                          child: Row(
                            children: [
                              Text(
                                _groupHeaderLabel(group.day, s),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                settings.formatFromMad(
                                  group.totalMad,
                                  decimals: 2,
                                ),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...group.items.map((e) {
                          return InkWell(
                            onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                                builder: (_) =>
                                    AddExpenseScreen(existingExpense: e),
                              ),
                            ),
                            borderRadius: BorderRadius.circular(14),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                    settings.formatFromMad(
                                      e.amountMad,
                                      decimals: 2,
                                    ),
                                    style: TextStyle(
                                      color: text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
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
                        }),
                      ],
                    ),
                  ),
                );
              }),
              if (hasOverflow)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: InkWell(
                      onTap: () => setState(() {
                        _showAllExpenses = !_showAllExpenses;
                      }),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: outline),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _showAllExpenses
                                  ? (s.isFr
                                      ? 'Afficher moins'
                                      : s.isAr
                                          ? '\u0639\u0631\u0636 \u0623\u0642\u0644'
                                          : 'Show less')
                                  : (s.isFr
                                      ? 'Tout afficher ($hiddenCount de plus)'
                                      : s.isAr
                                          ? '\u0639\u0631\u0636 \u0627\u0644\u0643\u0644 ($hiddenCount \u0625\u0636\u0627\u0641\u064a\u0629)'
                                          : 'Show all ($hiddenCount more)'),
                              style: const TextStyle(
                                color: _violetCard,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              _showAllExpenses
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: _violetCard,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
