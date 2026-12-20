import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'providers/budget_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/add_expense_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/expenses_list_screen.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/onboarding_setup_screen.dart';
import 'screens/settings_profile_screen.dart';
import 'screens/statistics_screen.dart';
import 'widgets/floating_frosted_dock.dart';

class SmartExpenseApp extends StatefulWidget {
  const SmartExpenseApp({super.key});

  @override
  State<SmartExpenseApp> createState() => _SmartExpenseAppState();
}

class _SmartExpenseAppState extends State<SmartExpenseApp> {
  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  static final ThemeData _lightTheme = AppTheme.light();
  static final ThemeData _darkTheme = AppTheme.dark();

  final Widget _authScreen = const AuthScreen();

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = context.select<SettingsProvider, bool>(
      (s) => s.isLoggedIn,
    );
    final currentUserId = context.select<SettingsProvider, String?>(
      (s) => s.currentUserId,
    );
    final hasSeenOnboarding = context.select<SettingsProvider, bool>(
      (s) => s.hasSeenOnboarding,
    );
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (s) => s.themeMode,
    );
    final localeCode = context.select<SettingsProvider, String>(
      (s) => s.locale,
    );

    final Widget homeScreen;
    if (isLoggedIn) {
      homeScreen = AppShell(key: ValueKey(currentUserId));
    } else if (!hasSeenOnboarding) {
      homeScreen = OnboardingSetupScreen(
        initialMonthlyLimit: context.read<BudgetProvider>().monthlyLimit,
        onSignIn: () => context.read<SettingsProvider>().completeOnboarding(),
        onGetStarted: (limit, ocrEnabled) {
          context.read<BudgetProvider>().setMonthlyLimit(limit);
          context.read<SettingsProvider>().completeOnboarding();
        },
      );
    } else {
      homeScreen = _authScreen;
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Miza AI',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      locale: Locale(localeCode),
      supportedLocales: const [
        Locale('en'),
        Locale('fr'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: homeScreen,
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  void _openAddExpense() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeDashboardScreen(
        onOpenExpenses: () => setState(() => _selectedIndex = 1),
        onOpenStats: () => setState(() => _selectedIndex = 2),
        onOpenProfile: () => setState(() => _selectedIndex = 3),
      ),
      const ExpensesListScreen(),
      const StatisticsScreen(),
      const SettingsProfileScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: IndexedStack(index: _selectedIndex, children: pages),
        ),
      ),
      bottomNavigationBar: FloatingFrostedDock(
        currentIndex: _selectedIndex,
        onSelect: (index) => setState(() => _selectedIndex = index),
        onAdd: _openAddExpense,
      ),
    );
  }
}