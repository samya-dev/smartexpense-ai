import '../models/expense.dart';

abstract class ExpenseRepository {
  Future<List<Expense>> getExpenses();
  Future<void> insertExpense(Expense expense);
  Future<void> insertMany(List<Expense> expenses);
  Future<void> deleteExpense(String id);
}
