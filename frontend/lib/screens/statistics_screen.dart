import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import 'add_expense_screen.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  static const Color _violetCard = Color(0xFF8B5CF6);
  static const Color _amberCard = Color(0xFFF5A623);

  late DateTime _selectedMonth;
  late DateTime _selectedWeekMonday;
  DateTime? _inspectedDay;
  bool _initializedWeek = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
    _selectedWeekMonday = _mondayOf(now);
    _inspectedDay = DateTime(now.year, now.month, now.day);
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

  void _selectMonth(DateTime targetMonth, List<Expense> all) {
    final now = DateTime.now();
    final normalized = DateTime(targetMonth.year, targetMonth.month, 1);
    final currentMonth = DateTime(now.year, now.month, 1);
    if (normalized.isAfter(currentMonth)) return;

    DateTime anchor;
    if (_isCurrentMonth(normalized)) {
      anchor = _dateOnly(now);
    } else {
      final inMonth = all
          .where((e) =>
              e.date.year == normalized.year && e.date.month == normalized.month)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      if (inMonth.isNotEmpty) {
        anchor = _dateOnly(inMonth.first.date);
      } else {
        final lastDay = DateTime(normalized.year, normalized.month + 1, 0);
        anchor = lastDay;
      }
    }

    setState(() {
      _selectedMonth = normalized;
      _selectedWeekMonday = _mondayOf(anchor);
      _inspectedDay = anchor;
    });
  }

  void _shiftMonth(int delta, List<Expense> all) {
    final candidate =
        DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    _selectMonth(candidate, all);
  }

  bool _canShiftWeek(int delta) {
    final candidateMonday = _selectedWeekMonday.add(Duration(days: delta * 7));
    final candidateSunday = candidateMonday.add(const Duration(days: 6));
    final monthStart = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final monthEnd = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    final currentMonday = _mondayOf(DateTime.now());

    if (delta < 0) {
      return !candidateSunday.isBefore(monthStart);
    } else {
      return !candidateMonday.isAfter(monthEnd) &&
          !candidateMonday.isAfter(currentMonday);
    }
  }

  void _shiftWeek(int delta) {
    if (!_canShiftWeek(delta)) return;
    final nextMonday = _selectedWeekMonday.add(Duration(days: delta * 7));
    setState(() {
      _selectedWeekMonday = nextMonday;
      if (_inspectedDay != null) {
        final offset = _inspectedDay!.difference(_selectedWeekMonday).inDays;
        if (offset < 0 || offset > 6) {
          _inspectedDay = nextMonday;
        }
      }
    });
  }

  Future<void> _jumpToDate(List<Expense> all) async {
    final now = DateTime.now();
    final initial = _inspectedDay ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final day = _dateOnly(picked);
    setState(() {
      _selectedMonth = DateTime(day.year, day.month, 1);
      _selectedWeekMonday = _mondayOf(day);
      _inspectedDay = day;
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

  String _weekRangeLabel(DateTime monday, MizaStrings s) {
    final sunday = monday.add(const Duration(days: 6));
    if (monday.month == sunday.month) {
      return '${_shortMonth(monday.month, s)} ${monday.day} - ${sunday.day}';
    }
    return '${_shortMonth(monday.month, s)} ${monday.day} - ${_shortMonth(sunday.month, s)} ${sunday.day}';
  }

  String _dayFullLabel(DateTime day, MizaStrings s) {
    final now = DateTime.now();
    if (_isSameDay(day, now)) {
      return s.isFr
          ? "Aujourd'hui (${day.day} ${_shortMonth(day.month, s)})"
          : s.isAr
              ? '\u0627\u0644\u064a\u0648\u0645 (${day.day} ${_shortMonth(day.month, s)})'
              : 'Today (${_shortMonth(day.month, s)} ${day.day})';
    }
    final yest = now.subtract(const Duration(days: 1));
    if (_isSameDay(day, yest)) {
      return '${s.yesterday} (${_shortMonth(day.month, s)} ${day.day})';
    }
    return '${_shortMonth(day.month, s)} ${day.day}, ${day.year}';
  }

  String _monthPillLabel(DateTime m, MizaStrings s) {
    final now = DateTime.now();
    final name = _monthName(m.month, s);
    return m.year == now.year ? name : '$name ${m.year}';
  }

  List<String> _dayLabels(MizaStrings s) {
    if (s.isFr) return const ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    if (s.isAr) {
      return const [
        '\u0625',
        '\u062b',
        '\u0623',
        '\u062e',
        '\u062c',
        '\u0633',
        '\u0623',
      ];
    }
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

    for (int i = 0; i < 12; i++) {
      final d = DateTime(now.year, now.month - i, 1);
      keys['${d.year}-${d.month}'] = d;
    }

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
                        ? '\u0627\u062e\u062a\u0631 \u0627\u0644\u0634\u0647\u0631'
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
      _selectMonth(picked, all);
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

    if (!_initializedWeek) {
      _initializedWeek = true;
      final now = DateTime.now();
      _selectedWeekMonday = _mondayOf(now);
      _inspectedDay = _dateOnly(now);
    }

    final now = DateTime.now();
    final todayDate = _dateOnly(now);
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

    // Weekly pace for _selectedWeekMonday (Mon..Sun)
    final monday = _selectedWeekMonday;
    final currentMonday = _mondayOf(now);
    final isCurrentWeek = _isSameDay(monday, currentMonday);
    final dailyTotals = List<double>.filled(7, 0);
    double weekTotal = 0;

    for (final e in all) {
      final d = _dateOnly(e.date);
      final diff = d.difference(monday).inDays;
      if (diff >= 0 && diff < 7) {
        dailyTotals[diff] += e.amountMad;
        weekTotal += e.amountMad;
      }
    }

    final weekElapsedDays = isCurrentWeek ? now.weekday : 7;
    final weekDailyAvg = weekElapsedDays > 0 ? weekTotal / weekElapsedDays : 0.0;

    int maxIndex = -1;
    double maxVal = 0;
    for (int i = 0; i < 7; i++) {
      if (dailyTotals[i] > maxVal) {
        maxVal = dailyTotals[i];
        maxIndex = i;
      }
    }
    final scaleMax = maxVal <= 0 ? 1.0 : maxVal;
    final days = _dayLabels(s);

    // Inspected day breakdown
    final activeDay = _inspectedDay;
    final dayExpenses = activeDay == null
        ? const <Expense>[]
        : (all.where((e) => _isSameDay(_dateOnly(e.date), activeDay)).toList()
          ..sort((a, b) => b.date.compareTo(a.date)));
    final daySpent =
        dayExpenses.fold<double>(0, (sum, e) => sum + e.amountMad);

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
            // ---- Header with Month Selector & Date Jump ----
            Row(
              children: [
                Text(
                  s.isFr
                      ? 'Statistiques'
                      : s.isAr
                          ? '\u0627\u0644\u0625\u062d\u0635\u0627\u0626\u064a\u0627\u062a'
                          : 'Statistics',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Spacer(),
                InkWell(
                  onTap: () => _jumpToDate(all),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: card,
                      shape: BoxShape.circle,
                      border: Border.all(color: outline),
                    ),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
                        onTap: () => _shiftMonth(-1, all),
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
                        onTap: isCurrent ? null : () => _shiftMonth(1, all),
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
                              ? 'Moy. / jour (mois)'
                              : s.isAr
                                  ? '\u0627\u0644\u0645\u0639\u062f\u0644 \u0627\u0644\u064a\u0648\u0645\u064a'
                                  : 'Monthly Daily Avg',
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
                              ? 'Taux \u00e9pargn\u00e9'
                              : s.isAr
                                  ? '\u0646\u0633\u0628\u0629 \u0627\u0644\u062a\u0648\u0641\u064a\u0631'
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

            // ---- Interactive Weekly Pace & Day Inspector Card ----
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.isFr
                                  ? 'Rythme hebdo'
                                  : s.isAr
                                      ? '\u0627\u0644\u0648\u062a\u064a\u0631\u0629 \u0627\u0644\u0623\u0633\u0628\u0648\u0639\u064a\u0629'
                                      : 'Weekly Pace',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.isFr
                                  ? 'Total ${settings.formatFromMad(weekTotal, decimals: 0)} \u2022 Moy. ${settings.formatFromMad(weekDailyAvg, decimals: 0)}/j'
                                  : s.isAr
                                      ? '\u0627\u0644\u0645\u062c\u0645\u0648\u0639 ${settings.formatFromMad(weekTotal, decimals: 0)} \u2022 \u0627\u0644\u0645\u0639\u062f\u0644 ${settings.formatFromMad(weekDailyAvg, decimals: 0)}/\u064a\u0648\u0645'
                                      : 'Total ${settings.formatFromMad(weekTotal, decimals: 0)} \u2022 Avg ${settings.formatFromMad(weekDailyAvg, decimals: 0)}/day',
                              style: TextStyle(
                                color: muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: elevated,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              borderRadius: const BorderRadius.horizontal(
                                left: Radius.circular(999),
                              ),
                              onTap: _canShiftWeek(-1)
                                  ? () => _shiftWeek(-1)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(6, 5, 2, 5),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  size: 16,
                                  color: _canShiftWeek(-1)
                                      ? text
                                      : muted.withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                _weekRangeLabel(monday, s),
                                style: TextStyle(
                                  color: text,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(999),
                              ),
                              onTap: _canShiftWeek(1)
                                  ? () => _shiftWeek(1)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(2, 5, 6, 5),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: _canShiftWeek(1)
                                      ? text
                                      : muted.withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 154,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (i) {
                        final barDate = monday.add(Duration(days: i));
                        final val = dailyTotals[i];
                        final hFactor =
                            val <= 0 ? 0.20 : (val / scaleMax).clamp(0.28, 1.0);
                        final isSelected = activeDay != null &&
                            _isSameDay(barDate, activeDay);
                        final isPeak = i == maxIndex && val > 0;
                        final isToday = _isSameDay(barDate, todayDate);
                        final barColor = isSelected
                            ? _violetCard
                            : isPeak
                                ? _amberCard
                                : isToday
                                    ? _violetCard.withValues(alpha: 0.55)
                                    : elevated;

                        return Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _inspectedDay = barDate;
                            }),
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
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  days[i],
                                  style: TextStyle(
                                    color: (isSelected || isPeak || isToday)
                                        ? text
                                        : muted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${barDate.day}',
                                  style: TextStyle(
                                    color: isSelected ? _violetCard : muted,
                                    fontSize: 10,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                  if (activeDay != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: elevated,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _dayFullLabel(activeDay, s),
                                style: TextStyle(
                                  color: text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                settings.formatFromMad(daySpent, decimals: 2),
                                style: const TextStyle(
                                  color: _violetCard,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (dayExpenses.isEmpty)
                            Text(
                              s.isFr
                                  ? 'Aucune d\u00e9pense ce jour-l\u00e0.'
                                  : s.isAr
                                      ? '\u0644\u0627 \u062a\u0648\u062c\u062f \u0645\u0635\u0627\u0631\u064a\u0641 \u0641\u064a \u0647\u0630\u0627 \u0627\u0644\u064a\u0648\u0645.'
                                      : 'No expenses logged on this day.',
                              style: TextStyle(color: muted, fontSize: 12),
                            )
                          else
                            ...dayExpenses.map((e) {
                              final hh = e.date.hour.toString().padLeft(2, '0');
                              final mm =
                                  e.date.minute.toString().padLeft(2, '0');
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AddExpenseScreen(existingExpense: e),
                                  ),
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      Icon(
                                        _catIcon(e.category),
                                        size: 15,
                                        color: muted,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${e.description} ($hh:$mm)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: text,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        settings.formatFromMad(
                                          e.amountMad,
                                          decimals: 2,
                                        ),
                                        style: TextStyle(
                                          color: text,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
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
                  ],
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
                            ? 'Top cat\u00e9gories'
                            : s.isAr
                                ? '\u0623\u0643\u062b\u0631 \u0627\u0644\u0641\u0626\u0627\u062a \u0635\u0631\u0641\u064b\u0627'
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
                            ? 'Aucune donn\u00e9e de d\u00e9pense pour ce mois.'
                            : s.isAr
                                ? '\u0644\u0627 \u062a\u0648\u062c\u062f \u0628\u064a\u0627\u0646\u0627\u062a \u0645\u0635\u0627\u0631\u064a\u0641 \u0644\u0647\u0630\u0627 \u0627\u0644\u0634\u0647\u0631 \u0628\u0639\u062f.'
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
