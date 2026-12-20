import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/expense.dart';
import '../repositories/local_expense_repository.dart';
import '../services/miza_cloud_service.dart';

class ExpenseProvider extends ChangeNotifier {
  ExpenseProvider({LocalExpenseRepository? repository})
      : _repository = repository ?? LocalExpenseRepository.instance;

  final LocalExpenseRepository _repository;
  String? _userId;
  List<Expense> _expenses = [];
  String searchQuery = '';
  String categoryFilter = 'all';
  bool isReady = false;

  List<Expense> get expenses => List.unmodifiable(_expenses);
  DateTime get _now => DateTime.now();
  bool _isCurrentMonth(Expense expense) =>
      expense.date.year == _now.year && expense.date.month == _now.month;
  List<Expense> get currentMonthExpenses =>
      _expenses.where(_isCurrentMonth).toList();
  double get totalSpent =>
      currentMonthExpenses.fold(0, (sum, item) => sum + item.amountMad);

  Map<String, double> get categoryTotals {
    final result = <String, double>{};
    for (final expense in currentMonthExpenses) {
      result[expense.category] = (result[expense.category] ?? 0) + expense.amountMad;
    }
    return result;
  }

  List<Expense> get filteredExpenses {
    final query = searchQuery.trim().toLowerCase();
    return _expenses.where((expense) {
      final matchesCategory =
          categoryFilter == 'all' || expense.category == categoryFilter;
      final matchesQuery =
          query.isEmpty || expense.description.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> init({String? userId}) async {
    await loadForUser(userId);
  }

  Future<void> loadForUser(String? userId) async {
    _userId = userId;
    searchQuery = '';
    categoryFilter = 'all';
    if (userId == null || userId.isEmpty) {
      _expenses = [];
      isReady = true;
      notifyListeners();
      return;
    }
    _expenses = await _repository.getExpensesForUser(userId);
    isReady = true;
    notifyListeners();
  }

  /// Pulls cloud expenses into local SQLite for the active user and refreshes state.
  Future<void> applyCloudExpenses(List<Expense> cloudExpenses) async {
    final uid = _userId;
    if (uid == null || uid.isEmpty) return;
    for (final expense in cloudExpenses) {
      await _repository.insertExpenseForUser(expense, uid);
    }
    _expenses = await _repository.getExpensesForUser(uid);
    notifyListeners();
  }

  void clear() {
    _userId = null;
    _expenses = [];
    searchQuery = '';
    categoryFilter = 'all';
    notifyListeners();
  }

  Future<String?> addExpense({
    required String description,
    required double amountMad,
    required String category,
    bool isRecurring = false,
    DateTime? date,
    double? monthlyLimit,
  }) async {
    if (_userId == null || _userId!.isEmpty) {
      return 'Sign in first to save expenses.';
    }
    final cleanDescription = description.trim();
    if (cleanDescription.isEmpty) return 'Enter a description first.';
    if (!amountMad.isFinite || amountMad <= 0) {
      return 'Amount must be greater than 0 MAD.';
    }

    if (monthlyLimit != null) {
      if (monthlyLimit <= 0) {
        return 'Set a monthly budget first before adding an expense.';
      }
      final expenseDate = date ?? DateTime.now();
      final isThisMonth =
          expenseDate.year == _now.year && expenseDate.month == _now.month;
      if (isThisMonth) {
        final remaining =
            (monthlyLimit - totalSpent).clamp(0, double.infinity).toDouble();
        if (amountMad > remaining) {
          return 'You don\'t have enough budget. You only have ${remaining.toStringAsFixed(2)} MAD left.';
        }
      }
    }

    final expense = Expense(
      id: '${_userId}_${DateTime.now().microsecondsSinceEpoch}',
      description: cleanDescription,
      amountMad: amountMad,
      date: date ?? DateTime.now(),
      category: category,
      isRecurring: isRecurring,
    );
    await _repository.insertExpenseForUser(expense, _userId!);
    _expenses.insert(0, expense);
    notifyListeners();
    unawaited(MizaCloudService.pushExpense(expense));
    return null;
  }

  Future<void> updateExpense(Expense updated) async {
    if (_userId == null || _userId!.isEmpty) return;
    await _repository.insertExpenseForUser(updated, _userId!);
    final idx = _expenses.indexWhere((item) => item.id == updated.id);
    if (idx != -1) {
      _expenses[idx] = updated;
    } else {
      _expenses.insert(0, updated);
    }
    notifyListeners();
    unawaited(MizaCloudService.pushExpense(updated));
  }

  Future<void> restoreExpense(Expense expense) async {
    if (_userId == null || _userId!.isEmpty) return;
    await _repository.insertExpenseForUser(expense, _userId!);
    _expenses.removeWhere((item) => item.id == expense.id);
    _expenses.add(expense);
    _expenses.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
    unawaited(MizaCloudService.pushExpense(expense));
  }

  Future<void> deleteExpense(String id) async {
    await _repository.deleteExpense(id);
    _expenses.removeWhere((item) => item.id == id);
    notifyListeners();
    unawaited(MizaCloudService.deleteExpenseCloud(id));
  }

  void setSearchQuery(String value) {
    searchQuery = value;
    notifyListeners();
  }

  void setCategoryFilter(String value) {
    categoryFilter = value;
    notifyListeners();
  }
}