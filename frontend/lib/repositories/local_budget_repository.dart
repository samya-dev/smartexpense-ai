import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/savings_goal.dart';
import 'local_expense_repository.dart';

class LocalBudgetRepository {
  static final LocalBudgetRepository instance = LocalBudgetRepository._();
  LocalBudgetRepository._();

  bool _tablesReady = false;

  Future<Database> _db() async {
    final db = await LocalExpenseRepository.instance.database;
    if (!_tablesReady) {
      await db.execute(
        'CREATE TABLE IF NOT EXISTS monthly_budgets ('
        'user_id TEXT PRIMARY KEY, '
        'limit_mad REAL NOT NULL DEFAULT 4000, '
        'updated_at TEXT NOT NULL'
        ')',
      );
      await db.execute(
        'CREATE TABLE IF NOT EXISTS category_caps ('
        'user_id TEXT NOT NULL, '
        'category TEXT NOT NULL, '
        'cap_mad REAL NOT NULL CHECK(cap_mad > 0), '
        'PRIMARY KEY (user_id, category)'
        ')',
      );
      await db.execute(
        'CREATE TABLE IF NOT EXISTS savings_goals ('
        'id TEXT PRIMARY KEY, '
        'user_id TEXT NOT NULL, '
        'title TEXT NOT NULL, '
        'saved_mad REAL NOT NULL DEFAULT 0, '
        'target_mad REAL NOT NULL CHECK(target_mad > 0), '
        'icon TEXT NOT NULL DEFAULT \'savings\', '
        'is_archived INTEGER NOT NULL DEFAULT 0, '
        'created_at TEXT NOT NULL'
        ')',
      );

      // Safe migration for existing databases without is_archived
      final cols = await db.rawQuery('PRAGMA table_info(savings_goals)');
      var hasArchived = false;
      for (final col in cols) {
        if (col['name'] == 'is_archived') {
          hasArchived = true;
          break;
        }
      }
      if (!hasArchived) {
        await db.execute(
          'ALTER TABLE savings_goals ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0',
        );
      }

      _tablesReady = true;
    }
    return db;
  }

  Future<double?> getMonthlyLimit(String userId) async {
    final db = await _db();
    final rows = await db.query(
      'monthly_budgets',
      columns: ['limit_mad'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['limit_mad'] as num).toDouble();
  }

  Future<void> upsertMonthlyLimit(String userId, double limitMad) async {
    final db = await _db();
    await db.insert(
      'monthly_budgets',
      {
        'user_id': userId,
        'limit_mad': limitMad,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, double>> getCategoryCaps(String userId) async {
    final db = await _db();
    final rows = await db.query(
      'category_caps',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    final Map<String, double> result = {};
    for (final row in rows) {
      result[row['category'] as String] = (row['cap_mad'] as num).toDouble();
    }
    return result;
  }

  Future<void> upsertCategoryCap(
    String userId,
    String category,
    double capMad,
  ) async {
    final db = await _db();
    await db.insert(
      'category_caps',
      {
        'user_id': userId,
        'category': category,
        'cap_mad': capMad,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCategoryCap(String userId, String category) async {
    final db = await _db();
    await db.delete(
      'category_caps',
      where: 'user_id = ? AND category = ?',
      whereArgs: [userId, category],
    );
  }

  Future<List<SavingsGoal>> getGoals(String userId) async {
    final db = await _db();
    final rows = await db.query(
      'savings_goals',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(SavingsGoal.fromMap).toList();
  }

  Future<void> upsertGoal(String userId, SavingsGoal goal) async {
    final db = await _db();
    await db.insert(
      'savings_goals',
      goal.toMap(userId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteGoal(String userId, String goalId) async {
    final db = await _db();
    await db.delete(
      'savings_goals',
      where: 'id = ? AND user_id = ?',
      whereArgs: [goalId, userId],
    );
  }
}