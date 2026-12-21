import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/supabase_config.dart';
import 'providers/budget_provider.dart';
import 'providers/expense_provider.dart';
import 'providers/gamification_provider.dart';
import 'providers/settings_provider.dart';
import 'services/local_notification_service.dart';
import 'services/miza_cloud_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
  }
  final settings = SettingsProvider();
  await settings.init();
  await LocalNotificationService.instance.init(
    requestPermission: settings.budgetAlertsEnabled,
  );

  final budget = BudgetProvider();
  final gamification = GamificationProvider();
  final expenses = ExpenseProvider();

  await Future.wait([
    budget.init(userId: settings.currentUserId),
    gamification.init(userId: settings.currentUserId),
    expenses.init(userId: settings.currentUserId),
  ]);

  if (settings.isLoggedIn) {
    try {
      final snapshot = await MizaCloudService.fetchCloudSnapshot()
          .timeout(const Duration(seconds: 10));
      if (snapshot != null) {
        await budget.applyCloudSnapshot(snapshot);
        await expenses.applyCloudExpenses(snapshot.expenses);
      }
    } catch (_) {
      // Offline or slow connection: continue immediately with local SQLite data.
    }
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: budget),
        ChangeNotifierProvider.value(value: gamification),
        ChangeNotifierProvider.value(value: expenses),
      ],
      child: const SmartExpenseApp(),
    ),
  );
}
