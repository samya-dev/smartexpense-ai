import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import '../models/expense.dart';
import '../models/savings_goal.dart';

typedef JsonMap = Map<String, dynamic>;

class NourAction {
  final String type; // 'none', 'create_expense', 'delete_expense', 'create_goal', 'add_to_goal', 'set_budget', 'set_category_cap'
  final String expenseId;
  final String goalId;
  final String description;
  final String title;
  final double amount;
  final double targetAmount;
  final double savedAmount;
  final String currency;
  final String category;
  final String icon;

  const NourAction({
    this.type = 'none',
    this.expenseId = '',
    this.goalId = '',
    this.description = '',
    this.title = '',
    this.amount = 0,
    this.targetAmount = 0,
    this.savedAmount = 0,
    this.currency = 'MAD',
    this.category = 'other',
    this.icon = 'savings',
  });

  bool get hasAction => type != 'none';
}

class NourCloudReply {
  final String reply;
  final NourAction action;
  final double safeDailyMad;
  final double spentMad;
  final double remainingMad;
  final int daysLeft;
  final String? errorReason;

  const NourCloudReply({
    required this.reply,
    this.action = const NourAction(),
    this.safeDailyMad = 0,
    this.spentMad = 0,
    this.remainingMad = 0,
    this.daysLeft = 1,
    this.errorReason,
  });

  bool get isError => errorReason != null;
}

class ReceiptCategorySplit {
  final String category;
  final double amount;
  final String label;

  const ReceiptCategorySplit({
    required this.category,
    required this.amount,
    this.label = '',
  });
}

class AiReceiptResult {
  final String merchant;
  final double amount;
  final String currency;
  final String date;
  final String category;
  final List<ReceiptCategorySplit> splits;

  const AiReceiptResult({
    required this.merchant,
    required this.amount,
    required this.currency,
    required this.date,
    required this.category,
    this.splits = const [],
  });
}
class CloudSyncResult {
  final bool ok;
  final String message;
  final int expensesSynced;
  final int goalsSynced;

  const CloudSyncResult({
    required this.ok,
    required this.message,
    this.expensesSynced = 0,
    this.goalsSynced = 0,
  });
}

class CloudSnapshot {
  final List<Expense> expenses;
  final double? monthlyLimitMad;
  final Map<String, double> categoryCapsMad;
  final List<SavingsGoal> goals;

  const CloudSnapshot({
    required this.expenses,
    required this.monthlyLimitMad,
    required this.categoryCapsMad,
    required this.goals,
  });
}

class MizaCloudService {
  MizaCloudService._();

  static bool get isReady => SupabaseConfig.isConfigured;

  static SupabaseClient? get _client => isReady ? Supabase.instance.client : null;

  static User? get currentUser => _client?.auth.currentUser;

  static bool get isSignedIn => currentUser != null;

  static String _currentMonthKey() {
    final now = DateTime.now().toUtc();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  static double _parseNumber(dynamic raw) {
    if (raw == null) return 0;
    if (raw is num) return raw.toDouble();
    final str = raw.toString().trim().toLowerCase().replaceAll(',', '.');
    if (str.isEmpty) return 0;
    final kMatch = RegExp(r'(\d+(?:\.\d+)?)\s*k\b').firstMatch(str);
    if (kMatch != null) {
      return (double.tryParse(kMatch.group(1)!) ?? 0) * 1000;
    }
    final numMatch = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(str);
    if (numMatch != null) {
      return double.tryParse(numMatch.group(0)!) ?? 0;
    }
    return 0;
  }

  static String _normalizeActionType(String rawType) {
    switch (rawType.trim().toLowerCase()) {
      case 'create_expense':
      case 'add_expense':
      case 'log_expense':
        return 'create_expense';
      case 'delete_expense':
      case 'remove_expense':
        return 'delete_expense';
      case 'create_goal':
      case 'add_goal':
      case 'new_goal':
        return 'create_goal';
      case 'add_to_goal':
      case 'deposit_goal':
      case 'contribute_goal':
        return 'add_to_goal';
      case 'set_budget':
      case 'update_budget':
        return 'set_budget';
      case 'set_category_cap':
      case 'set_cap':
        return 'set_category_cap';
      default:
        return 'none';
    }
  }

  /// Extracts the item name from Gemini's reply sentence if `action.description` came back blank.
  static String _extractItemFromReply(String reply) {
    final patterns = <RegExp>[
      RegExp(r'\bfor\s+([a-zA-Z0-9\u00C0-\u017F\u0600-\u06FF\s\-]+?)\s+(?:under|in|to|on)\b', caseSensitive: false),
      RegExp(r'\bpour\s+([a-zA-Z0-9\u00C0-\u017F\s\-]+?)\s+(?:dans|sous)\b', caseSensitive: false),
      RegExp(r'\*\*([^*]+)\*\*'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(reply);
      if (m != null) {
        final candidate = (m.group(1) ?? '').trim();
        if (candidate.length >= 2 &&
            !RegExp(r'^\d').hasMatch(candidate) &&
            !RegExp(r'\b(mad|dh|usd|eur|wallet|budget)\b', caseSensitive: false).hasMatch(candidate)) {
          return candidate[0].toUpperCase() + candidate.substring(1);
        }
      }
    }
    return '';
  }

  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    String displayName = '',
    String username = '',
  }) {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured');
    }
    return client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'display_name': displayName.trim(),
        'username': username.trim(),
      },
    );
  }

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured');
    }
    return client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signOut() async {
    await _client?.auth.signOut();
  }

  static Future<void> sendPasswordResetOtp(String email) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured');
    }
    await client.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  static Future<User?> verifyRecoveryAndSetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured');
    }
    final res = await client.auth.verifyOTP(
      type: OtpType.recovery,
      token: otpCode.trim(),
      email: email.trim().toLowerCase(),
    );
    if (res.session == null && res.user == null) {
      throw const AuthException('Invalid or expired recovery code.');
    }
    final updated = await client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    return updated.user ?? res.user;
  }

  static Future<void> upsertProfile({
    String? displayName,
    String? username,
    String? currency,
    String? locale,
    bool? budgetAlertsEnabled,
  }) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;

    final payload = <String, dynamic>{
      'id': user.id,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (displayName != null && displayName.trim().isNotEmpty) {
      payload['display_name'] = displayName.trim();
    }
    if (username != null && username.trim().isNotEmpty) {
      payload['username'] = username.trim();
    }
    if (currency != null && currency.isNotEmpty) {
      payload['currency'] = currency;
    }
    if (locale != null && locale.isNotEmpty) {
      payload['locale'] = locale;
    }
    if (budgetAlertsEnabled != null) {
      payload['budget_alerts_enabled'] = budgetAlertsEnabled;
    }

    try {
      await client.from('profiles').upsert(payload, onConflict: 'id');
    } catch (_) {}
  }

  static Future<String?> uploadProfilePhoto(File imageFile) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null || !imageFile.existsSync()) return null;

    try {
      final bytes = await imageFile.readAsBytes();
      final storagePath = '${user.id}/avatar.jpg';

      await client.storage.from('profile_photos').uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );

      await client.from('profiles').upsert(
        {
          'id': user.id,
          'avatar_url': storagePath,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );

      return storagePath;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearProfilePhotoCloud() async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;

    try {
      await client.storage
          .from('profile_photos')
          .remove(['${user.id}/avatar.jpg']);
    } catch (_) {}

    try {
      await client.from('profiles').upsert(
        {
          'id': user.id,
          'avatar_url': null,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );
    } catch (_) {}
  }

  static Future<String?> downloadProfilePhotoTo(String localFilePath) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return null;

    try {
      final row = await client
          .from('profiles')
          .select('avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      final avatarPath = (row?['avatar_url'] ?? '').toString().trim();
      if (avatarPath.isEmpty) return null;

      final bytes =
          await client.storage.from('profile_photos').download(avatarPath);
      final file = File(localFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<CloudSnapshot?> fetchCloudSnapshot() async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return null;

    try {
      final monthKey = _currentMonthKey();

      final results = await Future.wait<dynamic>([
        client
            .from('expenses')
            .select('id, description, amount_mad, category, expense_date')
            .eq('user_id', user.id)
            .order('expense_date', ascending: false),
        client
            .from('monthly_budgets')
            .select('limit_mad')
            .eq('user_id', user.id)
            .eq('month_key', monthKey)
            .maybeSingle(),
        client
            .from('category_caps')
            .select('category, cap_mad')
            .eq('user_id', user.id),
        client
            .from('savings_goals')
            .select('id, title, target_mad, saved_mad, is_archived')
            .eq('user_id', user.id)
            .order('created_at', ascending: false),
      ]);

      final expRows = (results[0] as List<dynamic>).cast<JsonMap>();
      final expenses = expRows.map((row) {
        final rawDate = (row['expense_date'] ?? '').toString();
        final parsedDate = DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now();
        return Expense(
          id: row['id'].toString(),
          description: (row['description'] ?? '').toString(),
          amountMad: (row['amount_mad'] as num).toDouble(),
          date: parsedDate,
          category: (row['category'] ?? 'other').toString(),
        );
      }).toList();

      final budgetRow = results[1] as JsonMap?;
      final monthlyLimitMad = budgetRow != null
          ? (budgetRow['limit_mad'] as num?)?.toDouble()
          : null;

      final capRows = (results[2] as List<dynamic>).cast<JsonMap>();
      final categoryCapsMad = <String, double>{};
      for (final row in capRows) {
        final cat = (row['category'] ?? '').toString();
        final cap = (row['cap_mad'] as num?)?.toDouble() ?? 0;
        if (cat.isNotEmpty && cap > 0) {
          categoryCapsMad[cat] = cap;
        }
      }

      final goalRows = (results[3] as List<dynamic>).cast<JsonMap>();
      final goals = goalRows.map((row) {
        return SavingsGoal(
          id: row['id'].toString(),
          title: (row['title'] ?? '').toString(),
          savedMad: (row['saved_mad'] as num?)?.toDouble() ?? 0,
          targetMad: (row['target_mad'] as num?)?.toDouble() ?? 0,
          isArchived: (row['is_archived'] as bool?) ?? false,
        );
      }).toList();

      return CloudSnapshot(
        expenses: expenses,
        monthlyLimitMad: monthlyLimitMad,
        categoryCapsMad: categoryCapsMad,
        goals: goals,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> pushExpense(Expense e) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('expenses').upsert(
        {
          'id': e.id,
          'user_id': user.id,
          'description': e.description,
          'amount_mad': e.amountMad,
          'category': e.category,
          'expense_date': e.date.toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );
    } catch (_) {}
  }

  static Future<void> deleteExpenseCloud(String expenseId) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client
          .from('expenses')
          .delete()
          .eq('id', expenseId)
          .eq('user_id', user.id);
    } catch (_) {}
  }

  static Future<void> pushMonthlyLimit(double limitMad) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('monthly_budgets').upsert(
        {
          'user_id': user.id,
          'month_key': _currentMonthKey(),
          'limit_mad': limitMad,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id,month_key',
      );
    } catch (_) {}
  }

  static Future<void> pushCategoryCap(String category, double capMad) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('category_caps').upsert(
        {
          'user_id': user.id,
          'category': category,
          'cap_mad': capMad,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id,category',
      );
    } catch (_) {}
  }

  static Future<void> deleteCategoryCapCloud(String category) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client
          .from('category_caps')
          .delete()
          .eq('user_id', user.id)
          .eq('category', category);
    } catch (_) {}
  }

  static Future<void> pushGoal(SavingsGoal g) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('savings_goals').upsert(
        {
          'id': g.id,
          'user_id': user.id,
          'title': g.title,
          'target_mad': g.targetMad,
          'saved_mad': g.savedMad,
          'is_completed': g.savedMad >= g.targetMad && g.targetMad > 0,
          'is_archived': g.isArchived,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );
    } catch (_) {}
  }

  static Future<void> deleteGoalCloud(String goalId) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client
          .from('savings_goals')
          .delete()
          .eq('id', goalId)
          .eq('user_id', user.id);
    } catch (_) {}
  }

  static Future<String?> classifyExpenseCategory({
    required String description,
  }) async {
    final client = _client;
    if (client == null || currentUser == null) return null;
    final trimmed = description.trim();
    if (trimmed.length < 2) return null;

    try {
      final res = await client.functions.invoke(
        'nour-chat',
        body: {
          'classifyOnly': true,
          'description': trimmed,
        },
      ).timeout(const Duration(seconds: 7));
      if (res.status != 200 || res.data is! Map) return null;
      final cat = (res.data['category'] ?? '').toString().trim().toLowerCase();
      const categories = <String>[
        'food',
        'transport',
        'studies',
        'housing',
        'leisure',
        'health',
        'other',
      ];
      return categories.contains(cat) ? cat : null;
    } catch (_) {
      return null;
    }
  }

  static Future<NourCloudReply?> askNour({
    required String message,
    required String locale,
    required String currency,
    List<JsonMap> history = const [],
    bool brief = false,
    bool useBudgets = true,
    bool useGoals = true,
  }) async {
    final client = _client;
    if (client == null || currentUser == null) return null;

    try {
      final session = client.auth.currentSession;
      final token = session?.accessToken;
      final res = await client.functions.invoke(
        'nour-chat',
        headers: token != null && token.isNotEmpty
            ? {'Authorization': 'Bearer $token'}
            : null,
        body: {
          'message': message,
          'locale': locale,
          'currency': currency,
          'history': history,
          'brief': brief,
          'useBudgets': useBudgets,
          'useGoals': useGoals,
        },
      ).timeout(const Duration(seconds: 20));
      if (res.status != 200 || res.data is! Map) {
        final data = res.data is Map
            ? JsonMap.from(res.data as Map)
            : const <String, dynamic>{};
        final detail = (data['detail'] ?? data['error'] ?? data['message'])
            ?.toString()
            .trim();
        return NourCloudReply(
          reply: '',
          errorReason:
              'Nour HTTP ${res.status}${detail != null && detail.isNotEmpty ? ': $detail' : ''}',
        );
      }
      final data = JsonMap.from(res.data as Map);
      if ((data['error'] ?? '').toString().trim().isNotEmpty) {
        final detail = (data['detail'] ?? '').toString().trim();
        final reason = data['error'].toString().trim();
        return NourCloudReply(
          reply: '',
          errorReason: 'Nour error: $reason${detail.isNotEmpty ? ' — $detail' : ''}',
        );
      }
      final reply = (data['reply'] ?? '').toString().trim();
      if (reply.isEmpty) {
        return NourCloudReply(
          reply: '',
          errorReason: (data['error'] ?? 'Empty AI response').toString(),
        );
      }

      final rawAction = data['action'] is Map
          ? JsonMap.from(data['action'] as Map)
          : const <String, dynamic>{};

      var parsedDesc = (rawAction['description'] ??
              rawAction['merchant'] ??
              rawAction['item'] ??
              rawAction['name'] ??
              rawAction['label'] ??
              rawAction['note'] ??
              rawAction['title'] ??
              '')
          .toString()
          .trim();

      final normalizedType =
          _normalizeActionType((rawAction['type'] ?? 'none').toString());
      if (parsedDesc.isEmpty && normalizedType == 'create_expense') {
        parsedDesc = _extractItemFromReply(reply);
      }

      final parsedAmount = _parseNumber(
        rawAction['amount'] ?? rawAction['amount_mad'] ?? rawAction['amountMad'],
      );
      var parsedTargetAmount = _parseNumber(
        rawAction['targetAmount'] ??
            rawAction['target_amount'] ??
            rawAction['target_mad'] ??
            rawAction['target'] ??
            rawAction['goalAmount'] ??
            rawAction['goal_amount'],
      );
      if (normalizedType == 'create_goal' &&
          parsedTargetAmount <= 0 &&
          parsedAmount > 0) {
        parsedTargetAmount = parsedAmount;
      }
      var parsedTitle = (rawAction['title'] ??
              rawAction['goalTitle'] ??
              rawAction['goal_title'] ??
              rawAction['name'] ??
              '')
          .toString()
          .trim();
      if (parsedTitle.isEmpty && normalizedType == 'create_goal') {
        parsedTitle = parsedDesc;
      }

      final action = NourAction(
        type: normalizedType,
        expenseId: (rawAction['expenseId'] ?? rawAction['expense_id'] ?? '')
            .toString()
            .trim(),
        goalId:
            (rawAction['goalId'] ?? rawAction['goal_id'] ?? '').toString().trim(),
        description: parsedDesc,
        title: parsedTitle,
        amount: parsedAmount,
        targetAmount: parsedTargetAmount,
        savedAmount: _parseNumber(
          rawAction['savedAmount'] ??
              rawAction['saved_amount'] ??
              rawAction['saved_mad'] ??
              rawAction['initialAmount'] ??
              rawAction['initial_amount'] ??
              rawAction['startingAmount'] ??
              rawAction['deposit'],
        ),
        currency: (rawAction['currency'] ?? currency).toString(),
        category: (rawAction['category'] ?? 'other').toString().toLowerCase(),
        icon: (rawAction['icon'] ?? 'savings').toString(),
      );

      return NourCloudReply(
        reply: reply,
        action: action,
        safeDailyMad: _parseNumber(data['safeDailyMad']),
        spentMad: _parseNumber(data['spentMad']),
        remainingMad: _parseNumber(data['remainingMad']),
        daysLeft: (data['daysLeft'] as num?)?.toInt() ?? 1,
      );
    } on TimeoutException {
      return const NourCloudReply(
        reply: '',
        errorReason: 'Nour took too long to respond. Please try again.',
      );
    } catch (e) {
      return NourCloudReply(
        reply: '',
        errorReason: 'Nour request failed: ${e.toString()}',
      );
    }
  }

  static Future<AiReceiptResult?> scanReceiptWithAi({
    required String ocrText,
    required String defaultCurrency,
  }) async {
    final client = _client;
    if (client == null || currentUser == null) return null;

    try {
      final res = await client.functions.invoke(
        'scan-receipt',
        body: {
          'ocrText': ocrText,
          'defaultCurrency': defaultCurrency,
        },
      ).timeout(const Duration(seconds: 20));
      if (res.status != 200 || res.data is! Map) return null;
      final data = JsonMap.from(res.data as Map);
      const allowedCats = {
        'food',
        'transport',
        'studies',
        'housing',
        'leisure',
        'health',
        'other',
      };
      final rawSplits = data['splits'];
      final mergedSplits = <String, ReceiptCategorySplit>{};
      if (rawSplits is List) {
        for (final item in rawSplits) {
          if (item is! Map) continue;
          final rawCat = (item['category'] ?? 'other').toString().trim().toLowerCase();
          final cat = allowedCats.contains(rawCat) ? rawCat : 'other';
          final amt = _parseNumber(item['amount']);
          if (amt <= 0) continue;
          final lbl = (item['label'] ?? '').toString().trim();
          final existing = mergedSplits[cat];
          if (existing != null) {
            final combinedLabel = existing.label.isEmpty
                ? lbl
                : (lbl.isEmpty || existing.label.contains(lbl)
                    ? existing.label
                    : '${existing.label}, $lbl');
            mergedSplits[cat] = ReceiptCategorySplit(
              category: cat,
              amount: double.parse((existing.amount + amt).toStringAsFixed(2)),
              label: combinedLabel,
            );
          } else {
            mergedSplits[cat] = ReceiptCategorySplit(
              category: cat,
              amount: double.parse(amt.toStringAsFixed(2)),
              label: lbl,
            );
          }
        }
      }

      return AiReceiptResult(
        merchant: (data['merchant'] ?? '').toString().trim(),
        amount: _parseNumber(data['amount']),
        currency: (data['currency'] ?? defaultCurrency).toString(),
        date: (data['date'] ?? '').toString().trim(),
        category: (data['category'] ?? 'other').toString().trim().toLowerCase(),
        splits: mergedSplits.values.toList(),
      );    } catch (_) {
      return null;
    }
  }

  static Future<CloudSyncResult> syncAllToCloud({
    required List<Expense> expenses,
    required double monthlyLimitMad,
    required Map<String, double> categoryCapsMad,
    required List<SavingsGoal> goals,
  }) async {
    final client = _client;
    final user = currentUser;
    if (client == null) {
      return const CloudSyncResult(
        ok: false,
        message: 'Supabase is not configured yet.',
      );
    }
    if (user == null) {
      return const CloudSyncResult(
        ok: false,
        message: 'Sign in with a cloud account to sync.',
      );
    }

    try {
      final now = DateTime.now().toUtc();
      final monthKey = _currentMonthKey();

      if (expenses.isNotEmpty) {
        final rows = expenses
            .map((e) => {
                  'id': e.id,
                  'user_id': user.id,
                  'description': e.description,
                  'amount_mad': e.amountMad,
                  'category': e.category,
                  'expense_date': e.date.toUtc().toIso8601String(),
                  'updated_at': now.toIso8601String(),
                })
            .toList();
        await client.from('expenses').upsert(rows, onConflict: 'id');
      }

      if (monthlyLimitMad >= 0) {
        await client.from('monthly_budgets').upsert(
          {
            'user_id': user.id,
            'month_key': monthKey,
            'limit_mad': monthlyLimitMad,
            'updated_at': now.toIso8601String(),
          },
          onConflict: 'user_id,month_key',
        );
      }

      if (categoryCapsMad.isNotEmpty) {
        final capRows = categoryCapsMad.entries
            .where((entry) => entry.value > 0)
            .map((entry) => {
                  'user_id': user.id,
                  'category': entry.key,
                  'cap_mad': entry.value,
                  'updated_at': now.toIso8601String(),
                })
            .toList();
        if (capRows.isNotEmpty) {
          await client.from('category_caps').upsert(
            capRows,
            onConflict: 'user_id,category',
          );
        }
      }

      if (goals.isNotEmpty) {
        final goalRows = goals
            .map((g) => {
                  'id': g.id,
                  'user_id': user.id,
                  'title': g.title,
                  'target_mad': g.targetMad,
                  'saved_mad': g.savedMad,
                  'is_completed': g.savedMad >= g.targetMad && g.targetMad > 0,
                  'is_archived': g.isArchived,
                  'updated_at': now.toIso8601String(),
                })
            .toList();
        await client.from('savings_goals').upsert(goalRows, onConflict: 'id');
      }

      return CloudSyncResult(
        ok: true,
        message: 'Synced ${expenses.length} expenses & ${goals.length} goals.',
        expensesSynced: expenses.length,
        goalsSynced: goals.length,
      );
    } catch (e) {
      return CloudSyncResult(ok: false, message: 'Sync failed: $e');
    }
  }
}