import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/default_category_rules.dart';
import '../core/supabase_config.dart';
import '../models/category_rule.dart';
import '../repositories/local_auth_repository.dart';
import '../services/miza_cloud_service.dart';

class SettingsProvider extends ChangeNotifier {
  SharedPreferences? _prefs;
  ThemeMode themeMode = ThemeMode.dark;
  String locale = 'en';
  String currency = 'MAD'; // 'MAD', 'USD', 'EUR'
  String aiMode = 'local';
  String mimoOutfit = 'volt';
  String displayName = '';
  String? currentUserId;
  String? currentUsername;
  String? currentUserEmail;
  String? authToken;
  String? profilePhotoPath;
  bool budgetAlertsEnabled = true;
  bool hasSeenOnboarding = false;
  final List<CategoryRule> customRules = [];

  static const Map<String, double> _madPerUnit = {
    'MAD': 1.0,
    'USD': 10.0,
    'EUR': 10.8,
  };

  static const List<String> supportedCurrencies = ['MAD', 'USD', 'EUR'];
  static const List<String> supportedLocales = ['en', 'fr', 'ar'];

  bool get isLoggedIn => currentUserId != null && currentUserId!.isNotEmpty;
  bool get isOnlineMode => aiMode == 'online';
  bool get hasProfilePhoto =>
      profilePhotoPath != null &&
      profilePhotoPath!.isNotEmpty &&
      File(profilePhotoPath!).existsSync();

  String get currencySymbol => switch (currency) {
        'USD' => '\$',
        'EUR' => '€',
        _ => 'MAD',
      };

  String get currencyLabel => switch (currency) {
        'USD' => 'USD (\$)',
        'EUR' => 'EUR (€)',
        _ => 'MAD (Dirham)',
      };

  double convertFromMad(double amountMad) {
    final rate = _madPerUnit[currency] ?? 1.0;
    return amountMad / rate;
  }

  double convertToMad(double amountInCurrentCurrency) {
    final rate = _madPerUnit[currency] ?? 1.0;
    return amountInCurrentCurrency * rate;
  }

  String _groupThousands(String intPart) => intPart.replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );

  String formatFromMad(double amountMad, {int? decimals}) {
    final converted = convertFromMad(amountMad);
    final places = decimals ?? (converted % 1 == 0 ? 0 : 2);
    final fixed = converted.toStringAsFixed(places);
    final parts = fixed.split('.');
    final intStr = _groupThousands(parts[0]);
    final numStr = parts.length == 2 ? '$intStr.${parts[1]}' : intStr;
    return switch (currency) {
      'USD' => '\$$numStr',
      'EUR' => '€$numStr',
      _ => '$numStr MAD',
    };
  }

  String formatAmountOnly(double amountMad, {int? decimals}) {
    final converted = convertFromMad(amountMad);
    final places = decimals ?? (converted % 1 == 0 ? 0 : 2);
    final fixed = converted.toStringAsFixed(places);
    final parts = fixed.split('.');
    final intStr = _groupThousands(parts[0]);
    return parts.length == 2 ? '$intStr.${parts[1]}' : intStr;
  }

  String _userKey(String name) =>
      currentUserId == null ? name : 'user_${currentUserId}_$name';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    hasSeenOnboarding = _prefs?.getBool('has_seen_onboarding') ?? false;
    themeMode = switch (_prefs?.getString('theme_mode') ?? 'dark') {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    final savedLocale = _prefs?.getString('locale') ?? 'en';
    locale = supportedLocales.contains(savedLocale) ? savedLocale : 'en';

    final savedCurrency = _prefs?.getString('currency') ?? 'MAD';
    currency = supportedCurrencies.contains(savedCurrency)
        ? savedCurrency
        : 'MAD';
    aiMode = _prefs?.getString('ai_mode') ??
        (SupabaseConfig.isConfigured ? 'online' : 'local');
    authToken = _prefs?.getString('auth_token');

    var savedUserId = _prefs?.getString('active_user_id');
    if (SupabaseConfig.isConfigured) {
      final currentSession = Supabase.instance.client.auth.currentSession;
      if (currentSession != null &&
          currentSession.user.id != savedUserId) {
        final cloudUserId = currentSession.user.id;
        final cloudUser =
            await LocalAuthRepository.instance.getUserById(cloudUserId);
        if (cloudUser != null) {
          savedUserId = cloudUserId;
          await _prefs?.setString('active_user_id', cloudUserId);
        } else {
          savedUserId = null;
          await _prefs?.remove('active_user_id');
        }
      }
    }
    if (savedUserId != null && savedUserId.isNotEmpty) {
      final user = await LocalAuthRepository.instance.getUserById(savedUserId);
      if (user != null) {
        currentUserId = user.id;
        displayName = user.fullName;
        currentUsername = user.username;
        currentUserEmail = user.email;
        if (!hasSeenOnboarding) {
          hasSeenOnboarding = true;
          await _prefs?.setBool('has_seen_onboarding', true);
        }
        _loadUserScopedSettings();
      } else {
        await _prefs?.remove('active_user_id');
      }
    }
  }

  Future<void> completeOnboarding() async {
    if (hasSeenOnboarding) return;
    hasSeenOnboarding = true;
    await _prefs?.setBool('has_seen_onboarding', true);
    notifyListeners();
  }

  void _loadUserScopedSettings() {
    mimoOutfit = _prefs?.getString(_userKey('mimo_outfit')) ?? 'volt';
    budgetAlertsEnabled =
        _prefs?.getBool(_userKey('budget_alerts_enabled')) ?? true;
    final savedPhoto = _prefs?.getString(_userKey('profile_photo'));
    profilePhotoPath = (savedPhoto != null && File(savedPhoto).existsSync())
        ? savedPhoto
        : null;
    customRules.clear();
    final raw = _prefs?.getString(_userKey('custom_rules'));
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        customRules.addAll(
          list.map((item) => CategoryRule(
                keyword: item['keyword'] as String,
                category: item['category'] as String,
              )),
        );
      } catch (_) {
        customRules.clear();
      }
    }
  }

  List<CategoryRule> get classificationRules => [
        ...customRules,
        ...defaultCategoryRules,
      ];

  Future<void> setActiveUser(LocalUser user) async {
    currentUserId = user.id;
    displayName = user.fullName;
    currentUsername = user.username;
    currentUserEmail = user.email;
    await _prefs?.setString('active_user_id', user.id);
    if (!hasSeenOnboarding) {
      hasSeenOnboarding = true;
      await _prefs?.setBool('has_seen_onboarding', true);
    }
    _loadUserScopedSettings();
    notifyListeners();
    unawaited(
      MizaCloudService.upsertProfile(
        displayName: displayName,
        username: currentUsername,
        currency: currency,
        locale: locale,
        budgetAlertsEnabled: budgetAlertsEnabled,
      ),
    );
    unawaited(syncProfilePhotoFromCloud());
  }

  Future<void> setProfilePhoto(String? path) async {
    profilePhotoPath = path;
    if (currentUserId != null) {
      if (path == null || path.isEmpty) {
        await _prefs?.remove(_userKey('profile_photo'));
        unawaited(MizaCloudService.clearProfilePhotoCloud());
      } else {
        await _prefs?.setString(_userKey('profile_photo'), path);
        unawaited(MizaCloudService.uploadProfilePhoto(File(path)));
      }
    }
    notifyListeners();
  }

  Future<void> syncProfilePhotoFromCloud() async {
    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return;
    final targetPath = '${Directory.systemTemp.path}/miza_avatar_$uid.jpg';
    final downloaded = await MizaCloudService.downloadProfilePhotoTo(targetPath);
    if (downloaded != null && File(downloaded).existsSync()) {
      profilePhotoPath = downloaded;
      await _prefs?.setString(_userKey('profile_photo'), downloaded);
      notifyListeners();
    }
  }

  Future<void> logout() async {
    currentUserId = null;
    currentUsername = null;
    currentUserEmail = null;
    displayName = '';
    authToken = null;
    profilePhotoPath = null;
    budgetAlertsEnabled = true;
    mimoOutfit = 'volt';
    customRules.clear();
    await _prefs?.remove('active_user_id');
    await _prefs?.remove('auth_token');
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode value) async {
    if (themeMode == value) return;
    themeMode = value;
    notifyListeners();
    final encoded = switch (value) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    unawaited(_prefs?.setString('theme_mode', encoded));
  }

  Future<void> setLocale(String value) async {
    if (!supportedLocales.contains(value) || locale == value) return;
    locale = value;
    notifyListeners();
    unawaited(_prefs?.setString('locale', value));
    unawaited(MizaCloudService.upsertProfile(locale: value));
  }

  Future<void> setCurrency(String value) async {
    if (!supportedCurrencies.contains(value) || currency == value) return;
    currency = value;
    notifyListeners();
    unawaited(_prefs?.setString('currency', value));
    unawaited(MizaCloudService.upsertProfile(currency: value));
  }

  Future<void> setBudgetAlertsEnabled(bool value) async {
    budgetAlertsEnabled = value;
    notifyListeners();
    if (currentUserId != null) {
      unawaited(_prefs?.setBool(_userKey('budget_alerts_enabled'), value));
    }
    unawaited(MizaCloudService.upsertProfile(budgetAlertsEnabled: value));
  }

  Future<void> setAiMode(String value) async {
    aiMode = value;
    notifyListeners();
    unawaited(_prefs?.setString('ai_mode', value));
  }

  Future<void> setMimoOutfit(String value) async {
    mimoOutfit = value;
    notifyListeners();
    if (currentUserId != null) {
      unawaited(_prefs?.setString(_userKey('mimo_outfit'), value));
    }
  }

  Future<void> setDisplayName(String value) async {
    displayName = value.trim().isEmpty ? displayName : value.trim();
    notifyListeners();
    unawaited(MizaCloudService.upsertProfile(displayName: displayName));
  }

  Future<void> saveAuthToken(String? token) async {
    authToken = token;
    notifyListeners();
    if (token == null || token.isEmpty) {
      unawaited(_prefs?.remove('auth_token'));
    } else {
      unawaited(_prefs?.setString('auth_token', token));
    }
  }

  Future<void> addRule(String keyword, String category) async {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty || currentUserId == null) return;
    customRules.removeWhere((rule) => rule.keyword.toLowerCase() == normalized);
    customRules.insert(0, CategoryRule(keyword: normalized, category: category));
    notifyListeners();
    await _persistRules();
  }

  Future<void> removeRule(String keyword) async {
    if (currentUserId == null) return;
    customRules.removeWhere((rule) => rule.keyword == keyword);
    notifyListeners();
    await _persistRules();
  }

  Future<void> _persistRules() async {
    await _prefs?.setString(
      _userKey('custom_rules'),
      jsonEncode(
        customRules
            .map((r) => {'keyword': r.keyword, 'category': r.category})
            .toList(),
      ),
    );
  }
}