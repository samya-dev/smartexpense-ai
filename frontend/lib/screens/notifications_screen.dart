import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import '../services/app_notification_log.dart';
import 'ai_chat_nour_screen.dart';
import 'budgets_goals_screen.dart';
import 'expenses_list_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final Set<String> _clearedKeys = {};
  List<StoredAppNotification> _storedEvents = [];
  String? _loadedUserId;
  int _selectedTab = 0; // 0: All, 1: Alerts, 2: Goals, 3: Nour AI

  String _storageKey(String userId) => 'user_${userId}_cleared_alerts';

  Future<void> _loadUserData(String? userId) async {
    if (userId == _loadedUserId) return;
    _loadedUserId = userId;
    if (userId == null || userId.isEmpty) {
      if (mounted) {
        setState(() {
          _clearedKeys.clear();
          _storedEvents = [];
        });
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_storageKey(userId)) ?? const [];
    final events = await MizaNotificationLog.load(userId);
    if (!mounted) return;
    setState(() {
      _clearedKeys
        ..clear()
        ..addAll(saved);
      _storedEvents = events;
    });
  }

  Future<void> _persistCleared(String? userId) async {
    if (userId == null || userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey(userId), _clearedKeys.toList());
  }

  String _monthName(int month, MizaStrings s) {
    const en = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    const fr = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
    ];
    const ar = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'ماي', 'يونيو',
      'يوليوز', 'غشت', 'شتنبر', 'أكتوبر', 'نونبر', 'دجنبر',
    ];
    final idx = (month - 1).clamp(0, 11);
    return s.isFr ? fr[idx] : s.isAr ? ar[idx] : en[idx];
  }

  String _timeAgo(DateTime date, MizaStrings s) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) {
      return s.isFr ? 'À l’instant' : s.isAr ? 'الآن' : 'Now';
    }
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  IconData _iconForKind(String kind) => switch (kind) {
        'csv_export' => Icons.check_rounded,
        'security_signin' => Icons.verified_user_outlined,
        'receipt' => Icons.receipt_long_outlined,
        _ => Icons.notifications_none_rounded,
      };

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
    final alertsOn = settings.budgetAlertsEnabled;

    if (settings.currentUserId != _loadedUserId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadUserData(settings.currentUserId);
      });
    }

    final allItems = <_AlertItem>[];
    final nowLabel = s.isFr ? 'Maintenant' : s.isAr ? 'الآن' : 'Now';
    final liveLabel = s.isFr ? 'En direct' : s.isAr ? 'مباشر' : 'Live';
    final activeLabel = s.isFr ? 'Actif' : s.isAr ? 'نشط' : 'Active';
    final monthName = _monthName(DateTime.now().month, s);

    // 1. Goal Achieved! (Goals)
    for (final goal in budget.goals.where((g) => g.isCompleted)) {
      final key = 'goal_done_${goal.id}';
      if (_clearedKeys.contains(key)) continue;
      allItems.add(
        _AlertItem(
          key: key,
          channel: NotificationChannel.goals,
          title: s.goalAchieved,
          body: s.isFr
              ? 'Vous avez atteint ${settings.formatFromMad(goal.targetMad)} pour ${goal.title}. Touchez pour archiver.'
              : s.isAr
                  ? 'وصلت إلى ${settings.formatFromMad(goal.targetMad)} لهدف ${goal.title}. اضغط للأرشفة.'
                  : 'You reached ${settings.formatFromMad(goal.targetMad)} for ${goal.title}. Tap to archive or start your next goal.',
          timeLabel: nowLabel,
          icon: Icons.emoji_events_outlined,
          isHighlighted: true,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen()),
          ),
        ),
      );
    }

    // 2. Category Cap at >=80% / Exceeded (Alerts)
    if (alertsOn) {
      for (final alert in budget.categoryAlerts(expenses)) {
        final key = 'cap_${alert.category}_${alert.isExceeded ? "max" : "warn"}';
        if (_clearedKeys.contains(key)) continue;
        final label = s.categoryName(alert.category);
        final remCat = (alert.cap - alert.spent).clamp(0, double.infinity).toDouble();
        allItems.add(
          _AlertItem(
            key: key,
            channel: NotificationChannel.alerts,
            title: alert.isExceeded
                ? (s.isFr
                    ? 'Plafond $label dépassé'
                    : s.isAr
                        ? 'تجاوز سقف $label'
                        : '$label Cap Exceeded')
                : (s.isFr
                    ? 'Plafond $label à ${alert.percent}%'
                    : s.isAr
                        ? 'سقف $label عند ${alert.percent}%'
                        : '$label Cap at ${alert.percent}%'),
            body: s.isFr
                ? '${settings.formatFromMad(alert.spent)} sur ${settings.formatFromMad(alert.cap)} utilisés ce mois. ${settings.formatFromMad(remCat)} restants.'
                : s.isAr
                    ? 'تم استخدام ${settings.formatFromMad(alert.spent)} من ${settings.formatFromMad(alert.cap)} هذا الشهر.'
                    : '${settings.formatFromMad(alert.spent)} of ${settings.formatFromMad(alert.cap)} used this month. ${settings.formatFromMad(remCat)} remaining for $label.',
            timeLabel: liveLabel,
            icon: Icons.warning_amber_rounded,
            isDangerWarning: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen()),
            ),
          ),
        );
      }
    }

    // 3. Safe Daily Updated (Alerts)
    if (alertsOn && budget.monthlyLimit > 0) {
      final safe = budget.safeDaily(expenses);
      final days = budget.remainingDaysInMonth();
      final safeKey = 'safe_daily_${safe.round()}_$days';
      if (!_clearedKeys.contains(safeKey)) {
        allItems.add(
          _AlertItem(
            key: safeKey,
            channel: NotificationChannel.alerts,
            title: s.isFr
                ? 'Budget quotidien mis à jour'
                : s.isAr
                    ? 'تحديث الحد اليومي الآمن'
                    : 'Safe Daily Updated',
            body: s.isFr
                ? 'Votre limite quotidienne est de ${settings.formatFromMad(safe, decimals: 2)} pour les $days prochains jours.'
                : s.isAr
                    ? 'حدك اليومي هو ${settings.formatFromMad(safe, decimals: 2)} خلال $days أيام قادمة.'
                    : 'Your daily limit is ${settings.formatFromMad(safe, decimals: 2)} for the next $days ${days == 1 ? "day" : "days"}.',
            timeLabel: liveLabel,
            icon: Icons.shield_outlined,
          ),
        );
      }
    }

    // 4. Nour Weekly Insight (Nour AI)
    if (expenses.isNotEmpty) {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      final twoWeeksAgo = now.subtract(const Duration(days: 14));
      final thisWeek = expenses.where((e) => e.date.isAfter(weekAgo)).toList();
      final lastWeek = expenses
          .where((e) => e.date.isAfter(twoWeeksAgo) && !e.date.isAfter(weekAgo))
          .toList();

      if (thisWeek.isNotEmpty) {
        final byCat = <String, double>{};
        for (final e in thisWeek) {
          byCat[e.category] = (byCat[e.category] ?? 0) + e.amountMad;
        }
        final topEntry = byCat.entries.reduce((a, b) => a.value >= b.value ? a : b);
        final lastWeekCat = lastWeek
            .where((e) => e.category == topEntry.key)
            .fold<double>(0, (sum, e) => sum + e.amountMad);

        String deltaText = '';
        if (lastWeekCat > 0) {
          final pctChange = (((topEntry.value - lastWeekCat) / lastWeekCat) * 100).round();
          if (pctChange < 0) {
            deltaText = s.isFr
                ? ' — en baisse de ${pctChange.abs()}% par rapport à la semaine dernière.'
                : s.isAr
                    ? ' — أقل بـ ${pctChange.abs()}% من الأسبوع الماضي.'
                    : ' — down ${pctChange.abs()}% from last week.';
          } else if (pctChange > 0) {
            deltaText = s.isFr
                ? ' — en hausse de $pctChange% par rapport à la semaine dernière.'
                : s.isAr
                    ? ' — أعلى بـ $pctChange% من الأسبوع الماضي.'
                    : ' — up $pctChange% from last week.';
          }
        }

        final catLabel = s.categoryName(topEntry.key);
        final insightKey = 'nour_weekly_${now.year}_${now.month}_${now.day ~/ 7}_${topEntry.key}';
        if (!_clearedKeys.contains(insightKey)) {
          allItems.add(
            _AlertItem(
              key: insightKey,
              channel: NotificationChannel.nourAi,
              title: s.isFr
                  ? 'Analyse hebdomadaire Nour'
                  : s.isAr
                      ? 'تحليل نور الأسبوعي'
                      : 'Nour Weekly Insight',
              body: s.isFr
                  ? '$catLabel totalise ${settings.formatFromMad(topEntry.value)} cette semaine$deltaText'
                  : s.isAr
                      ? 'بلغت مصاريف $catLabel ${settings.formatFromMad(topEntry.value)} هذا الأسبوع$deltaText'
                      : '$catLabel spending totaled ${settings.formatFromMad(topEntry.value)} this week$deltaText',
              timeLabel: '1h',
              useOwlIcon: true,
              isHighlighted: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AiChatNourScreen()),
              ),
            ),
          );
        }
      }
    }

    // 5. Goal Progress Milestones (Goals)
    for (final goal in budget.goals.where((g) => !g.isCompleted)) {
      final pct = (goal.progress * 100).round();
      final key = 'goal_prog_${goal.id}_$pct';
      if (_clearedKeys.contains(key)) continue;
      final left = (goal.targetMad - goal.savedMad).clamp(0, double.infinity).toDouble();
      allItems.add(
        _AlertItem(
          key: key,
          channel: NotificationChannel.goals,
          title: '${goal.title} · $pct%',
          body: s.isFr
              ? 'Il reste ${settings.formatFromMad(left)} pour atteindre votre objectif de ${settings.formatFromMad(goal.targetMad)}.'
              : s.isAr
                  ? 'يتبقى ${settings.formatFromMad(left)} للوصول إلى هدفك ${settings.formatFromMad(goal.targetMad)}.'
                  : '${settings.formatFromMad(left)} left to reach your ${settings.formatFromMad(goal.targetMad)} goal.',
          timeLabel: activeLabel,
          icon: Icons.outlined_flag_rounded,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BudgetsGoalsScreen()),
          ),
        ),
      );
    }

    // 6. Recurring Bill Due (Alerts)
    if (alertsOn) {
      final recurring = expenses.where((e) => e.isRecurring).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      if (recurring.isNotEmpty) {
        final bill = recurring.first;
        final nextDue = DateTime(bill.date.year, bill.date.month + 1, bill.date.day);
        final daysUntil = nextDue.difference(DateTime.now()).inDays;
        if (daysUntil >= 0 && daysUntil <= 7) {
          final billKey = 'recurring_${bill.id}_${nextDue.month}';
          if (!_clearedKeys.contains(billKey)) {
            allItems.add(
              _AlertItem(
                key: billKey,
                channel: NotificationChannel.alerts,
                title: s.isFr
                    ? 'Facture récurrente bientôt due'
                    : s.isAr
                        ? 'فاتورة متكررة مستحقة قريبًا'
                        : 'Recurring Bill Due',
                body: s.isFr
                    ? '${bill.description} (${settings.formatFromMad(bill.amountMad, decimals: 2)}) est due dans $daysUntil j. Réservée dans Bouclier $monthName.'
                    : s.isAr
                        ? '${bill.description} (${settings.formatFromMad(bill.amountMad, decimals: 2)}) مستحقة خلال $daysUntil أيام.'
                        : '${bill.description} (${settings.formatFromMad(bill.amountMad, decimals: 2)}) is due in $daysUntil ${daysUntil == 1 ? "day" : "days"}. Reserved in $monthName Shield.',
                timeLabel: '5h',
                icon: Icons.event_repeat_rounded,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ExpensesListScreen()),
                ),
              ),
            );
          }
        }
      }
    }

    // 7. Receipt Saved (Alerts)
    if (expenses.isNotEmpty) {
      final sorted = [...expenses]..sort((a, b) => b.date.compareTo(a.date));
      final latest = sorted.first;
      final key = 'receipt_${latest.id}';
      if (!_clearedKeys.contains(key)) {
        allItems.add(
          _AlertItem(
            key: key,
            channel: NotificationChannel.alerts,
            title: s.isFr
                ? 'Reçu enregistré'
                : s.isAr
                    ? 'تم حفظ الإيصال'
                    : 'Receipt Saved',
            body: s.isFr
                ? '${latest.description} (${settings.formatFromMad(latest.amountMad, decimals: 2)}) enregistré dans ${s.categoryName(latest.category)}.'
                : s.isAr
                    ? 'تم تسجيل ${latest.description} (${settings.formatFromMad(latest.amountMad, decimals: 2)}) ضمن ${s.categoryName(latest.category)}.'
                    : '${latest.description} (${settings.formatFromMad(latest.amountMad, decimals: 2)}) logged under ${s.categoryName(latest.category)}.',
            timeLabel: _timeAgo(latest.date, s),
            icon: Icons.receipt_long_outlined,
          ),
        );
      }
    }

    // 8 & 9. Persisted Events (CSV Export Ready, Security · New Sign-In, etc.)
    for (final ev in _storedEvents) {
      if (_clearedKeys.contains(ev.id)) continue;
      allItems.add(
        _AlertItem(
          key: ev.id,
          channel: ev.channel,
          title: ev.title,
          body: ev.body,
          timeLabel: _timeAgo(ev.createdAt, s),
          icon: _iconForKind(ev.kind),
          isHighlighted: ev.isHighlighted,
        ),
      );
    }

    // Filter by selected tab
    final visibleItems = switch (_selectedTab) {
      1 => allItems.where((i) => i.channel == NotificationChannel.alerts).toList(),
      2 => allItems.where((i) => i.channel == NotificationChannel.goals).toList(),
      3 => allItems.where((i) => i.channel == NotificationChannel.nourAi).toList(),
      _ => allItems,
    };

    final tabLabels = s.isFr
        ? ['Tout', 'Alertes', 'Objectifs', 'Nour AI']
        : s.isAr
            ? ['الكل', 'التنبيهات', 'الأهداف', 'نور AI']
            : ['All', 'Alerts', 'Goals', 'Nour AI'];

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              const SizedBox(height: 10),
              // Header
              Row(
                children: [
                  _CircleBackButton(
                    isDark: isDark,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      s.notifications,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: text,
                            fontSize: 18,
                          ),
                    ),
                  ),
                  TextButton(
                    onPressed: visibleItems.isEmpty
                        ? null
                        : () async {
                            setState(() {
                              for (final item in visibleItems) {
                                _clearedKeys.add(item.key);
                              }
                            });
                            await _persistCleared(settings.currentUserId);
                          },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(44, 36),
                    ),
                    child: Text(
                      s.clear,
                      style: TextStyle(
                        color: visibleItems.isEmpty
                            ? muted.withValues(alpha: 0.45)
                            : muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Solid Amber Smart Alerts Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                decoration: BoxDecoration(
                  color: alertsOn ? MizaColors.secondary : elevated,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alertsOn
                                ? (s.isFr
                                    ? 'Alertes intelligentes actives'
                                    : s.isAr
                                        ? 'التنبيهات الذكية مفعّلة'
                                        : 'Smart Alerts Active')
                                : (s.isFr
                                    ? 'Alertes budget en pause'
                                    : s.isAr
                                        ? 'تنبيهات الميزانية متوقفة'
                                        : 'Budget Alerts Paused'),
                            style: TextStyle(
                              color: alertsOn ? MizaColors.onSecondary : text,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            alertsOn
                                ? (s.isFr
                                    ? '${allItems.length} mises à jour pour $monthName'
                                    : s.isAr
                                        ? '${allItems.length} تحديثات لشهر $monthName'
                                        : '${allItems.length} unread ${allItems.length == 1 ? "update" : "updates"} for $monthName')
                                : (s.isFr
                                    ? 'Réactivez-les dans Profil → Alertes budget.'
                                    : s.isAr
                                        ? 'أعد تفعيلها من حسابي ← تنبيهات الميزانية.'
                                        : 'Turn back on in Profile → Budget Alerts.'),
                            style: TextStyle(
                              color: alertsOn ? MizaColors.onSecondary : muted,
                              fontWeight: FontWeight.w500,
                              fontSize: 12.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      alertsOn
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      color: alertsOn ? MizaColors.onSecondary : muted,
                      size: 22,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Filter Chips Row: All | Alerts | Goals | Nour AI
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: tabLabels.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final active = _selectedTab == index;
                    final chipBg = active
                        ? (isDark ? Colors.white : MizaColors.dockBg)
                        : card;
                    final chipFg = active
                        ? (isDark ? MizaColors.lightText : Colors.white)
                        : muted;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedTab = index),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: chipBg,
                          borderRadius: BorderRadius.circular(999),
                          border: active
                              ? null
                              : Border.all(color: outline.withValues(alpha: 0.8)),
                        ),
                        child: Text(
                          tabLabels[index],
                          style: TextStyle(
                            color: chipFg,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Alerts List
              Expanded(
                child: visibleItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: elevated,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_none_rounded,
                                color: muted,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.noAlerts,
                              style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.isFr
                                  ? 'Aucune alerte non lue pour $monthName.'
                                  : s.isAr
                                      ? 'لا توجد تنبيهات غير مقروءة لشهر $monthName.'
                                      : 'No unread smart alerts for $monthName.',
                              style: TextStyle(color: muted, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: visibleItems.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = visibleItems[index];
                          return _NotificationCard(
                            item: item,
                            isDark: isDark,
                            card: card,
                            elevated: elevated,
                            text: text,
                            muted: muted,
                            outline: outline,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertItem {
  final String key;
  final NotificationChannel channel;
  final String title;
  final String body;
  final String timeLabel;
  final IconData icon;
  final bool useOwlIcon;
  final bool isHighlighted;
  final bool isDangerWarning;
  final VoidCallback? onTap;

  const _AlertItem({
    required this.key,
    required this.channel,
    required this.title,
    required this.body,
    required this.timeLabel,
    this.icon = Icons.notifications_none_rounded,
    this.useOwlIcon = false,
    this.isHighlighted = false,
    this.isDangerWarning = false,
    this.onTap,
  });
}

class _NotificationCard extends StatelessWidget {
  final _AlertItem item;
  final bool isDark;
  final Color card;
  final Color elevated;
  final Color text;
  final Color muted;
  final Color outline;

  const _NotificationCard({
    required this.item,
    required this.isDark,
    required this.card,
    required this.elevated,
    required this.text,
    required this.muted,
    required this.outline,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = outline.withValues(alpha: isDark ? 0.9 : 0.65);

    final iconBg = item.isHighlighted && !item.useOwlIcon
        ? MizaColors.primary
        : item.isDangerWarning
            ? MizaColors.error.withValues(alpha: isDark ? 0.18 : 0.12)
            : elevated;

    final iconColor = item.isHighlighted && !item.useOwlIcon
        ? MizaColors.onPrimary
        : item.isDangerWarning
            ? MizaColors.error
            : text;

    return Material(
      color: card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor, width: 1.1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: item.useOwlIcon
                      ? CustomPaint(
                          size: const Size(20, 20),
                          painter: _NotifOwlPainter(color: text),
                        )
                      : Icon(item.icon, color: iconColor, size: 21),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              color: text,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (item.isHighlighted || item.isDangerWarning)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: MizaColors.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.timeLabel,
                              style: const TextStyle(
                                color: MizaColors.onPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          )
                        else
                          Text(
                            item.timeLabel,
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: TextStyle(
                        color: muted,
                        fontSize: 13.2,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleBackButton extends StatelessWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _CircleBackButton({required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? MizaColors.darkCard : MizaColors.lightCard,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: isDark ? MizaColors.darkText : MizaColors.lightText,
          ),
        ),
      ),
    );
  }
}

class _NotifOwlPainter extends CustomPainter {
  final Color color;
  const _NotifOwlPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final head = Path()
      ..moveTo(w * 0.2, h * 0.22)
      ..lineTo(w * 0.34, h * 0.32)
      ..quadraticBezierTo(w * 0.5, h * 0.27, w * 0.66, h * 0.32)
      ..lineTo(w * 0.8, h * 0.22)
      ..lineTo(w * 0.84, h * 0.56)
      ..quadraticBezierTo(w * 0.82, h * 0.86, w * 0.5, h * 0.88)
      ..quadraticBezierTo(w * 0.18, h * 0.86, w * 0.16, h * 0.56)
      ..close();
    canvas.drawPath(head, paint);
    canvas.drawCircle(Offset(w * 0.37, h * 0.52), w * 0.1, paint);
    canvas.drawCircle(Offset(w * 0.63, h * 0.52), w * 0.1, paint);
    final dot = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.37, h * 0.52), w * 0.032, dot);
    canvas.drawCircle(Offset(w * 0.63, h * 0.52), w * 0.032, dot);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.45, h * 0.62)
        ..lineTo(w * 0.5, h * 0.72)
        ..lineTo(w * 0.55, h * 0.62),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _NotifOwlPainter oldDelegate) => oldDelegate.color != color;
}