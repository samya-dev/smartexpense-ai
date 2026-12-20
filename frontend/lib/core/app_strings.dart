import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';

class MizaStrings {
  final String lang;

  const MizaStrings(this.lang);

  static MizaStrings of(BuildContext context, {bool listen = true}) {
    final code = listen
        ? context.watch<SettingsProvider>().locale
        : context.read<SettingsProvider>().locale;
    return MizaStrings(code);
  }

  bool get isFr => lang == 'fr';
  bool get isAr => lang == 'ar';

  String _t(String en, String fr, String ar) {
    if (isFr) return fr;
    if (isAr) return ar;
    return en;
  }

  // ── General ──────────────────────────────────────────────
  String get appName => 'Miza AI';
  String get cancel => _t('Cancel', 'Annuler', 'إلغاء');
  String get save => _t('Save', 'Enregistrer', 'حفظ');
  String get delete => _t('Delete', 'Supprimer', 'حذف');
  String get edit => _t('Edit', 'Modifier', 'تعديل');
  String get done => _t('Done', 'Terminé', 'تم');
  String get clear => _t('Clear', 'Effacer', 'مسح');
  String get back => _t('Back', 'Retour', 'رجوع');
  String get all => _t('All', 'Tout', 'الكل');
  String get today => _t('Today', "Aujourd'hui", 'اليوم');
  String get yesterday => _t('Yesterday', 'Hier', 'أمس');

  // ── Bottom Nav ───────────────────────────────────────────
  String get navHome => _t('Home', 'Accueil', 'الرئيسية');
  String get navExpenses => _t('Expenses', 'Dépenses', 'المصاريف');
  String get navStats => _t('Stats', 'Stats', 'الإحصائيات');
  String get navProfile => _t('Profile', 'Profil', 'حسابي');

  // ── Auth ─────────────────────────────────────────────────
  String get signIn => _t('Sign In', 'Connexion', 'تسجيل الدخول');
  String get createAccount =>
      _t('Create Account', 'Créer un compte', 'إنشاء حساب');
  String get fullName => _t('Full Name', 'Nom complet', 'الاسم الكامل');
  String get username => _t('Username', "Nom d'utilisateur", 'اسم المستخدم');
  String get email => _t('Email', 'E-mail', 'البريد الإلكتروني');
  String get password => _t('Password', 'Mot de passe', 'كلمة المرور');
  String get confirmPassword => _t(
        'Confirm Password',
        'Confirmer le mot de passe',
        'تأكيد كلمة المرور',
      );
  String get authSubtitle => _t(
        'Set up your wallet and start tracking goals.',
        'Configurez votre portefeuille et suivez vos objectifs.',
        'جهّز محفظتك وابدأ تتبّع أهدافك.',
      );

  // ── Onboarding ───────────────────────────────────────────
  String get getStarted => _t('Get Started', 'Commencer', 'ابدأ الآن');
  String get monthlyLimit =>
      _t('Monthly Limit', 'Plafond mensuel', 'الحد الشهري');
  String get smartReceiptOcr =>
      _t('Smart Receipt OCR', 'Scan intelligent de reçus', 'مسح الفواتير');

  // ── Home Dashboard ───────────────────────────────────────
  String get remaining => _t('Remaining', 'Restant', 'المتبقي');
  String get safeToday => _t('Safe Today', 'Budget du jour', 'المسموح اليوم');
  String get activeGoals =>
      _t('Active Goals', 'Objectifs actifs', 'الأهداف النشطة');
  String get addExpense =>
      _t('Add Expense', 'Ajouter dépense', 'إضافة مصروف');
  String get quickBudget => _t('Budget', 'Budget', 'الميزانية');
  String get quickAskAi => _t('Ask AI', 'IA', 'اسأل AI');
  String get quickAddGoal => _t('Add Goal', 'Objectif', 'هدف جديد');
  String get quickStats => _t('Stats', 'Stats', 'إحصائيات');
  String get spentMonth =>
      _t('Spent Month', 'Dépensé ce mois', 'مصروف الشهر');
  String get manageExpenses =>
      _t('Manage Expenses', 'Gérer les dépenses', 'إدارة المصاريف');

  // ── Add Expense ──────────────────────────────────────────
  String get amount => _t('Amount', 'Montant', 'المبلغ');
  String get category => _t('Category', 'Catégorie', 'الفئة');
  String get selectOne => _t('Select one', 'Choisir', 'اختر واحدة');
  String get date => _t('Date', 'Date', 'التاريخ');
  String get payment => _t('Payment', 'Paiement', 'الدفع');
  String get noteHint => _t(
        'Add a note or merchant...',
        'Note ou commerçant...',
        'أضف ملاحظة أو اسم المتجر...',
      );
  String get saveExpense =>
      _t('Save Expense', 'Enregistrer la dépense', 'حفظ المصروف');
  String get scanReceipt =>
      _t('Scan Receipt', 'Scanner un reçu', 'مسح فاتورة');
  String get takePhoto =>
      _t('Take Photo', 'Prendre une photo', 'التقاط صورة');
  String get chooseFromGallery =>
      _t('Choose from Gallery', 'Choisir dans la galerie', 'من المعرض');

  // ── Expenses List ────────────────────────────────────────
  String get searchExpenses =>
      _t('Search expenses...', 'Rechercher...', 'ابحث عن مصروف...');
  String get noExpenses =>
      _t('No expenses yet', 'Aucune dépense', 'لا توجد مصاريف بعد');

  // ── Budgets & Goals ──────────────────────────────────────
  String get budgetsAndGoals =>
      _t('Budgets & Goals', 'Budgets & Objectifs', 'الميزانية والأهداف');
  String get createGoal =>
      _t('Create Goal', 'Créer un objectif', 'إنشاء هدف');
  String get archivedGoals =>
      _t('Archived Goals', 'Objectifs archivés', 'الأهداف المؤرشفة');
  String get goalAchieved =>
      _t('Goal Achieved!', 'Objectif atteint !', 'تحقّق الهدف!');
  String get deleteGoalTitle =>
      _t('Delete Goal?', 'Supprimer l’objectif ?', 'حذف الهدف؟');

  // ── Notifications ────────────────────────────────────────
  String get notifications =>
      _t('Notifications', 'Notifications', 'الإشعارات');
  String get noAlerts =>
      _t("You're all caught up", 'Aucune alerte', 'لا توجد تنبيهات جديدة');

  // ── Settings & Profile ───────────────────────────────────
  String get currency => _t('Currency', 'Devise', 'العملة');
  String get language => _t('Language', 'Langue', 'اللغة');
  String get appearance => _t('Appearance', 'Apparence', 'المظهر');
  String get lightMode => _t('Light Mode', 'Mode clair', 'الوضع الفاتح');
  String get darkMode => _t('Dark Mode', 'Mode sombre', 'الوضع الداكن');
  String get budgetAlerts =>
      _t('Budget Alerts', 'Alertes budget', 'تنبيهات الميزانية');
  String get exportCsv =>
      _t('Export CSV', 'Exporter en CSV', 'تصدير CSV');
  String get exportCsvSubtitle => _t(
        'Share all expenses as a spreadsheet',
        'Partager toutes vos dépenses',
        'مشاركة جميع المصاريف كجدول',
      );
  String get signOut => _t('Sign Out', 'Déconnexion', 'تسجيل الخروج');
  String get signOutTitle =>
      _t('Sign out of Miza?', 'Quitter Miza ?', 'تسجيل الخروج من Miza؟');
  String get signOutBody => _t(
        "Your budgets and expenses stay saved. You'll return to Sign In.",
        'Vos budgets et dépenses restent enregistrés. Vous reviendrez à la connexion.',
        'تبقى ميزانيتك ومصاريفك محفوظة وستعود إلى شاشة تسجيل الدخول.',
      );
  String get uploadImage =>
      _t('Upload Image', 'Changer photo', 'رفع صورة');
  String get defaultFace =>
      _t('Default Face', 'Avatar par défaut', 'الصورة الافتراضية');

  // ── Categories ───────────────────────────────────────────
  String categoryName(String key) => switch (key.toLowerCase()) {
        'food' => _t('Food', 'Alimentation', 'طعام'),
        'transport' => _t('Transport', 'Transport', 'نقل'),
        'studies' => _t('Studies', 'Études', 'دراسة'),
        'housing' => _t('Housing', 'Logement', 'سكن'),
        'leisure' => _t('Leisure', 'Loisirs', 'ترفيه'),
        'health' => _t('Health', 'Santé', 'صحة'),
        _ => _t('Other', 'Autre', 'أخرى'),
      };
}

/// Legacy compatibility shim for `lib/core/l10n.dart`'s `tr(context, key)`.
class AppStrings {
  AppStrings._();

  static String tr(String locale, String key) {
    final s = MizaStrings(locale);
    return switch (key) {
      'app_name' => s.appName,
      'cancel' => s.cancel,
      'save' => s.save,
      'delete' => s.delete,
      'edit' => s.edit,
      'done' => s.done,
      'clear' => s.clear,
      'back' => s.back,
      'all' => s.all,
      'today' => s.today,
      'yesterday' => s.yesterday,
      'home' => s.navHome,
      'expenses' => s.navExpenses,
      'stats' => s.navStats,
      'profile' => s.navProfile,
      'sign_in' => s.signIn,
      'create_account' => s.createAccount,
      'full_name' => s.fullName,
      'username' => s.username,
      'email' => s.email,
      'password' => s.password,
      'confirm_password' => s.confirmPassword,
      'get_started' => s.getStarted,
      'monthly_limit' => s.monthlyLimit,
      'remaining' => s.remaining,
      'safe_today' => s.safeToday,
      'active_goals' => s.activeGoals,
      'add_expense' => s.addExpense,
      'amount' => s.amount,
      'category' => s.category,
      'date' => s.date,
      'payment' => s.payment,
      'save_expense' => s.saveExpense,
      'scan_receipt' => s.scanReceipt,
      'search_expenses' => s.searchExpenses,
      'no_expenses' => s.noExpenses,
      'budgets_goals' => s.budgetsAndGoals,
      'create_goal' => s.createGoal,
      'archived_goals' => s.archivedGoals,
      'notifications' => s.notifications,
      'currency' => s.currency,
      'language' => s.language,
      'appearance' => s.appearance,
      'light_mode' => s.lightMode,
      'dark_mode' => s.darkMode,
      'budget_alerts' => s.budgetAlerts,
      'export_csv' => s.exportCsv,
      'sign_out' => s.signOut,
      'food' ||
      'transport' ||
      'studies' ||
      'housing' ||
      'leisure' ||
      'health' ||
      'other' =>
        s.categoryName(key),
      _ => key,
    };
  }
}