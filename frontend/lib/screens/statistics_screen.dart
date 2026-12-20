import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  static const Color _violetCard = Color(0xFF8B5CF6);
  static const Color _amberCard = Color(0xFFF5A623);

  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  bool _isCurrentMonth(DateTime m) {
    final now = DateTime.now();
    return m.year == now.year && m.month == now.month;
  }

  void _shiftMonth(int delta) {
    final now = DateTime.now();
    final candidate = DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    final currentMonth = DateTime(now.year, now.month, 1);
    if (candidate.isAfter(currentMonth)) return;
    setState(() => _selectedMonth = candidate);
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
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre',
    ];
    const ar = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'ماي',
      'يونيو',
      'يوليوز',
      'غشت',
      'شتنبر',
      'أكتوبر',
      'نونبر',
      'دجنبر',
    ];
    final idx = (month - 1).clamp(0, 11);
    return s.isFr ? fr[idx] : s.isAr ? ar[idx] : en[idx];
  }

  String _monthPillLabel(DateTime m, MizaStrings s) {
    final now = DateTime.now();
    final name = _monthName(m.month, s);
    return m.year == now.year ? name : '$name ${m.year}';
  }

  List<String> _dayLabels(MizaStrings s) {
    if (s.isFr) return const ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    if (s.isAr) return const ['إ', 'ث', 'أ', 'خ', 'ج', 'س', 'ح'];
    return const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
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

  List<DateTime> _availableMonths(List<Expense> all) {
    final now = DateTime.now();
    final keys = <String, DateTime>{};

    // Always include the past 12 months up to the current month
    for (int i = 0; i < 12; i++) {
      final d = DateTime(now.year, now.month - i, 1);
      keys['${d.year}-${d.month}'] = d;
    }

    // Also include any older month where expenses exist
    for (final e in all) {
      final d = DateTime(e.date.year, e.date.month, 1);
      keys['${d.year}-${d.month}'] = d;
    }

    final list = keys.values.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  Future<void> _openMonthPicker(
    List<Expense> all,
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = dark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final months = _availableMonths(all);

    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.isFr
                    ? 'Choisir un mois'
                    : s.isAr
                        ? 'اختر الشهر'
                        : 'Select Month',
                style: TextStyle(
                  color: text,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: months.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, index) {
                    final m = months[index];
                    final selected = m.year == _selectedMonth.year &&
                        m.month == _selectedMonth.month;
                    final mSpent = all
                        .where((e) =>
                            e.date.year == m.year && e.date.month == m.month)
                        .fold<double>(0, (sum, e) => sum + e.amountMad);

                    return Material(
                      color: selected ? _violetCard : elevated,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(ctx).pop(m),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Text(
                                '${_monthName(m.month, s)} ${m.year}',
                                style: TextStyle(
                                  color: selected ? Colors.white : text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                settings.formatFromMad(mSpent, decimals: 0),
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.9)
                                      : muted,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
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
            ],
          ),
        ),
      ),
    );

    if (picked != null && mounted) {
      setState(() => _selectedMonth = picked);
    }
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
    final budget = context.watch<BudgetProvider>();
    final s = MizaStrings.of(context);
    final all = context.watch<ExpenseProvider>().expenses;

    final now = DateTime.now();
    final isCurrent = _isCurrentMonth(_selectedMonth);
    final daysInSelectedMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final elapsedDays = isCurrent ? now.day : daysInSelectedMonth;

    final monthExpenses = budget.currentMonthExpenses(all, _selectedMonth);
    final monthSpent =
        monthExpenses.fold<double>(0, (sum, e) => sum + e.amountMad);
    final dailyAvg = elapsedDays > 0 ? monthSpent / elapsedDays : 0.0;
    final savedRate = budget.monthlyLimit > 0
        ? (((budget.monthlyLimit - monthSpent) / budget.monthlyLimit) * 100)
            .clamp(0, 100)
            .round()
        : 0;

    // Weekly pace: current week for active month, or peak week inside a past month
    final DateTime anchorDay;
    if (isCurrent) {
      anchorDay = DateTime(now.year, now.month, now.day);
    } else if (monthExpenses.isNotEmpty) {
      final latestInMonth = [...monthExpenses]
        ..sort((a, b) => b.date.compareTo(a.date));
      final d = latestInMonth.first.date;
      anchorDay = DateTime(d.year, d.month, d.day);
    } else {
      anchorDay = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    }

    final monday = anchorDay.subtract(Duration(days: anchorDay.weekday - 1));
    final dailyTotals = List<double>.filled(7, 0);
    double weekTotal = 0;
    for (final e in monthExpenses) {
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      final diff = d.difference(monday).inDays;
      if (diff >= 0 && diff < 7) {
        dailyTotals[diff] += e.amountMad;
        weekTotal += e.amountMad;
      }
    }

    int maxIndex = -1;
    double maxVal = 0;
    for (int i = 0; i < 7; i++) {
      if (dailyTotals[i] > maxVal) {
        maxVal = dailyTotals[i];
        maxIndex = i;
      }
    }
    final todayIndex = isCurrent ? now.weekday - 1 : -1;
    final scaleMax = maxVal <= 0 ? 1.0 : maxVal;
    final days = _dayLabels(s);

    // Category breakdown for selected month
    final catMap = <String, double>{};
    for (final e in monthExpenses) {
      catMap[e.category] = (catMap[e.category] ?? 0) + e.amountMad;
    }
    final sortedCats = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
          children: [
            // ---- Header with Interactive Month Selector ----
            Row(
              children: [
                Text(
                  s.isFr
                      ? 'Statistiques'
                      : s.isAr
                          ? 'الإحصائيات'
                          : 'Statistics',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Spacer(),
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
                          padding: const EdgeInsets.fromLTRB(8, 7, 2, 7),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 18,
                            color: text,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _openMonthPicker(all, settings, s),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _monthPillLabel(_selectedMonth, s),
                                style: TextStyle(
                                  color: text,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(999),
                        ),
                        onTap: isCurrent ? null : () => _shiftMonth(1),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(2, 7, 8, 7),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: isCurrent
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
                              ? 'Moy. / jour'
                              : s.isAr
                                  ? 'المعدل اليومي'
                                  : 'Daily Avg',
                          style: const TextStyle(
                            color: MizaColors.lightText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          settings.formatFromMad(dailyAvg, decimals: 0),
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
                              ? 'Taux épargné'
                              : s.isAr
                                  ? 'نسبة التوفير'
                                  : 'Saved Rate',
                          style: const TextStyle(
                            color: MizaColors.lightText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$savedRate%',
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

            // ---- Weekly Pace Chart ----
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        s.isFr
                            ? 'Rythme hebdo'
                            : s.isAr
                                ? 'الوتيرة الأسبوعية'
                                : 'Weekly Pace',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      Text(
                        settings.formatFromMad(weekTotal, decimals: 0),
                        style: TextStyle(
                          color: muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 150,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (i) {
                        final val = dailyTotals[i];
                        final hFactor =
                            val <= 0 ? 0.22 : (val / scaleMax).clamp(0.28, 1.0);
                        final isPeak = i == maxIndex && val > 0;
                        final isToday = i == todayIndex && !isPeak;
                        final barColor = isPeak
                            ? _amberCard
                            : isToday
                                ? _violetCard
                                : elevated;

                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Flexible(
                                child: FractionallySizedBox(
                                  heightFactor: hFactor,
                                  child: Container(
                                    width: 28,
                                    decoration: BoxDecoration(
                                      color: barColor,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                days[i],
                                style: TextStyle(
                                  color: (isPeak || isToday) ? text : muted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ---- Clean Top Categories List ----
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        s.isFr
                            ? 'Top catégories'
                            : s.isAr
                                ? 'أكثر الفئات صرفًا'
                                : 'Top Categories',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      Text(
                        settings.formatFromMad(monthSpent, decimals: 0),
                        style: TextStyle(
                          color: muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (sortedCats.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        s.isFr
                            ? 'Aucune donnée de dépense pour ce mois.'
                            : s.isAr
                                ? 'لا توجد بيانات مصاريف لهذا الشهر بعد.'
                                : 'No spending data for this month yet.',
                        style: TextStyle(color: muted, fontSize: 13),
                      ),
                    )
                  else
                    ...sortedCats.map((entry) {
                      final pct = monthSpent <= 0
                          ? 0
                          : ((entry.value / monthSpent) * 100).round();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: elevated,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _catIcon(entry.key),
                                size: 18,
                                color: text,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                s.categoryName(entry.key),
                                style: TextStyle(
                                  color: text,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${settings.formatFromMad(entry.value, decimals: 0)} ($pct%)',
                              style: TextStyle(
                                color: text,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}