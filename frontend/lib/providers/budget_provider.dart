import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/expense.dart';
import '../models/savings_goal.dart';
import '../repositories/local_budget_repository.dart';
import '../services/app_notification_log.dart';
import '../services/miza_cloud_service.dart';

class CategoryCapAlert {
  final String category;
  final double spent;
  final double cap;
  final double ratio;

  const CategoryCapAlert({
    required this.category,
    required this.spent,
    required this.cap,
    required this.ratio,
  });

  bool get isExceeded => ratio >= 1.0;
  bool get isWarning => ratio >= 0.8 && ratio < 1.0;
  int get percent => (ratio * 100).round();
}

class BudgetProvider extends ChangeNotifier {
  static const double defaultMonthlyLimit = 0;

  final LocalBudgetRepository _repo = LocalBudgetRepository.instance;
  String? _userId;

  double monthlyLimit = defaultMonthlyLimit;
  final Map<String, double> categoryCaps = {};
  final List<SavingsGoal> _allGoals = [];

  List<SavingsGoal> get goals => _allGoals.where((g) => !g.isArchived).toList();

  List<SavingsGoal> get archivedGoals =>
      _allGoals.where((g) => g.isArchived).toList();

  String? get currentUserId => _userId;

  Future<void> init({String? userId}) async {
    if (userId != null && userId.isNotEmpty) {
      await loadForUser(userId);
    } else {
      clear();
    }
  }

  Future<void> loadForUser(String userId) async {
    _userId = userId;
    final storedLimit = await _repo.getMonthlyLimit(userId);
    if (storedLimit == null) {
      monthlyLimit = 0;
      await _repo.upsertMonthlyLimit(userId, 0);
    } else {
      monthlyLimit = storedLimit;
    }

    final caps = await _repo.getCategoryCaps(userId);
    categoryCaps
      ..clear()
      ..addAll(caps);

    final loadedGoals = await _repo.getGoals(userId);
    _allGoals
      ..clear()
      ..addAll(loadedGoals);

    notifyListeners();
  }

  /// Hydrates local SQLite and state with cloud budget, caps, and goals.
  Future<void> applyCloudSnapshot(CloudSnapshot snapshot) async {
    final uid = _userId;
    if (uid == null || uid.isEmpty) return;

    if (snapshot.monthlyLimitMad != null && snapshot.monthlyLimitMad! > 0) {
      monthlyLimit = snapshot.monthlyLimitMad!;
      await _repo.upsertMonthlyLimit(uid, monthlyLimit);
    }

    if (snapshot.categoryCapsMad.isNotEmpty) {
      for (final entry in snapshot.categoryCapsMad.entries) {
        categoryCaps[entry.key] = entry.value;
        await _repo.upsertCategoryCap(uid, entry.key, entry.value);
      }
    }

    if (snapshot.goals.isNotEmpty) {
      for (final goal in snapshot.goals) {
        await _repo.upsertGoal(uid, goal);
      }
      final reloaded = await _repo.getGoals(uid);
      _allGoals
        ..clear()
        ..addAll(reloaded);
    }

    notifyListeners();
  }

  void clear() {
    _userId = null;
    monthlyLimit = 0;
    categoryCaps.clear();
    _allGoals.clear();
    notifyListeners();
  }

  // ---- Connected Calculations ----
  List<Expense> currentMonthExpenses(List<Expense> all, [DateTime? now]) {
    final ref = now ?? DateTime.now();
    return all
        .where((e) => e.date.year == ref.year && e.date.month == ref.month)
        .toList();
  }

  double spentThisMonth(List<Expense> all, [DateTime? now]) {
    return currentMonthExpenses(all, now)
        .fold<double>(0, (sum, e) => sum + e.amountMad);
  }

  double remainingThisMonth(List<Expense> all, [DateTime? now]) {
    return monthlyLimit - spentThisMonth(all, now);
  }

  int remainingDaysInMonth([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final lastDay = DateTime(ref.year, ref.month + 1, 0).day;
    final left = lastDay - ref.day + 1;
    return left < 1 ? 1 : left;
  }

  double safeDaily(List<Expense> all, [DateTime? now]) {
    final remaining = remainingThisMonth(all, now);
    if (remaining <= 0) return 0;
    return remaining / remainingDaysInMonth(now);
  }

  double categorySpentThisMonth(
    List<Expense> all,
    String category, [
    DateTime? now,
  ]) {
    return currentMonthExpenses(all, now)
        .where((e) => e.category == category)
        .fold<double>(0, (sum, e) => sum + e.amountMad);
  }

  double categoryProgress(
    List<Expense> all,
    String category, [
    DateTime? now,
  ]) {
    final cap = categoryCaps[category] ?? 0;
    if (cap <= 0) return 0;
    return categorySpentThisMonth(all, category, now) / cap;
  }

  List<CategoryCapAlert> categoryAlerts(List<Expense> all, [DateTime? now]) {
    final alerts = <CategoryCapAlert>[];
    for (final entry in categoryCaps.entries) {
      if (entry.value <= 0) continue;
      final spent = categorySpentThisMonth(all, entry.key, now);
      final ratio = spent / entry.value;
      if (ratio >= 0.8) {
        alerts.add(CategoryCapAlert(
          category: entry.key,
          spent: spent,
          cap: entry.value,
          ratio: ratio,
        ));
      }
    }
    alerts.sort((a, b) => b.ratio.compareTo(a.ratio));
    return alerts;
  }

  Future<void> _recordGoalAchievedNotification(SavingsGoal goal) async {
    final uid = _userId;
    final prefs = await SharedPreferences.getInstance();
    final locale = (uid != null ? prefs.getString('user_${uid}_locale') : null) ??
        prefs.getString('locale') ??
        'en';
    final currency =
        (uid != null ? prefs.getString('user_${uid}_currency') : null) ??
            prefs.getString('currency') ??
            'MAD';
    final rate = currency == 'USD'
        ? 10.0
        : currency == 'EUR'
            ? 10.8
            : 1.0;
    final achievedAmount =
        (goal.targetMad / rate).toStringAsFixed(rate == 1 ? 0 : 2);
    final title = locale == 'fr'
        ? 'Objectif atteint'
        : locale == 'ar'
            ? 'تم تحقيق الهدف'
            : 'Goal achieved';
    final body = locale == 'fr'
        ? '${goal.title} — $achievedAmount $currency atteint'
        : locale == 'ar'
            ? '${goal.title} — تم الوصول إلى $achievedAmount $currency'
            : '${goal.title} — $achievedAmount $currency achieved';

    await MizaNotificationLog.record(
      userId: uid,
      id: 'goal_done_${goal.id}',
      title: title,
      body: body,
      channel: NotificationChannel.goals,
      kind: 'goal_achieved',
      isHighlighted: true,
    );
  }

  // ---- Module 1: Monthly Budget ----
  Future<bool> setMonthlyLimit(double value, {double minAllowedMad = 0}) async {
    if (value < 0) return false;
    if (minAllowedMad > 0 && value + 0.01 < minAllowedMad) return false;
    monthlyLimit = value;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertMonthlyLimit(uid, value);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushMonthlyLimit(value));
    return true;
  }

  Future<void> resetMonthlyLimit() async {
    monthlyLimit = 0;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertMonthlyLimit(uid, 0);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushMonthlyLimit(0));
  }

  // ---- Module 2: Category Caps ----
  Future<void> setCategoryCap(String category, double value) async {
    if (value <= 0) {
      await deleteCategoryCap(category);
      return;
    }
    categoryCaps[category] = value;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertCategoryCap(uid, category, value);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushCategoryCap(category, value));
  }

  Future<void> deleteCategoryCap(String category) async {
    categoryCaps.remove(category);
    final uid = _userId;
    if (uid != null) {
      await _repo.deleteCategoryCap(uid, category);
    }
    notifyListeners();
    unawaited(MizaCloudService.deleteCategoryCapCloud(category));
  }

  // ---- Module 3: Savings Goals + Archive ----
  Future<void> addGoal({
    required String title,
    required double targetMad,
    double savedMad = 0,
    String icon = 'savings',
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty || targetMad <= 0) return;
    final clampedSaved = savedMad.clamp(0, targetMad).toDouble();
    final goal = SavingsGoal(
      id: 'goal_${DateTime.now().microsecondsSinceEpoch}',
      title: trimmed,
      savedMad: clampedSaved,
      targetMad: targetMad,
      icon: icon,
      isArchived: false,
    );
    _allGoals.insert(0, goal);
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertGoal(uid, goal);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushGoal(goal));
    if (goal.isCompleted) {
      await _recordGoalAchievedNotification(goal);
    }
  }

  Future<void> subtractFromGoal(String id, double amount) async {
    final index = _allGoals.indexWhere((g) => g.id == id);
    if (index < 0 || amount <= 0) return;
    final current = _allGoals[index];
    final updated = current.copyWith(
      savedMad:
          (current.savedMad - amount).clamp(0, current.targetMad).toDouble(),
    );
    _allGoals[index] = updated;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertGoal(uid, updated);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushGoal(updated));
  }

  Future<void> addToGoal(String id, double amount) async {
    final index = _allGoals.indexWhere((g) => g.id == id);
    if (index < 0 || amount <= 0) return;
    final current = _allGoals[index];
    final wasCompleted = current.isCompleted;
    final updated = current.copyWith(
      savedMad:
          (current.savedMad + amount).clamp(0, current.targetMad).toDouble(),
    );
    _allGoals[index] = updated;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertGoal(uid, updated);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushGoal(updated));
    if (!wasCompleted && updated.isCompleted) {
      await _recordGoalAchievedNotification(updated);
    }
  }

  Future<void> archiveGoal(String id) async {
    final index = _allGoals.indexWhere((g) => g.id == id);
    if (index < 0) return;
    final updated = _allGoals[index].copyWith(isArchived: true);
    _allGoals[index] = updated;
    final uid = _userId;
    if (uid != null) {
      await _repo.upsertGoal(uid, updated);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushGoal(updated));
  }

  Future<void> deleteGoal(String id) async {
    _allGoals.removeWhere((g) => g.id == id);
    final uid = _userId;
    if (uid != null) {
      await _repo.deleteGoal(uid, id);
    }
    notifyListeners();
    unawaited(MizaCloudService.deleteGoalCloud(id));
  }
}