import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../screens/notifications_screen.dart';
import 'app_notification_log.dart';

class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  GlobalKey<NavigatorState>? _navigatorKey;
  Future<void> _evalQueue = Future<void>.value();

  void bindNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  Future<void> init({bool requestPermission = false}) async {
    if (kIsWeb) return;
    if (!_initialized) {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
      _initialized = true;
      debugPrint('[MizaNotif] Plugin initialized');
    }
    if (requestPermission) {
      await requestPermissions();
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    if (!_initialized) {
      await init();
    }
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidImpl?.requestNotificationsPermission();
    final enabled = await androidImpl?.areNotificationsEnabled();
    debugPrint('[MizaNotif] permission granted=$granted, enabled=$enabled');
    return granted ?? enabled ?? true;
  }

  void _onNotificationTap(NotificationResponse response) {
    final nav = _navigatorKey?.currentState;
    if (nav == null) return;
    nav.push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  NotificationDetails _detailsForChannel(
    NotificationChannel channel,
    String locale,
  ) {
    final (channelId, channelName, channelDesc) = switch (channel) {
      NotificationChannel.alerts => (
          'miza_budget_alerts',
          locale == 'fr'
              ? 'Alertes budget et factures'
              : locale == 'ar'
                  ? 'تنبيهات الميزانية والفواتير'
                  : 'Budget & Bill Alerts',
          locale == 'fr'
              ? 'Notifications de dépassement de budget et factures récurrentes'
              : locale == 'ar'
                  ? 'إشعارات حدود الميزانية والفواتير المتكررة'
                  : 'Category cap warnings, monthly limits, and recurring bills',
        ),
      NotificationChannel.goals => (
          'miza_savings_goals',
          locale == 'fr'
              ? 'Objectifs d’épargne'
              : locale == 'ar'
                  ? 'أهداف الادخار'
                  : 'Savings Goals',
          locale == 'fr'
              ? 'Notifications lorsque vous atteignez vos objectifs'
              : locale == 'ar'
                  ? 'إشعارات عند تحقيق أهداف الادخار'
                  : 'Milestones and completed savings goals',
        ),
      NotificationChannel.nourAi => (
          'miza_nour_ai',
          locale == 'fr'
              ? 'Analyses Nour AI'
              : locale == 'ar'
                  ? 'تحليلات نور AI'
                  : 'Nour AI Insights',
          locale == 'fr'
              ? 'Résumés et conseils financiers de Nour AI'
              : locale == 'ar'
                  ? 'ملخصات ونصائح مالية من نور AI'
                  : 'Smart spending insights from Nour AI',
        ),
    };

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    return NotificationDetails(android: androidDetails);
  }

  Future<void> showSystemNotification({
    required String dedupKey,
    required String title,
    required String body,
    required NotificationChannel channel,
    String locale = 'en',
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) {
      await init();
    }
    final notifId = dedupKey.hashCode & 0x7fffffff;
    debugPrint('[MizaNotif] SHOW id=$notifId title="$title" body="$body"');
    await _plugin.show(
      id: notifId,
      title: title,
      body: body,
      notificationDetails: _detailsForChannel(channel, locale),
      payload: payload ?? dedupKey,
    );
  }

  Future<void> showFromLog({
    required String? userId,
    required String id,
    required String title,
    required String body,
    required NotificationChannel channel,
  }) async {
    if (kIsWeb || userId == null || userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final alertsEnabled =
        prefs.getBool('user_${userId}_budget_alerts_enabled') ?? true;
    if (!alertsEnabled && channel == NotificationChannel.alerts) return;

    final locale = prefs.getString('user_${userId}_locale') ??
        prefs.getString('locale') ??
        'en';
    final pushedKey = 'user_${userId}_pushed_native_notifs';
    final pushed = (prefs.getStringList(pushedKey) ?? const []).toSet();
    final scopedId = '${userId}_$id';
    if (pushed.contains(scopedId)) return;

    pushed.add(scopedId);
    await prefs.setStringList(pushedKey, pushed.toList());
    await showSystemNotification(
      dedupKey: scopedId,
      title: title,
      body: body,
      channel: channel,
      locale: locale,
      payload: id,
    );
  }

  Future<void> evaluateSmartAlerts({
    required SettingsProvider settings,
    required BudgetProvider budget,
    required List<Expense> expenses,
  }) {
    _evalQueue = _evalQueue.then(
      (_) => _runEvaluation(
        settings: settings,
        budget: budget,
        expenses: expenses,
      ),
    );
    return _evalQueue;
  }

  Future<void> _runEvaluation({
    required SettingsProvider settings,
    required BudgetProvider budget,
    required List<Expense> expenses,
  }) async {
    final userId = settings.currentUserId;
    if (!settings.isLoggedIn || userId == null || userId.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final clearedKey = 'user_${userId}_cleared_alerts';
    final cleared = (prefs.getStringList(clearedKey) ?? const []).toSet();
    final pushedKey = 'user_${userId}_pushed_native_notifs';
    final pushed = (prefs.getStringList(pushedKey) ?? const []).toSet();

    final now = DateTime.now();
    final ym = '${now.year}_${now.month}';
    final loc = settings.locale;
    var pushedChanged = false;
    var clearedChanged = false;
    final activeBaseIds = <String>{};
    final activeDedupIds = <String>{};

    Future<void> dispatch({
      required String baseId,
      required String dedupId,
      required String title,
      required String body,
      required NotificationChannel channel,
      required String kind,
      bool isHighlighted = false,
    }) async {
      activeBaseIds.add(baseId);
      activeDedupIds.add(dedupId);
      if (cleared.contains(baseId) || pushed.contains(dedupId)) {
        debugPrint(
          '[MizaNotif] Skipped $baseId (cleared=${cleared.contains(baseId)}, pushed=${pushed.contains(dedupId)})',
        );
        return;
      }
      pushed.add(dedupId);
      pushedChanged = true;

      await MizaNotificationLog.record(
        userId: userId,
        id: baseId,
        title: title,
        body: body,
        channel: channel,
        kind: kind,
        isHighlighted: isHighlighted,
        pushToSystem: false,
      );

      await showSystemNotification(
        dedupKey: dedupId,
        title: title,
        body: body,
        channel: channel,
        locale: loc,
        payload: baseId,
      );
    }

    // 1. Completed Savings Goals
    for (final goal in budget.goals.where((g) => g.isCompleted)) {
      final baseId = 'goal_done_${goal.id}';
      final dedupId = '${userId}_$baseId';
      final amountText = settings.formatFromMad(goal.targetMad);
      final title = loc == 'fr'
          ? 'Objectif atteint !'
          : loc == 'ar'
              ? 'تم تحقيق الهدف!'
              : 'Goal Achieved!';
      final body = loc == 'fr'
          ? 'Vous avez atteint $amountText pour ${goal.title}.'
          : loc == 'ar'
              ? 'وصلت إلى $amountText لهدف ${goal.title}.'
              : 'You reached $amountText for ${goal.title}.';
      await dispatch(
        baseId: baseId,
        dedupId: dedupId,
        title: title,
        body: body,
        channel: NotificationChannel.goals,
        kind: 'goal_achieved',
        isHighlighted: true,
      );
    }

    if (settings.budgetAlertsEnabled) {
      // 2. Category Cap Warnings (>=80% and >=100%)
      for (final alert in budget.categoryAlerts(expenses, now)) {
        final state = alert.isExceeded ? 'max' : 'warn';
        final baseId = 'cap_${alert.category}_$state';
        final dedupId = '${userId}_${baseId}_$ym';
        final catLabel = _categoryLabel(alert.category, loc);
        final spentText = settings.formatFromMad(alert.spent);
        final capText = settings.formatFromMad(alert.cap);

        final title = alert.isExceeded
            ? (loc == 'fr'
                ? 'Plafond $catLabel dépassé'
                : loc == 'ar'
                    ? 'تجاوز سقف $catLabel'
                    : '$catLabel Cap Exceeded')
            : (loc == 'fr'
                ? 'Plafond $catLabel à ${alert.percent}%'
                : loc == 'ar'
                    ? 'سقف $catLabel عند ${alert.percent}%'
                    : '$catLabel Cap at ${alert.percent}%');

        final body = loc == 'fr'
            ? '$spentText sur $capText utilisés ce mois-ci.'
            : loc == 'ar'
                ? 'تم استخدام $spentText من $capText هذا الشهر.'
                : '$spentText of $capText used this month.';

        await dispatch(
          baseId: baseId,
          dedupId: dedupId,
          title: title,
          body: body,
          channel: NotificationChannel.alerts,
          kind: 'category_cap',
          isHighlighted: alert.isExceeded,
        );
      }

      // 3. Monthly Budget Threshold (>=80% and >=100%)
      if (budget.monthlyLimit > 0) {
        final spent = budget.spentThisMonth(expenses, now);
        final ratio = spent / budget.monthlyLimit;
        if (ratio >= 0.8) {
          final exceeded = ratio >= 1.0;
          final pct = (ratio * 100).round();
          final baseId = 'monthly_budget_${exceeded ? "max" : "warn"}';
          final dedupId = '${userId}_${baseId}_$ym';
          final spentText = settings.formatFromMad(spent);
          final limitText = settings.formatFromMad(budget.monthlyLimit);

          final title = exceeded
              ? (loc == 'fr'
                  ? 'Budget mensuel dépassé'
                  : loc == 'ar'
                      ? 'تم تجاوز الميزانية الشهرية'
                      : 'Monthly Budget Exceeded')
              : (loc == 'fr'
                  ? 'Budget mensuel à $pct%'
                  : loc == 'ar'
                      ? 'الميزانية الشهرية عند $pct%'
                      : 'Monthly Budget at $pct%');

          final body = loc == 'fr'
              ? '$spentText dépensés sur votre limite de $limitText.'
              : loc == 'ar'
                  ? 'تم إنفاق $spentText من الحد الشهري $limitText.'
                  : '$spentText spent of your $limitText monthly budget.';

          await dispatch(
            baseId: baseId,
            dedupId: dedupId,
            title: title,
            body: body,
            channel: NotificationChannel.alerts,
            kind: 'monthly_budget',
            isHighlighted: exceeded,
          );
        }
      }

      // 4. Recurring Bills Due in <= 7 Days
      final recurring = expenses.where((e) => e.isRecurring).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      for (final bill in recurring) {
        final nextDue =
            DateTime(bill.date.year, bill.date.month + 1, bill.date.day);
        final daysUntil = nextDue.difference(now).inDays;
        if (daysUntil >= 0 && daysUntil <= 7) {
          final baseId = 'recurring_${bill.id}_${nextDue.month}';
          final dedupId = '${userId}_${baseId}_${nextDue.year}';
          final amountText = settings.formatFromMad(bill.amountMad, decimals: 2);
          final title = loc == 'fr'
              ? 'Facture récurrente bientôt due'
              : loc == 'ar'
                  ? 'فاتورة متكررة مستحقة قريبًا'
                  : 'Recurring Bill Due Soon';
          final body = loc == 'fr'
              ? '${bill.description} ($amountText) est due dans $daysUntil j.'
              : loc == 'ar'
                  ? '${bill.description} ($amountText) مستحقة خلال $daysUntil أيام.'
                  : '${bill.description} ($amountText) is due in $daysUntil ${daysUntil == 1 ? "day" : "days"}.';

          await dispatch(
            baseId: baseId,
            dedupId: dedupId,
            title: title,
            body: body,
            channel: NotificationChannel.alerts,
            kind: 'recurring_bill',
          );
        }
      }

      // Reset deduplication & cleared locks for cap/budget alerts that dropped below 80%
      final stalePushed = pushed
          .where(
            (id) =>
                id.startsWith('${userId}_') &&
                (id.contains('_cap_') || id.contains('_monthly_budget_')) &&
                !activeDedupIds.contains(id),
          )
          .toList();
      if (stalePushed.isNotEmpty) {
        pushed.removeAll(stalePushed);
        pushedChanged = true;
        debugPrint('[MizaNotif] Reset pushed locks: $stalePushed');
      }

      final staleCleared = cleared
          .where(
            (id) =>
                (id.startsWith('cap_') || id.startsWith('monthly_budget_')) &&
                !activeBaseIds.contains(id),
          )
          .toList();
      if (staleCleared.isNotEmpty) {
        cleared.removeAll(staleCleared);
        clearedChanged = true;
        debugPrint('[MizaNotif] Reset cleared locks: $staleCleared');
      }
    }

    if (pushedChanged) {
      await prefs.setStringList(pushedKey, pushed.toList());
    }
    if (clearedChanged) {
      await prefs.setStringList(clearedKey, cleared.toList());
    }
  }

  String _categoryLabel(String category, String locale) {
    switch (category.toLowerCase()) {
      case 'food':
        return locale == 'fr'
            ? 'Alimentation'
            : locale == 'ar'
                ? 'الطعام'
                : 'Food';
      case 'transport':
        return locale == 'fr'
            ? 'Transport'
            : locale == 'ar'
                ? 'النقل'
                : 'Transport';
      case 'study':
        return locale == 'fr'
            ? 'Études'
            : locale == 'ar'
                ? 'الدراسة'
                : 'Study';
      case 'leisure':
        return locale == 'fr'
            ? 'Loisirs'
            : locale == 'ar'
                ? 'الترفيه'
                : 'Leisure';
      case 'bills':
        return locale == 'fr'
            ? 'Factures'
            : locale == 'ar'
                ? 'الفواتير'
                : 'Bills';
      default:
        return locale == 'fr'
            ? 'Autre'
            : locale == 'ar'
                ? 'أخرى'
                : 'Other';
    }
  }
}



