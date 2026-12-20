import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/expense.dart';
import 'expense_repository.dart';

class LocalExpenseRepository implements ExpenseRepository {
  static final LocalExpenseRepository instance = LocalExpenseRepository._();
  LocalExpenseRepository._();
  Database? _database;

  Future<void> _ensureSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL,
        name_lower TEXT NOT NULL UNIQUE,
        email TEXT UNIQUE,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL,
        amount_mad REAL NOT NULL CHECK(amount_mad > 0),
        spent_at TEXT NOT NULL,
        category TEXT NOT NULL,
        is_recurring INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Safely inspect existing columns on users table
    final userCols = await db.rawQuery('PRAGMA table_info(users)');
    final userColNames = userCols.map((c) => c['name'] as String).toSet();

    // Check if email column is still NOT NULL (legacy v2 schema)
    // Check if email column is still NOT NULL (legacy v2 schema)
    bool emailIsNotNull = false;
    for (final col in userCols) {
      if (col['name'] == 'email') {
        emailIsNotNull = (col['notnull'] as int? ?? 0) == 1;
        break;
      }
    }

    if (emailIsNotNull) {
      await db.execute('''
        CREATE TABLE users_new (
          id TEXT PRIMARY KEY,
          full_name TEXT NOT NULL DEFAULT '',
          name TEXT NOT NULL,
          name_lower TEXT NOT NULL UNIQUE,
          email TEXT UNIQUE,
          password_hash TEXT NOT NULL,
          salt TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
      final fullNameExpr = userColNames.contains('full_name')
          ? "COALESCE(NULLIF(TRIM(full_name), ''), name)"
          : 'name';
      await db.execute('''
        INSERT INTO users_new (id, full_name, name, name_lower, email, password_hash, salt, created_at)
        SELECT id, $fullNameExpr, name, name_lower, NULLIF(TRIM(email), ''), password_hash, salt, created_at
        FROM users
      ''');
      await db.execute('DROP TABLE users');
      await db.execute('ALTER TABLE users_new RENAME TO users');
    } else if (!userColNames.contains('full_name')) {
      await db.execute(
        "ALTER TABLE users ADD COLUMN full_name TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "UPDATE users SET full_name = name WHERE TRIM(full_name) = ''",
      );
    }

    // Safely inspect existing columns on expenses table
    final expCols = await db.rawQuery('PRAGMA table_info(expenses)');
    final expColNames = expCols.map((c) => c['name'] as String).toSet();
    if (!expColNames.contains('user_id')) {
      await db.execute(
        "ALTER TABLE expenses ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, 'smartexpense_ai.db'),
      version: 4,
      onCreate: (db, version) async => _ensureSchema(db),
      onUpgrade: (db, oldVersion, newVersion) async => _ensureSchema(db),
      onOpen: (db) async => _ensureSchema(db),
    );
    return _database!;
  }

  Future<List<Expense>> getExpensesForUser(String userId) async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'spent_at DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<void> insertExpenseForUser(Expense expense, String userId) async {
    final db = await database;
    final data = Map<String, Object?>.from(expense.toMap());
    data['user_id'] = userId;
    await db.insert(
      'expenses',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<Expense>> getExpenses() async {
    final db = await database;
    final rows = await db.query('expenses', orderBy: 'spent_at DESC');
    return rows.map(Expense.fromMap).toList();
  }

  @override
  Future<void> insertExpense(Expense expense) async {
    final db = await database;
    await db.insert(
      'expenses',
      expense.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> insertMany(List<Expense> expenses) async {
    final db = await database;
    final batch = db.batch();
    for (final expense in expenses) {
      batch.insert(
        'expenses',
        expense.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> deleteExpense(String id) async {
    final db = await database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}