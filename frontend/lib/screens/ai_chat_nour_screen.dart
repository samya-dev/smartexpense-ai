import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/settings_provider.dart';
import '../services/miza_cloud_service.dart';
import 'add_expense_screen.dart';

class _ChatMessage {
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String? safeDailyValue;
  final String? goalImpact;
  final String? executedBadge;
  final String? executedType; // 'expense' | 'delete_expense' | 'goal' | 'goal_contrib' | 'budget' | 'category_cap'
  final String? executedRecordId;
  final double? executedDeltaMad;
  final double? previousBudgetMad;
  final String? targetCategory;
  final Expense? deletedExpenseBackup;
  final bool undone;
  final bool confirmed;
  final String? fallbackDescription;
  final double? fallbackAmount;
  final String? fallbackCategory;
  final bool isCloudReply;

  _ChatMessage({
    required this.isUser,
    required this.text,
    DateTime? timestamp,
    this.safeDailyValue,
    this.goalImpact,
    this.executedBadge,
    this.executedType,
    this.executedRecordId,
    this.executedDeltaMad,
    this.previousBudgetMad,
    this.targetCategory,
    this.deletedExpenseBackup,
    this.undone = false,
    this.confirmed = false,
    this.fallbackDescription,
    this.fallbackAmount,
    this.fallbackCategory,
    this.isCloudReply = false,
  }) : timestamp = timestamp ?? DateTime.now();

  _ChatMessage copyWith({
    bool? undone,
    bool? confirmed,
    String? executedBadge,
  }) {
    return _ChatMessage(
      isUser: isUser,
      text: text,
      timestamp: timestamp,
      safeDailyValue: safeDailyValue,
      goalImpact: goalImpact,
      executedBadge: executedBadge ?? this.executedBadge,
      executedType: executedType,
      executedRecordId: executedRecordId,
      executedDeltaMad: executedDeltaMad,
      previousBudgetMad: previousBudgetMad,
      targetCategory: targetCategory,
      deletedExpenseBackup: deletedExpenseBackup,
      undone: undone ?? this.undone,
      confirmed: confirmed ?? this.confirmed,
      fallbackDescription: fallbackDescription,
      fallbackAmount: fallbackAmount,
      fallbackCategory: fallbackCategory,
      isCloudReply: isCloudReply,
    );
  }

  JsonMap toJson() => {
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'safeDailyValue': safeDailyValue,
        'goalImpact': goalImpact,
        'executedBadge': executedBadge,
        'executedType': executedType,
        'executedRecordId': executedRecordId,
        'executedDeltaMad': executedDeltaMad,
        'previousBudgetMad': previousBudgetMad,
        'targetCategory': targetCategory,
        'deletedExpenseBackup': deletedExpenseBackup == null
            ? null
            : {
                'id': deletedExpenseBackup!.id,
                'description': deletedExpenseBackup!.description,
                'amountMad': deletedExpenseBackup!.amountMad,
                'date': deletedExpenseBackup!.date.toIso8601String(),
                'category': deletedExpenseBackup!.category,
                'isRecurring': deletedExpenseBackup!.isRecurring,
              },
        'undone': undone,
        'confirmed': confirmed,
        'fallbackDescription': fallbackDescription,
        'fallbackAmount': fallbackAmount,
        'fallbackCategory': fallbackCategory,
        'isCloudReply': isCloudReply,
      };

  factory _ChatMessage.fromJson(JsonMap json) {
    Expense? backup;
    if (json['deletedExpenseBackup'] is Map) {
      final b = JsonMap.from(json['deletedExpenseBackup'] as Map);
      backup = Expense(
        id: (b['id'] ?? '').toString(),
        description: (b['description'] ?? '').toString(),
        amountMad: (b['amountMad'] as num?)?.toDouble() ?? 0,
        date: DateTime.tryParse((b['date'] ?? '').toString()) ?? DateTime.now(),
        category: (b['category'] ?? 'other').toString(),
        isRecurring: b['isRecurring'] as bool? ?? false,
      );
    }

    return _ChatMessage(
      isUser: json['isUser'] as bool? ?? false,
      text: (json['text'] ?? '').toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ?? DateTime.now(),
      safeDailyValue: json['safeDailyValue'] as String?,
      goalImpact: json['goalImpact'] as String?,
      executedBadge: json['executedBadge'] as String?,
      executedType: json['executedType'] as String?,
      executedRecordId: json['executedRecordId'] as String?,
      executedDeltaMad: (json['executedDeltaMad'] as num?)?.toDouble(),
      previousBudgetMad: (json['previousBudgetMad'] as num?)?.toDouble(),
      targetCategory: json['targetCategory'] as String?,
      deletedExpenseBackup: backup,
      undone: json['undone'] as bool? ?? false,
      confirmed: json['confirmed'] as bool? ?? false,
      fallbackDescription: json['fallbackDescription'] as String?,
      fallbackAmount: (json['fallbackAmount'] as num?)?.toDouble(),
      fallbackCategory: json['fallbackCategory'] as String?,
      isCloudReply: json['isCloudReply'] as bool? ?? false,
    );
  }
}

class AiChatNourScreen extends StatefulWidget {
  const AiChatNourScreen({super.key});

  @override
  State<AiChatNourScreen> createState() => _AiChatNourScreenState();
}

class _AiChatNourScreenState extends State<AiChatNourScreen> {
  static const Color _violetCard = Color(0xFF8B5CF6);

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <_ChatMessage>[];
  bool _showPrefs = false;
  bool _briefMode = false;
  bool _useBudgets = true;
  bool _useGoals = true;
  bool _isLoading = false;
  String? _loadedForUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = context.read<SettingsProvider>().currentUserId ?? 'guest';
    if (_loadedForUserId != uid) {
      _loadedForUserId = uid;
      _loadSavedState(uid);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _historyKey(String uid) => 'user_${uid}_nour_chat_history';
  String _prefsKey(String uid) => 'user_${uid}_nour_ai_prefs';

  Future<void> _loadSavedState(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final rawHistory = prefs.getString(_historyKey(uid));
    final rawPrefs = prefs.getString(_prefsKey(uid));
    if (!mounted) return;

    if (rawPrefs != null && rawPrefs.isNotEmpty) {
      try {
        final p = JsonMap.from(jsonDecode(rawPrefs) as Map);
        setState(() {
          _briefMode = p['brief'] as bool? ?? false;
          _useBudgets = p['useBudgets'] as bool? ?? true;
          _useGoals = p['useGoals'] as bool? ?? true;
        });
      } catch (_) {}
    }

    if (rawHistory == null || rawHistory.isEmpty) {
      setState(() => _messages.clear());
      return;
    }
    try {
      final decoded = jsonDecode(rawHistory) as List<dynamic>;
      final restored = decoded
          .whereType()
          .map((e) => _ChatMessage.fromJson(JsonMap.from(e)))
          .toList();
      setState(() {
        _messages
          ..clear()
          ..addAll(restored);
      });
      _scrollToBottom(jump: true);
    } catch (_) {}
  }

  Future<void> _persistPrefs() async {
    final uid = _loadedForUserId ??
        context.read<SettingsProvider>().currentUserId ??
        'guest';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey(uid),
      jsonEncode({
        'brief': _briefMode,
        'useBudgets': _useBudgets,
        'useGoals': _useGoals,
      }),
    );
  }

  Future<void> _persistHistory() async {
    final uid = _loadedForUserId ??
        context.read<SettingsProvider>().currentUserId ??
        'guest';
    final prefs = await SharedPreferences.getInstance();
    final toSave = _messages.length > 100
        ? _messages.sublist(_messages.length - 100)
        : _messages;
    await prefs.setString(
      _historyKey(uid),
      jsonEncode(toSave.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> _confirmAndClearChat() async {
    if (_messages.isEmpty) return;
    final s = MizaStrings(context.read<SettingsProvider>().locale);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          s.isFr
              ? 'Nouvelle discussion ?'
              : s.isAr
                  ? 'محادثة جديدة؟'
                  : 'Start a new chat?',
        ),
        content: Text(
          s.isFr
              ? 'La discussion actuelle avec Nour sera effacée.'
              : s.isAr
                  ? 'سيتم مسح المحادثة الحالية مع نور.'
                  : 'Your current conversation with Nour will be cleared.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.isFr ? 'Annuler' : s.isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _violetCard),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.isFr ? 'Effacer' : s.isAr ? 'مسح' : 'Clear'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _messages.clear());
    final uid = _loadedForUserId ??
        context.read<SettingsProvider>().currentUserId ??
        'guest';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey(uid));
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (jump) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatMsgTime(DateTime ts, MizaStrings s) {
    final diff = DateTime.now().difference(ts);
    if (diff.inMinutes < 1) {
      return s.isFr ? 'À l’instant' : s.isAr ? 'الآن' : 'Just now';
    }
    return '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';
  }

  String _monthName(int month, MizaStrings s) {
    const en = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const fr = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    const ar = ['يناير', 'فبراير', 'مارس', 'أبريل', 'ماي', 'يونيو', 'يوليوز', 'غشت', 'شتنبر', 'أكتوبر', 'نونبر', 'دجنبر'];
    final i = (month - 1).clamp(0, 11);
    return s.isFr ? fr[i] : s.isAr ? ar[i] : en[i];
  }

  double _toMad(double amount, String currencyCode, SettingsProvider settings) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
        return amount * 10.0;
      case 'EUR':
        return amount * 10.8;
      case 'MAD':
        return amount;
      default:
        return settings.convertToMad(amount);
    }
  }

  String _cleanTitle(String raw, {String fallback = 'Savings Goal'}) {
    var cleaned = raw
        .replaceAll(RegExp(r'^[\s.:,\-–—]+|[\s.:,\-–—]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length < 2) return fallback;
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }

  String _guessCategory(String q) {
    if (RegExp(r'(taco|food|eat|caf[eé]|coffee|lunch|dinner|breakfast|snack|pizza|piza|burger|shawarma|repas|manger|petit.?d[eé]j|أكل|مطعم|قهوة)').hasMatch(q)) return 'food';
    if (RegExp(r'(taxi|tram|bus|transport|uber|indrive|careem|fuel|essence|train|oncf|parking|نقل|طاكسي|قطار)').hasMatch(q)) return 'transport';
    if (RegExp(r'(book|print|study|course|uni|school|livre|livres|étude|études|université|scolarité|دراسة|كتاب|جامعة)').hasMatch(q)) return 'studies';
    if (RegExp(r'(rent|water|electric|électricité|wifi|internet|bill|loyer|facture|كراء|ماء|كهرباء|home|house|houss|maison|table|دار|منزل)').hasMatch(q)) return 'housing';
    if (RegExp(r'(movie|cinema|game|fun|leisure|sport|gym|netflix|sortie|ترفيه|سينما|رياضة)').hasMatch(q)) return 'leisure';
    if (RegExp(r'(doctor|medical|médical|medecin|médecin|pharmacie|pharmacy|hospital|clinique|ordonnance|health|santé|طبيب|صيدلية|دواء|صحة)').hasMatch(q)) return 'health';
    return 'other';
  }

  double _estimateGoalPriceMad(String q) {
    if (RegExp(r'(macbook|laptop|pc|computer|ordinateur|حاسوب)').hasMatch(q)) return 12000;
    if (RegExp(r'(iphone|samsung|galaxy|phone|smartphone|t[eé]l[eé]phone|هاتف)').hasMatch(q)) return 10000;
    if (RegExp(r'(ipad|tablet|tablette)').hasMatch(q)) return 5500;
    if (RegExp(r'(ps5|playstation|xbox|nintendo|console)').hasMatch(q)) return 5500;
    if (RegExp(r'(home|house|apartment|appartement|maison|immobilier|منزل|دار)').hasMatch(q)) return 200000;
    if (RegExp(r'(dacia|car|voiture|auto|سيارة)').hasMatch(q)) return 120000;
    if (RegExp(r'(scooter|moto|bike|bicycle|cycle|v[eé]lo|دراجة)').hasMatch(q)) return 14000;
    if (RegExp(r'(trip|travel|vacation|holiday|voyage|flight|سفر|عطلة)').hasMatch(q)) return 5000;
    if (RegExp(r'(emergency|urgence|طوارئ)').hasMatch(q)) return 6000;
    return 3000;
  }

  Expense? _findMatchingExpense({
    required List<Expense> expenses,
    String expenseId = '',
    String description = '',
    double amount = 0,
    String currency = 'MAD',
    SettingsProvider? settings,
  }) {
    if (expenses.isEmpty) return null;
    if (expenseId.isNotEmpty) {
      final exact = expenses.where((e) => e.id == expenseId).toList();
      if (exact.isNotEmpty) return exact.first;
    }

    final sorted = [...expenses]..sort((a, b) => b.date.compareTo(a.date));
    final q = description.toLowerCase().trim();

    if (q.isEmpty ||
        RegExp(r'^(last|latest|recent|dernier|derni[eè]re|الأخير)$').hasMatch(q)) {
      return sorted.first;
    }

    final targetMad = (amount > 0 && settings != null)
        ? _toMad(amount, currency, settings)
        : 0.0;

    Expense? best;
    int bestScore = 0;

    for (final e in sorted) {
      int score = 0;
      final descLower = e.description.toLowerCase();
      if (descLower == q) {
        score += 100;
      } else if (descLower.contains(q) || q.contains(descLower)) {
        score += 60;
      } else {
        for (final word in q.split(RegExp(r'\s+'))) {
          if (word.length >= 3 && descLower.contains(word)) {
            score += 25;
          }
        }
      }
      if (e.category.toLowerCase() == q) {
        score += 30;
      }
      if (targetMad > 0 && (e.amountMad - targetMad).abs() < 1.0) {
        score += 40;
      }
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }

    return bestScore > 0 ? best : null;
  }

  double _extractFirstAmount(String q) {
    final kMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*k\b', caseSensitive: false).firstMatch(q);
    if (kMatch != null) {
      return (double.tryParse(kMatch.group(1)!.replaceAll(',', '.')) ?? 0) * 1000;
    }
    final numMatches = RegExp(r'\d+(?:[.,]\d+)?').allMatches(q).toList();
    if (numMatches.isEmpty) return 0;
    return double.tryParse(numMatches.first.group(0)!.replaceAll(',', '.')) ?? 0;
  }

  String _stripAmountAndFillerWords(String raw) {
    return raw
        // Strip numbers with or without attached currency/k units (e.g. "200mad", "200 dh", "1k")
        .replaceAll(
          RegExp(r'\d+(?:[.,]\d+)?\s*(?:k|mad|dh|dhs|usd|eur|\$|€)?', caseSensitive: false),
          ' ',
        )
        // Strip English, French, and Darija command/article stopwords
        .replaceAll(
          RegExp(
            r"\b(?:please|can|you|could|would|i|just|spent|paid|logged|log|bought|add|create|make|new|set|save|saving|an|a|the|my|expense|expenses|transaction|of|for|on|to|in|into|under|with|by|cr[eé]{1,2}r?|cr[eé]{1,2}|ajoute|ajouter|d[eé]pens[eé]?|pay[eé]|un|une|du|des|le|la|les|mon|ma|mes|de|pour|sur|dans|avec|khllast|khlast|sjel|sajel|b|bi|f|fi|dyal|dial|ta3|صرفت|خلصت|مصروف|أنشئ|أضف|من|في|على)\b",
            caseSensitive: false,
          ),
          ' ',
        )
        // Strip standalone currency tokens left behind
        .replaceAll(RegExp(r'\b(?:mad|dh|dhs|usd|eur)\b|\$|€', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'[:.,\-–—]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  NourAction _detectLocalAction(String query, SettingsProvider settings) {
    final q = query.toLowerCase();
    final amount = _extractFirstAmount(q);

    final cur = q.contains('€') || q.contains('eur')
        ? 'EUR'
        : (q.contains('\$') || q.contains('usd') ? 'USD' : settings.currency);

    // 1. Delete expense
    if (RegExp(r'\b(delete|remove|erase|cancel|supprim|effac|retir|حذف|امسح)\b').hasMatch(q) &&
        !RegExp(r'\b(goal|objectif|cap|plafond|budget|هدف)\b').hasMatch(q)) {
      final desc = _stripAmountAndFillerWords(
        query.replaceAll(
          RegExp(r'\b(delete|remove|erase|cancel|supprime|supprimer|efface|حذف|امسح)\b', caseSensitive: false),
          ' ',
        ),
      );

      return NourAction(
        type: 'delete_expense',
        description: desc,
        amount: amount,
        currency: cur,
      );
    }

    // 2. Set category cap
    if (amount > 0 &&
        RegExp(r'\b(cap|limit|plafond|limite|سقف)\b').hasMatch(q) &&
        RegExp(r'(food|transport|studies|housing|leisure|health|other|nourriture|étude|logement|loisir|santé)').hasMatch(q)) {
      return NourAction(
        type: 'set_category_cap',
        amount: amount,
        currency: cur,
        category: _guessCategory(q),
      );
    }

    // 3. Natural-language Darija expense detection
    final darijaNum = RegExp(
      r'\b(khllast|khlast|sjel|sajel)\s+(\d+(?:[.,]\d+)?)\s*(k)?',
      caseSensitive: false,
    ).firstMatch(q);
    if (darijaNum != null) {
      var parsedAmount = double.tryParse((darijaNum.group(2) ?? '0').replaceAll(',', '.')) ?? 0.0;
      if (darijaNum.group(3) != null) parsedAmount *= 1000;
      final rest = _stripAmountAndFillerWords(q.substring(darijaNum.end));
      final category = _guessCategory(rest);
      return NourAction(
        type: 'create_expense',
        description: _cleanTitle(rest, fallback: 'Expense'),
        amount: parsedAmount,
        currency: cur,
        category: category,
      );
    }

    // 4. Set monthly budget
    if (amount > 0 &&
        RegExp(r'\b(set|edit|change|update|make|modifier|changer|définir|fixe|تعديل|تغيير|ضع)\b').hasMatch(q) &&
        RegExp(r'\b(budget|ميزانية)\b').hasMatch(q)) {
      return NourAction(
        type: 'set_budget',
        amount: amount,
        currency: cur,
      );
    }

    // 5. Create savings goal
    final isGoalQuery = RegExp(
      r'\b(goal|goals|savings|save\s+(?:up\s+)?(?:for|to)|saving\s+(?:up\s+)?(?:for|to)|save\s+\d+(?:[.,]\d+)?\s*(?:k|mad|dh|dhs|usd|eur|\$|\u20ac)?\s+(?:for|to)|target\s+(?:of\s+)?\d+|objectif|\u00e9pargn|mettre\s+de\s+c\u00f4t\u00e9|\u00e9conomiser|\u0647\u062f\u0641|\u0627\u062f\u062e\u0627\u0631)\b',
      caseSensitive: false,
    ).hasMatch(q);
    final isGoalQuestion = RegExp(
      r'\b(how\s+much\s+did\s+i\s+save|can\s+i\s+afford|puis-je|what\s+can\s+i\s+do\s+to)\b',
      caseSensitive: false,
    ).hasMatch(q);

    if (isGoalQuery && !isGoalQuestion) {
      double savedDeposit = 0.0;
      final startMatch = RegExp(
        r"(?:i'?m\s+starting\s+(?:by|with)|starting\s+(?:by|with)|start\s+(?:with|by)|initial(?:\s+deposit)?|deposit\s+of|with\s+(?=\d)|je\s+commence\s+(?:avec|par)|d\u00e9part)\s*(\d+(?:[.,]\d+)?)\s*(k)?\s*(?:mad|dh|dhs|usd|eur|\$|\u20ac)?(?:\s+saved)?",
        caseSensitive: false,
      ).firstMatch(query);
      if (startMatch != null) {
        savedDeposit = double.tryParse(startMatch.group(1)!.replaceAll(',', '.')) ?? 0.0;
        if (startMatch.group(2) != null) savedDeposit *= 1000;
      }

      var withoutStart = query;
      if (startMatch != null) {
        withoutStart = withoutStart.replaceRange(startMatch.start, startMatch.end, ' ');
      }
      final goalTargetAmount = _extractFirstAmount(withoutStart.toLowerCase());

      final rawTitle = _stripAmountAndFillerWords(
        withoutStart.replaceAll(
          RegExp(r"\b(start|starting|initial|deposit|saved|savings|goal|goals|target|buy|get|up|objectif|\u00e9pargne|\u00e9conomiser|acheter|\u0647\u062f\u0641|\u0627\u062f\u062e\u0627\u0631)\b", caseSensitive: false),
          ' ',
        ),
      );

      final title = _cleanTitle(rawTitle, fallback: 'Savings Goal');
      final estimatedMad = _estimateGoalPriceMad(q);
      final targetAmount = goalTargetAmount > 0
          ? goalTargetAmount
          : (cur == 'MAD' ? estimatedMad : settings.convertFromMad(estimatedMad));

      final icon = RegExp(r'(home|house|apartment|maison|\u0645\u0646\u0632\u0644|\u062f\u0627\u0631)').hasMatch(q)
          ? 'home'
          : RegExp(r'(laptop|pc|mac|computer|ordinateur|\u062d\u0627\u0633\u0648\u0628)').hasMatch(q)
              ? 'laptop'
              : RegExp(r'(dacia|car|voiture|\u0633\u064a\u0627\u0631\u0629)').hasMatch(q)
                  ? 'car'
                  : RegExp(r'(trip|travel|flight|voyage|\u0633\u0641\u0631)').hasMatch(q)
                      ? 'flight'
                      : 'savings';
      return NourAction(
        type: 'create_goal',
        title: title,
        targetAmount: targetAmount,
        savedAmount: savedDeposit,
        currency: cur,
        icon: icon,
      );
    }
    // 6. Log new expense
    final hasCurrencyToken = RegExp(r'(?:\d\s*)?(?:mad|dh|dhs|usd|eur)\b|\$|€', caseSensitive: false).hasMatch(q);
    final hasExpenseVerb = RegExp(r'(spent|paid|logged|log|bought|add|create|cree|cr[eé]e|expense|payé|dépensé|ajout|consultation|achat|صرف|خلصت)').hasMatch(q);
    if (amount > 0 &&
        (hasExpenseVerb || hasCurrencyToken) &&
        !RegExp(r'(can i|afford|puis-je|نقدر|budget|cap|limit|plafond|goal|objectif)').hasMatch(q)) {
      final cleaned = _stripAmountAndFillerWords(query);
      final desc = _cleanTitle(cleaned, fallback: 'Expense');
      return NourAction(
        type: 'create_expense',
        description: desc,
        amount: amount,
        currency: cur,
        category: _guessCategory(q),
      );
    }

    return const NourAction();
  }

  Future<_ChatMessage> _applyActionAndBuildMessage({
    required String baseReply,
    required NourAction action,
    required bool isCloudReply,
    double? overrideSafeDailyMad,
    double? overrideRemainingMad,
  }) async {
    final settings = context.read<SettingsProvider>();
    final budget = context.read<BudgetProvider>();
    final expenseProv = context.read<ExpenseProvider>();
    final s = MizaStrings(settings.locale);

    final remaining = overrideRemainingMad ?? budget.remainingThisMonth(expenseProv.expenses);
    final safeDaily = overrideSafeDailyMad ?? budget.safeDaily(expenseProv.expenses);

    if (action.type == 'create_expense' && action.amount > 0) {
      if (budget.monthlyLimit <= 0) {
        final message = settings.locale == 'fr'
            ? 'Définissez d’abord votre budget mensuel avant d’enregistrer une dépense (par exemple « Fixe mon budget mensuel à 3000 MAD »).'
            : settings.locale == 'ar'
                ? 'حدّد ميزانيتك الشهرية أولًا قبل تسجيل المصروف (مثال: «ضع ميزانيتي الشهرية على 3000 درهم»).'
                : 'Please set a monthly budget first before logging an expense (for example, "Set my monthly budget to 3000 MAD").';
        return _ChatMessage(
          isUser: false,
          text: message,
          isCloudReply: isCloudReply,
        );
      }
      final amountMad = _toMad(action.amount, action.currency, settings);
      final desc = _cleanTitle(action.description, fallback: 'Expense');
      final cat = action.category.isNotEmpty ? action.category : _guessCategory(desc.toLowerCase());

      final err = await expenseProv.addExpense(
        description: desc,
        amountMad: amountMad,
        category: cat,
        monthlyLimit: budget.monthlyLimit > 0 ? budget.monthlyLimit : null,
      );

      if (err == null) {
        final createdId = expenseProv.expenses.isNotEmpty ? expenseProv.expenses.first.id : null;
        final newSafeDaily = budget.safeDaily(expenseProv.expenses);
        return _ChatMessage(
          isUser: false,
          text: baseReply,
          safeDailyValue: _useBudgets ? settings.formatFromMad(newSafeDaily, decimals: 2) : null,
          executedBadge: s.isFr
              ? 'Dépense ajoutée : $desc (${settings.formatFromMad(amountMad, decimals: 2)})'
              : s.isAr
                  ? 'تمت إضافة المصروف: $desc (${settings.formatFromMad(amountMad, decimals: 2)})'
                  : 'Logged expense: $desc (${settings.formatFromMad(amountMad, decimals: 2)})',
          executedType: 'expense',
          executedRecordId: createdId,
          isCloudReply: isCloudReply,
        );
      } else {
        return _ChatMessage(
          isUser: false,
          text: '$baseReply\n\n⚠️ $err',
          fallbackDescription: desc,
          fallbackAmount: amountMad,
          fallbackCategory: cat,
          isCloudReply: isCloudReply,
        );
      }
    }

    if (action.type == 'delete_expense') {
      final target = _findMatchingExpense(
        expenses: expenseProv.expenses,
        expenseId: action.expenseId,
        description: action.description,
        amount: action.amount,
        currency: action.currency,
        settings: settings,
      );

      if (target != null) {
        await expenseProv.deleteExpense(target.id);
        final newSafeDaily = budget.safeDaily(expenseProv.expenses);
        return _ChatMessage(
          isUser: false,
          text: baseReply,
          safeDailyValue: _useBudgets && budget.monthlyLimit > 0
              ? settings.formatFromMad(newSafeDaily, decimals: 2)
              : null,
          executedBadge: s.isFr
              ? 'Supprimé : ${target.description} (${settings.formatFromMad(target.amountMad, decimals: 2)})'
              : s.isAr
                  ? 'تم الحذف: ${target.description} (${settings.formatFromMad(target.amountMad, decimals: 2)})'
                  : 'Deleted: ${target.description} (${settings.formatFromMad(target.amountMad, decimals: 2)})',
          executedType: 'delete_expense',
          deletedExpenseBackup: target,
          isCloudReply: isCloudReply,
        );
      } else {
        return _ChatMessage(
          isUser: false,
          text: s.isFr
              ? 'Je n’ai trouvé aucune dépense correspondante à supprimer.'
              : s.isAr
                  ? 'لم أجد أي مصروف مطابق لحذفه.'
                  : 'I couldn’t find a matching expense to delete.',
          isCloudReply: isCloudReply,
        );
      }
    }

    if (action.type == 'create_goal') {
      final title = _cleanTitle(
        action.title.isNotEmpty ? action.title : action.description,
        fallback: 'Savings Goal',
      );
      final targetMad = action.targetAmount > 0
          ? _toMad(action.targetAmount, action.currency, settings)
          : _estimateGoalPriceMad(title.toLowerCase());
      final savedMad = action.savedAmount > 0
          ? _toMad(action.savedAmount, action.currency, settings)
          : 0.0;

      await budget.addGoal(
        title: title,
        targetMad: targetMad,
        savedMad: savedMad,
        icon: action.icon.isNotEmpty ? action.icon : 'savings',
      );      final createdId = budget.goals.isNotEmpty ? budget.goals.first.id : null;
      return _ChatMessage(
        isUser: false,
        text: baseReply,
        goalImpact: s.isFr ? 'Nouvel objectif' : s.isAr ? 'هدف جديد' : 'Goal Created',
        executedBadge: s.isFr
            ? 'Objectif créé : $title (${settings.formatFromMad(targetMad, decimals: 0)})'
            : s.isAr
                ? 'تم إنشاء الهدف: $title (${settings.formatFromMad(targetMad, decimals: 0)})'
                : 'Goal created: $title (${settings.formatFromMad(targetMad, decimals: 0)})',
        executedType: 'goal',
        executedRecordId: createdId,
        isCloudReply: isCloudReply,
      );
    }

    if (action.type == 'add_to_goal' && action.amount > 0 && budget.goals.isNotEmpty) {
      final deltaMad = _toMad(action.amount, action.currency, settings);
      final targetGoal = budget.goals.firstWhere(
        (g) => g.id == action.goalId || (action.title.isNotEmpty && g.title.toLowerCase().contains(action.title.toLowerCase())),
        orElse: () => budget.goals.first,
      );
      await budget.addToGoal(targetGoal.id, deltaMad);
      return _ChatMessage(
        isUser: false,
        text: baseReply,
        goalImpact: s.isFr ? 'Épargne mise à jour' : s.isAr ? 'تم التحديث' : 'Goal Updated',
        executedBadge: s.isFr
            ? '+${settings.formatFromMad(deltaMad, decimals: 0)} → ${targetGoal.title}'
            : s.isAr
                ? '+${settings.formatFromMad(deltaMad, decimals: 0)} → ${targetGoal.title}'
                : '+${settings.formatFromMad(deltaMad, decimals: 0)} added to ${targetGoal.title}',
        executedType: 'goal_contrib',
        executedRecordId: targetGoal.id,
        executedDeltaMad: deltaMad,
        isCloudReply: isCloudReply,
      );
    }

    if (action.type == 'set_budget' && action.amount > 0) {
      final prev = budget.monthlyLimit;
      final newLimitMad = _toMad(action.amount, action.currency, settings);
      final spentMad = budget.spentThisMonth(expenseProv.expenses);
      if (newLimitMad + 0.01 < spentMad) {
        final minFormatted = settings.formatFromMad(spentMad, decimals: 2);
        return _ChatMessage(
          isUser: false,
          text: s.isFr
              ? 'Impossible de fixer un budget inf\u00e9rieur \u00e0 vos d\u00e9penses actuelles ($minFormatted) car le cr\u00e9dit n\u2019est pas autoris\u00e9.'
              : s.isAr
                  ? '\u0644\u0627 \u064a\u0645\u0643\u0646 \u062a\u062d\u062f\u064a\u062f \u0645\u064a\u0632\u0627\u0646\u064a\u0629 \u0623\u0642\u0644 \u0645\u0646 \u0645\u0635\u0627\u0631\u064a\u0641\u0643 \u0627\u0644\u062d\u0627\u0644\u064a\u0629 ($minFormatted).'
                  : 'I cannot set a monthly budget lower than what you have already spent this month ($minFormatted), as credit/overdraft is not allowed.',
          isCloudReply: isCloudReply,
        );
      }
      await budget.setMonthlyLimit(newLimitMad, minAllowedMad: spentMad);
      final newSafeDaily = budget.safeDaily(expenseProv.expenses);
      return _ChatMessage(
        isUser: false,
        text: baseReply,
        safeDailyValue: settings.formatFromMad(newSafeDaily, decimals: 2),
        executedBadge: s.isFr
            ? 'Budget mensuel : ${settings.formatFromMad(newLimitMad, decimals: 0)}'
            : s.isAr
                ? 'الميزانية الشهرية: ${settings.formatFromMad(newLimitMad, decimals: 0)}'
                : 'Monthly budget set: ${settings.formatFromMad(newLimitMad, decimals: 0)}',
        executedType: 'budget',
        previousBudgetMad: prev,
        isCloudReply: isCloudReply,
      );
    }

    if (action.type == 'set_category_cap' && action.amount > 0) {
      final cat = expenseCategories.contains(action.category) ? action.category : 'other';
      final prevCap = budget.categoryCaps[cat] ?? 0;
      final newCapMad = _toMad(action.amount, action.currency, settings);
      await budget.setCategoryCap(cat, newCapMad);
      final catLabel = s.categoryName(cat);
      return _ChatMessage(
        isUser: false,
        text: baseReply,
        executedBadge: s.isFr
            ? 'Plafond $catLabel : ${settings.formatFromMad(newCapMad, decimals: 0)}'
            : s.isAr
                ? 'سقف $catLabel: ${settings.formatFromMad(newCapMad, decimals: 0)}'
                : '$catLabel cap set: ${settings.formatFromMad(newCapMad, decimals: 0)}',
        executedType: 'category_cap',
        targetCategory: cat,
        previousBudgetMad: prevCap,
        isCloudReply: isCloudReply,
      );
    }

    return _ChatMessage(
      isUser: false,
      text: baseReply,
      safeDailyValue: _useBudgets && safeDaily > 0
          ? settings.formatFromMad(safeDaily, decimals: 2)
          : null,
      goalImpact: _useGoals && budget.goals.isNotEmpty
          ? (remaining >= 0
              ? (s.isFr ? 'En bonne voie' : s.isAr ? 'ممتاز' : 'On Track')
              : (s.isFr ? 'Risqué' : s.isAr ? 'خطر' : 'At Risk'))
          : null,
      isCloudReply: isCloudReply,
    );
  }

  Future<_ChatMessage> _buildLocalReply(String query, {String? cloudError}) async {
    final q = query.toLowerCase();
    final settings = context.read<SettingsProvider>();
    final budget = context.read<BudgetProvider>();
    final expenses = context.read<ExpenseProvider>().expenses;
    final s = MizaStrings(settings.locale);

    final remaining = budget.remainingThisMonth(expenses);
    final daysLeft = budget.remainingDaysInMonth();
    final safeDaily = budget.safeDaily(expenses);

    final errorFooter = cloudError != null ? '\n\n_(Offline · Local)_' : '';

    final localAction = _detectLocalAction(query, settings);
    if (localAction.type == 'create_expense' && budget.monthlyLimit <= 0) {
      return _ChatMessage(
        isUser: false,
        text: settings.locale == 'fr'
            ? 'Définissez d’abord votre budget mensuel avant d’enregistrer une dépense (par exemple « Fixe mon budget mensuel à 3000 MAD »).'
            : settings.locale == 'ar'
                ? 'حدّد ميزانيتك الشهرية أولًا قبل تسجيل المصروف (مثال: «ضع ميزانيتي الشهرية على 3000 درهم»).'
                : 'Please set a monthly budget first before logging an expense (for example, "Set my monthly budget to 3000 MAD").',
      );
    }
    if (localAction.hasAction) {
      final startNote = localAction.savedAmount > 0
          ? ' with a starting deposit of **${settings.formatFromMad(_toMad(localAction.savedAmount, localAction.currency, settings), decimals: 0)}**'
          : '';
      final confirmText = switch (localAction.type) {
        'create_goal' =>
          'I’ve created your **${localAction.title}** savings goal with a target of **${settings.formatFromMad(_toMad(localAction.targetAmount, localAction.currency, settings), decimals: 0)}**$startNote.$errorFooter',
        'delete_expense' =>
          'Done! I’ve removed that expense from your history.$errorFooter',
        'set_budget' =>
          'Updated! Your monthly budget is now **${settings.formatFromMad(_toMad(localAction.amount, localAction.currency, settings), decimals: 0)}**.$errorFooter',
        'set_category_cap' =>
          'Set! Your **${s.categoryName(localAction.category)}** cap is now **${settings.formatFromMad(_toMad(localAction.amount, localAction.currency, settings), decimals: 0)}**.$errorFooter',
        _ => 'Done! I’ve logged **${localAction.description}** for you.$errorFooter',
      };
      return _applyActionAndBuildMessage(
        baseReply: confirmText,
        action: localAction,
        isCloudReply: false,
      );
    }

    final words = q.replaceAll(RegExp(r'[^a-z\u0600-\u06FF\s]'), '').trim().split(RegExp(r'\s+'));
    final isGreetingOrBanter = RegExp(r'^(hi|hello|hey|yo|salam|slm|salut|bonjour|coucou|blah|test|haha|ok)\b').hasMatch(q) ||
        (words.length <= 4 && !RegExp(r'(budget|spend|spent|goal|save|afford|food|forecast|reste|combien|objectif|dépens)').hasMatch(q));
    if (isGreetingOrBanter) {
      return _ChatMessage(
        isUser: false,
        text: 'Hey! 👋 Ready whenever you are. Ask me anything about your finances, or tell me to log an expense, create a savings goal, or update your budget.$errorFooter',
      );
    }

    return _ChatMessage(
      isUser: false,
      text: _useBudgets
          ? 'You have **${settings.formatFromMad(remaining, decimals: 2)}** remaining for the next **$daysLeft days** (**${settings.formatFromMad(safeDaily, decimals: 2)}/day**).$errorFooter'
          : 'Enable **Budgets** in AI Preferences to check your live balance.$errorFooter',
      safeDailyValue: _useBudgets ? settings.formatFromMad(safeDaily, decimals: 2) : null,
      goalImpact: _useGoals ? (s.isFr ? 'Actif' : s.isAr ? 'نشط' : 'Active') : null,
    );
  }

  Future<void> _undoMessageAction(int index) async {
    final msg = _messages[index];
    if (msg.undone) return;

    final expenseProv = context.read<ExpenseProvider>();
    final budget = context.read<BudgetProvider>();
    final s = MizaStrings(context.read<SettingsProvider>().locale);

    if (msg.executedType == 'expense' && msg.executedRecordId != null) {
      await expenseProv.deleteExpense(msg.executedRecordId!);
    } else if (msg.executedType == 'delete_expense' && msg.deletedExpenseBackup != null) {
      final b = msg.deletedExpenseBackup!;
      await expenseProv.addExpense(
        description: b.description,
        amountMad: b.amountMad,
        category: b.category,
        date: b.date,
        isRecurring: b.isRecurring,
      );
    } else if (msg.executedType == 'goal' && msg.executedRecordId != null) {
      await budget.deleteGoal(msg.executedRecordId!);
    } else if (msg.executedType == 'goal_contrib' &&
        msg.executedRecordId != null &&
        msg.executedDeltaMad != null) {
      await budget.subtractFromGoal(msg.executedRecordId!, msg.executedDeltaMad!);
    } else if (msg.executedType == 'budget' && msg.previousBudgetMad != null) {
      await budget.setMonthlyLimit(msg.previousBudgetMad!);
    } else if (msg.executedType == 'category_cap' && msg.targetCategory != null) {
      final prev = msg.previousBudgetMad ?? 0;
      if (prev > 0) {
        await budget.setCategoryCap(msg.targetCategory!, prev);
      } else {
        await budget.deleteCategoryCap(msg.targetCategory!);
      }
    }

    if (!mounted) return;
    setState(() {
      _messages[index] = msg.copyWith(
        undone: true,
        executedBadge: s.isFr ? 'Action annulée' : s.isAr ? 'تم التراجع' : 'Undone',
      );
    });
    await _persistHistory();
  }

  Future<void> _confirmMessageAction(int index) async {
    final msg = _messages[index];
    if (msg.confirmed || msg.undone) return;
    final s = MizaStrings(context.read<SettingsProvider>().locale);
    if (!mounted) return;
    setState(() {
      _messages[index] = msg.copyWith(
        confirmed: true,
        executedBadge: s.isFr
            ? '✓ Confirmé'
            : s.isAr
                ? '✓ تم التأكيد'
                : '✓ Confirmed',
      );
    });
    await _persistHistory();
  }

  bool _isExecutableAction(NourAction action) {
    switch (action.type) {
      case 'create_expense':
      case 'add_to_goal':
      case 'set_budget':
      case 'set_category_cap':
        return action.amount > 0;
      case 'create_goal':
        return action.targetAmount > 0 ||
            action.amount > 0 ||
            action.title.trim().isNotEmpty;      case 'delete_expense':
        return true;
      default:
        return false;
    }
  }

  Future<void> _send([String? preset]) async {
    if (_isLoading) return;
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;

    final settings = context.read<SettingsProvider>();
    final s = MizaStrings(settings.locale);
    final localeCode = s.isFr ? 'fr' : s.isAr ? 'ar' : 'en';
    final bool isConnected =
        settings.aiMode == 'online' && Supabase.instance.client.auth.currentSession != null;

    final historyPayload = _messages
        .reversed
        .take(12)
        .toList()
        .reversed
        .map((m) => {'role': m.isUser ? 'user' : 'model', 'text': m.text})
        .toList();

    _controller.clear();
    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: text));
      _isLoading = true;
    });
    await _persistHistory();
    _scrollToBottom();

    final cloudReply = await MizaCloudService.askNour(
      message: text,
      locale: localeCode,
      currency: settings.currency,
      history: historyPayload,
      brief: _briefMode,
      useBudgets: _useBudgets,
      useGoals: _useGoals,
    );

    if (!mounted) return;

    final _ChatMessage replyMessage;
    if (cloudReply != null && !cloudReply.isError) {
      final effectiveAction = _isExecutableAction(cloudReply.action)
          ? cloudReply.action
          : _detectLocalAction(text, settings);

      replyMessage = await _applyActionAndBuildMessage(
        baseReply: cloudReply.reply,
        action: effectiveAction,
        isCloudReply: true,
        overrideSafeDailyMad: cloudReply.safeDailyMad,
        overrideRemainingMad: cloudReply.remainingMad,
      );
    } else if (isConnected) {
      replyMessage = _ChatMessage(
        isUser: false,
        text: cloudReply?.errorReason ?? 'Nour request failed.',
        isCloudReply: true,
      );
    } else {
      replyMessage = await _buildLocalReply(text, cloudError: cloudReply?.errorReason);
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _messages.add(replyMessage);
    });
    await _persistHistory();
    _scrollToBottom();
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
    final expenses = context.watch<ExpenseProvider>().expenses;
    final s = MizaStrings.of(context);
    final bool isConnected =
        settings.aiMode == 'online' && Supabase.instance.client.auth.currentSession != null;
    final alerts = budget.categoryAlerts(expenses);
    final safeDaily = budget.safeDaily(expenses);
    final monthName = _monthName(DateTime.now().month, s);

    final bannerTitle = alerts.isNotEmpty
        ? '${s.categoryName(alerts.first.category)} · ${alerts.first.percent}%'
        : (s.isFr ? 'Rythme de $monthName' : s.isAr ? 'وتيرة $monthName' : '$monthName Pace');
    final bannerSub = alerts.isNotEmpty
        ? (s.isFr ? 'Pensez à freiner cette catégorie.' : s.isAr ? 'حاول تقليل الصرف في هذه الفئة.' : 'Consider pausing spending in this category.')
        : (s.isFr ? 'Budget sûr : ${settings.formatFromMad(safeDaily, decimals: 2)}/jour.' : s.isAr ? 'الحد اليومي: ${settings.formatFromMad(safeDaily, decimals: 2)}.' : 'Safe daily: ${settings.formatFromMad(safeDaily, decimals: 2)}/day.');

    final chips = s.isFr
        ? ['Réduire food de 10%', 'Prévision fin de mois', 'Fuites de dépenses']
        : s.isAr
            ? ['تقليل الأكل 10%', 'توقعات نهاية الشهر', 'أكبر المصاريف']
            : ['Cut food by 10%', 'Forecast month end', 'Top spending leaks'];

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Material(
                    color: card,
                    shape: CircleBorder(side: BorderSide(color: outline)),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(Icons.arrow_back_rounded, size: 20, color: text),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: elevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: outline.withValues(alpha: 0.7)),
                          ),
                          child: Center(
                            child: CustomPaint(
                              size: const Size(16, 16),
                              painter: _NourOwlPainter(color: text),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Nour',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF12151D),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isConnected
                                  ? Colors.greenAccent.withValues(alpha: 0.35)
                                  : MizaColors.darkOutline,
                            ),
                          ),
                          child: Text(
                            isConnected ? 'Online · Gemini' : 'Offline · Local',
                            style: TextStyle(
                              color: isConnected
                                  ? Colors.greenAccent
                                  : MizaColors.darkText.withValues(alpha: 0.78),
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: card,
                    shape: CircleBorder(side: BorderSide(color: outline)),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _messages.isEmpty ? null : _confirmAndClearChat,
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.edit_square,
                          size: 18,
                          color: _messages.isEmpty ? muted.withValues(alpha: 0.4) : text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: elevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: outline),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bannerTitle,
                                style: TextStyle(
                                  color: text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                bannerSub,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.show_chart_rounded, color: _violetCard),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_messages.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: outline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            CustomPaint(size: const Size(15, 15), painter: _NourOwlPainter(color: text)),
                            const SizedBox(width: 7),
                            Text('Nour', style: TextStyle(color: text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 8),
                          Text(
                            s.isFr
                                ? 'Posez-moi n’importe quelle question sur vos finances ou vos objectifs, ou demandez-moi d’enregistrer une dépense, créer un objectif ou ajuster votre budget.'
                                : s.isAr
                                    ? 'اسألني أي سؤال عن ميزانيتك أو أهدافك، أو اطلب مني تسجيل مصروف، إنشاء هدف ادخار، أو تعديل الميزانية.'
                                    : 'Ask me anything about your finances, savings plans, or goals — or tell me to log an expense, create a goal, or update your budget.',
                            style: TextStyle(color: text, fontSize: 13.5, height: 1.45),
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(_messages.length, (index) {
                      final m = _messages[index];
                      if (m.isUser) {
                        return Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12, left: 48),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(color: _violetCard, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              m.text,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35),
                            ),
                          ),
                        );
                      }
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12, right: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), border: Border.all(color: outline)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              CustomPaint(size: const Size(15, 15), painter: _NourOwlPainter(color: text)),
                              const SizedBox(width: 7),
                              Text('Nour', style: TextStyle(color: text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                              const Spacer(),
                              Text(
                                _formatMsgTime(m.timestamp, s),
                                style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w500),
                              ),
                            ]),
                            const SizedBox(height: 8),
                            _RichChatText(text: m.text, color: text),
                            if (m.executedBadge != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: elevated,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: outline),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          m.undone
                                              ? Icons.undo_rounded
                                              : Icons.check_circle_rounded,
                                          size: 18,
                                          color: m.undone ? muted : _violetCard,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            m.executedBadge!,
                                            style: TextStyle(
                                              color: m.undone ? muted : text,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!m.undone && !m.confirmed) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: () =>
                                                  _confirmMessageAction(index),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: _violetCard,
                                                foregroundColor: Colors.white,
                                                minimumSize: const Size(0, 36),
                                              ),
                                              child: Text(
                                                s.isFr
                                                    ? 'Confirmer'
                                                    : s.isAr
                                                        ? 'تأكيد'
                                                        : 'Confirm',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: () =>
                                                  _undoMessageAction(index),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: _violetCard,
                                                minimumSize: const Size(0, 36),
                                              ),
                                              child: Text(
                                                s.isFr
                                                    ? 'Annuler'
                                                    : s.isAr
                                                        ? 'تراجع'
                                                        : 'Undo',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            if (m.safeDailyValue != null || m.goalImpact != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (m.safeDailyValue != null)
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(14)),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(s.safeToday, style: TextStyle(color: muted, fontSize: 11)),
                                            const SizedBox(height: 2),
                                            Text(m.safeDailyValue!, style: TextStyle(color: text, fontSize: 13.5, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (m.safeDailyValue != null && m.goalImpact != null) const SizedBox(width: 8),
                                  if (m.goalImpact != null)
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(14)),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(s.isFr ? 'Impact' : s.isAr ? 'التأثير' : 'Goal Impact', style: TextStyle(color: muted, fontSize: 11)),
                                            const SizedBox(height: 2),
                                            Text(m.goalImpact!, style: TextStyle(color: text, fontSize: 13.5, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (m.fallbackAmount != null) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AddExpenseScreen(
                                        initialDescription: m.fallbackDescription,
                                        initialAmount: m.fallbackAmount,
                                        initialCategory: m.fallbackCategory,
                                      ),
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(backgroundColor: _violetCard, foregroundColor: Colors.white, shape: const StadiumBorder()),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: Text(s.addExpense, style: const TextStyle(fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  if (_isLoading)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12, right: 64),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), border: Border.all(color: outline)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: _violetCard),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            s.isFr ? 'Nour réfléchit...' : s.isAr ? 'نور تفكر...' : 'Nour is thinking...',
                            style: TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: chips.map((c) => InkWell(
                      onTap: _isLoading ? null : () => _send(c),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(999), border: Border.all(color: outline)),
                        child: Text(c, style: TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    )).toList(),
                  ),
                ],
              ),
            ),
            if (_showPrefs)
              Container(
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), border: Border.all(color: outline)),
                child: Column(
                  children: [
                    Row(children: [
                      Text(s.isFr ? 'Préférences IA' : s.isAr ? 'تفضيلات الذكاء' : 'AI Preferences', style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      InkWell(onTap: () => setState(() => _showPrefs = false), child: Icon(Icons.close_rounded, size: 18, color: muted)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Text(s.isFr ? 'Style' : s.isAr ? 'الأسلوب' : 'Reply Style', style: TextStyle(color: muted, fontSize: 12.5)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: elevated, borderRadius: BorderRadius.circular(999)),
                        child: Row(children: [
                          _ToggleChip(
                            label: s.isFr ? 'Bref' : s.isAr ? 'مختصر' : 'Brief',
                            active: _briefMode,
                            activeColor: _violetCard,
                            activeTextColor: Colors.white,
                            onTap: () {
                              setState(() => _briefMode = true);
                              _persistPrefs();
                            },
                          ),
                          _ToggleChip(
                            label: s.isFr ? 'Détaillé' : s.isAr ? 'مفصّل' : 'Detailed',
                            active: !_briefMode,
                            activeColor: _violetCard,
                            activeTextColor: Colors.white,
                            onTap: () {
                              setState(() => _briefMode = false);
                              _persistPrefs();
                            },
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Text(s.isFr ? 'Contexte' : s.isAr ? 'السياق' : 'Context Access', style: TextStyle(color: muted, fontSize: 12.5)),
                      const Spacer(),
                      _ToggleChip(
                        label: s.quickBudget,
                        active: _useBudgets,
                        activeColor: _violetCard,
                        activeTextColor: Colors.white,
                        onTap: () {
                          setState(() => _useBudgets = !_useBudgets);
                          _persistPrefs();
                        },
                      ),
                      const SizedBox(width: 6),
                      _ToggleChip(
                        label: s.isFr ? 'Objectifs' : s.isAr ? 'الأهداف' : 'Goals',
                        active: _useGoals,
                        activeColor: _violetCard,
                        activeTextColor: Colors.white,
                        onTap: () {
                          setState(() => _useGoals = !_useGoals);
                          _persistPrefs();
                        },
                      ),
                    ]),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                decoration: BoxDecoration(color: MizaColors.dockBg, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  children: [
                    Material(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _showPrefs = !_showPrefs),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(Icons.tune_rounded, size: 18, color: Colors.white.withValues(alpha: 0.9)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        onSubmitted: (_) => _send(),
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: s.isFr
                              ? 'Demandez à Nour sur votre budget...'
                              : s.isAr
                                  ? 'اسأل نور عن ميزانيتك...'
                                  : 'Ask Nour about your budget...',
                          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13.5),
                          filled: false,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    Material(
                      color: _isLoading ? _violetCard.withValues(alpha: 0.5) : _violetCard,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _isLoading ? null : _send,
                        child: const SizedBox(width: 38, height: 38, child: Icon(Icons.arrow_upward_rounded, size: 19, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RichChatText extends StatelessWidget {
  final String text;
  final Color color;

  const _RichChatText({required this.text, required this.color});

  List<InlineSpan> _parseBoldSpans(String line, TextStyle baseStyle) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*');
    int lastEnd = 0;
    for (final match in pattern.allMatches(line)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: line.substring(lastEnd, match.start), style: baseStyle));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: baseStyle.copyWith(fontWeight: FontWeight.w800),
        ),
      );
      lastEnd = match.end;
    }
    if (lastEnd < line.length) {
      spans.add(TextSpan(text: line.substring(lastEnd), style: baseStyle));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      color: color,
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
      height: 1.48,
    );
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((rawLine) {
        final trimmed = rawLine.trimLeft();
        if (trimmed.isEmpty) {
          return const SizedBox(height: 6);
        }
        final isBullet = trimmed.startsWith('* ') || trimmed.startsWith('- ');
        final content = isBullet ? trimmed.substring(2) : rawLine;
        if (isBullet) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: baseStyle.copyWith(fontWeight: FontWeight.w800)),
                Expanded(
                  child: RichText(
                    text: TextSpan(children: _parseBoldSpans(content, baseStyle)),
                  ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: RichText(
            text: TextSpan(children: _parseBoldSpans(content, baseStyle)),
          ),
        );
      }).toList(),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final String label;
  final bool active;
  final Color activeColor;
  final Color activeTextColor;
  final VoidCallback onTap;

  const _ToggleChip({
    required this.label,
    required this.active,
    required this.activeColor,
    this.activeTextColor = MizaColors.lightText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeColor : (dark ? MizaColors.darkElevated : MizaColors.lightElevated),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? activeTextColor : (dark ? MizaColors.darkMuted : MizaColors.lightMuted),
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _NourOwlPainter extends CustomPainter {
  final Color color;
  const _NourOwlPainter({required this.color});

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
  bool shouldRepaint(covariant _NourOwlPainter oldDelegate) => oldDelegate.color != color;
}