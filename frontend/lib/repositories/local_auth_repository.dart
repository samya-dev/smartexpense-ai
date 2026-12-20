import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'local_expense_repository.dart';

class LocalUser {
  const LocalUser({
    required this.id,
    required this.fullName,
    required this.username,
    this.email,
  });

  final String id;
  final String fullName;
  final String username;
  final String? email;
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LocalAuthRepository {
  LocalAuthRepository._();
  static final LocalAuthRepository instance = LocalAuthRepository._();

  static const int minNameLength = 2;
  static const int maxNameLength = 60;
  static const int minUsernameLength = 3;
  static const int maxUsernameLength = 24;
  static const int maxEmailLength = 254;
  static const int minPasswordLength = 6;
  static const int maxPasswordLength = 72;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9._\-]{3,24}$');

  Future<Database> get _db => LocalExpenseRepository.instance.database;

  String _generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPassword(String password, String salt) {
    final input = utf8.encode('$salt::$password::smartexpense_v1');
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (var round = 0; round < 1000; round++) {
      for (final b in input) {
        h1 = ((h1 ^ b) * 0x01000193) & 0xffffffff;
        h2 = ((h2 ^ (b + round)) * 0x85ebca6b) & 0xffffffff;
      }
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }

  LocalUser _fromRow(Map<String, Object?> row) {
    final username = row['name'] as String;
    final rawFullName = (row['full_name'] as String?)?.trim() ?? '';
    return LocalUser(
      id: row['id'] as String,
      fullName: rawFullName.isEmpty ? username : rawFullName,
      username: username,
      email: row['email'] as String?,
    );
  }

  /// Caches a Supabase-authenticated user in local SQLite using their exact Supabase UUID.
  Future<LocalUser> upsertCloudUser({
    required String id,
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final db = await _db;
    final cleanEmail = email.trim().toLowerCase();
    final rawPrefix = cleanEmail.contains('@')
        ? cleanEmail.split('@').first.replaceAll(RegExp(r'[^a-zA-Z0-9._\-]'), '_')
        : 'user';
    final fallbackUsername = rawPrefix.length > maxUsernameLength
        ? rawPrefix.substring(0, maxUsernameLength)
        : (rawPrefix.length < minUsernameLength ? '${rawPrefix}_user' : rawPrefix);

    final trimmedUser = username.trim();
    final cleanUsername = trimmedUser.isEmpty
        ? fallbackUsername
        : (trimmedUser.length > maxUsernameLength
            ? trimmedUser.substring(0, maxUsernameLength)
            : trimmedUser);

    final normalizedName =
        fullName.trim().replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[<>]'), '');
    final cleanFullName = normalizedName.isEmpty
        ? cleanUsername
        : (normalizedName.length > maxNameLength
            ? normalizedName.substring(0, maxNameLength)
            : normalizedName);

    final salt = _generateSalt();
    final passwordHash = _hashPassword(password, salt);

    final values = <String, Object?>{
      'id': id,
      'full_name': cleanFullName,
      'name': cleanUsername,
      'name_lower': cleanUsername.toLowerCase(),
      'email': cleanEmail,
      'password_hash': passwordHash,
      'salt': salt,
      'created_at': DateTime.now().toIso8601String(),
    };
    final existing = await db.query(
      'users',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await db.update(
        'users',
        values,
        where: 'id = ?',
        whereArgs: [id],
      );
    } else {
      await db.insert('users', values);
    }

    return LocalUser(
      id: id,
      fullName: cleanFullName,
      username: cleanUsername,
      email: cleanEmail,
    );
  }

  Future<LocalUser> register({
    required String fullName,
    required String username,
    String email = '',
    required String password,
    required String confirmPassword,
  }) async {
    final cleanFullName = fullName.trim().replaceAll(RegExp(r'\s+'), ' ');
    final cleanUsername = username.trim();
    final cleanEmail = email.trim().toLowerCase();

    if (cleanFullName.length < minNameLength ||
        cleanFullName.length > maxNameLength) {
      throw const AuthException('Enter your full name (2–60 characters).');
    }
    if (cleanFullName.contains('<') || cleanFullName.contains('>')) {
      throw const AuthException('Full name contains invalid characters.');
    }
    if (!_usernameRegex.hasMatch(cleanUsername)) {
      throw const AuthException(
        'Username must be 3–24 characters (letters, numbers, ., _, -).',
      );
    }
    if (cleanEmail.isNotEmpty &&
        (cleanEmail.length > maxEmailLength || !_emailRegex.hasMatch(cleanEmail))) {
      throw const AuthException('Enter a valid email address or leave it empty.');
    }
    if (password.length < minPasswordLength ||
        password.length > maxPasswordLength) {
      throw const AuthException('Password must be 6–72 characters.');
    }
    if (password.trim().isEmpty) {
      throw const AuthException('Password cannot be only spaces.');
    }
    if (password != confirmPassword) {
      throw const AuthException('Passwords do not match.');
    }

    final db = await _db;
    final existingName = await db.query(
      'users',
      columns: ['id'],
      where: 'name_lower = ?',
      whereArgs: [cleanUsername.toLowerCase()],
      limit: 1,
    );
    if (existingName.isNotEmpty) {
      throw const AuthException('This username is already taken. Try another one.');
    }

    if (cleanEmail.isNotEmpty) {
      final existingEmail = await db.query(
        'users',
        columns: ['id'],
        where: 'email = ?',
        whereArgs: [cleanEmail],
        limit: 1,
      );
      if (existingEmail.isNotEmpty) {
        throw const AuthException('This email is already linked to another account.');
      }
    }

    final id = 'u_${DateTime.now().microsecondsSinceEpoch}';
    final salt = _generateSalt();
    final passwordHash = _hashPassword(password, salt);
    final storedEmail = cleanEmail.isEmpty ? null : cleanEmail;

    await db.insert('users', {
      'id': id,
      'full_name': cleanFullName,
      'name': cleanUsername,
      'name_lower': cleanUsername.toLowerCase(),
      'email': storedEmail,
      'password_hash': passwordHash,
      'salt': salt,
      'created_at': DateTime.now().toIso8601String(),
    });

    return LocalUser(
      id: id,
      fullName: cleanFullName,
      username: cleanUsername,
      email: storedEmail,
    );
  }

  Future<LocalUser> login({
    required String username,
    required String password,
  }) async {
    final cleanIdentifier = username.trim().toLowerCase();
    if (cleanIdentifier.isEmpty || cleanIdentifier.length > maxEmailLength) {
      throw const AuthException('Enter your email or username.');
    }
    if (password.isEmpty || password.length > maxPasswordLength) {
      throw const AuthException('Enter your password.');
    }

    final db = await _db;
    final rows = await db.query(
      'users',
      where: 'name_lower = ? OR email = ?',
      whereArgs: [cleanIdentifier, cleanIdentifier],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthException(
        'No local account found. Connect to the internet to sign in.',
      );
    }

    final row = rows.first;
    final expected = row['password_hash'] as String;
    final salt = row['salt'] as String;
    if (_hashPassword(password, salt) != expected) {
      throw const AuthException('Incorrect password.');
    }

    return _fromRow(row);
  }

  Future<LocalUser?> getUserById(String id) async {
    final db = await _db;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }
}