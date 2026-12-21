import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/gamification_provider.dart';
import '../providers/settings_provider.dart';
import '../services/csv_export_service.dart';
import '../services/miza_cloud_service.dart';

class SettingsProfileScreen extends StatefulWidget {
  const SettingsProfileScreen({super.key});

  @override
  State<SettingsProfileScreen> createState() => _SettingsProfileScreenState();
}

class _SettingsProfileScreenState extends State<SettingsProfileScreen> {
  bool _exporting = false;
  bool _syncing = false;
  CloudSyncResult? _lastSyncResult;

  String _themeLabel(ThemeMode mode, MizaStrings s) => switch (mode) {
        ThemeMode.dark => s.darkMode,
        ThemeMode.light => s.lightMode,
        ThemeMode.system => s.isFr
            ? 'Auto'
            : s.isAr
                ? 'تلقائي'
                : 'Auto',
      };

  ThemeMode _nextTheme(ThemeMode mode) => switch (mode) {
        ThemeMode.light => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.system,
        ThemeMode.system => ThemeMode.light,
      };

  String _langLabel(String code) => switch (code) {
        'fr' => 'Français',
        'ar' => 'العربية',
        _ => 'English',
      };

  String _nextLang(String code) => switch (code) {
        'en' => 'fr',
        'fr' => 'ar',
        _ => 'en',
      };

  Future<void> _pickPhoto(SettingsProvider settings, MizaStrings s) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        await settings.setProfilePhoto(picked.path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isFr
                ? "Impossible d'ouvrir la galerie."
                : s.isAr
                    ? 'تعذّر فتح المعرض.'
                    : 'Could not open image gallery.',
          ),
        ),
      );
    }
  }

  Future<void> _exportCsv(
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    if (_exporting) return;
    final expenses = context.read<ExpenseProvider>().expenses;
    if (expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isFr
                ? 'Aucune dépense à exporter.'
                : s.isAr
                    ? 'لا توجد مصاريف للتصدير.'
                    : 'No expenses to export yet.',
          ),
        ),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      await CsvExportService.exportExpenses(
        expenses: expenses,
        settings: settings,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isFr
                ? "Échec de l'export CSV."
                : s.isAr
                    ? 'فشل تصدير ملف CSV.'
                    : 'Could not export CSV file.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<CloudSyncResult> _runCloudSync() async {
    final expenses = context.read<ExpenseProvider>().expenses;
    final budget = context.read<BudgetProvider>();
    return MizaCloudService.syncAllToCloud(
      expenses: expenses,
      monthlyLimitMad: budget.monthlyLimit,
      categoryCapsMad: budget.categoryCaps,
      goals: budget.goals,
    );
  }

  Future<void> _showSyncStatusSheet(
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = dark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final outline = dark ? MizaColors.darkOutline : MizaColors.lightOutline;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final signedIn = MizaCloudService.isSignedIn;
          final cloudEmail = MizaCloudService.currentUser?.email;

          Future<void> handleSyncNow() async {
            if (_syncing) return;
            setState(() => _syncing = true);
            setSheetState(() {});

            final result = await _runCloudSync();

            if (!mounted) return;
            setState(() {
              _syncing = false;
              _lastSyncResult = result;
            });
            if (ctx.mounted) {
              setSheetState(() {});
            }
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: elevated,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          signedIn
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_off_rounded,
                          size: 20,
                          color: MizaColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.isFr
                                  ? 'Synchronisation & Sauvegarde'
                                  : s.isAr
                                      ? 'المزامنة والنسخ الاحتياطي'
                                      : 'Sync & Backup',
                              style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.w800,
                                fontSize: 17.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              signedIn
                                  ? (cloudEmail ?? 'Supabase Cloud')
                                  : (s.isFr
                                      ? 'Compte local uniquement'
                                      : s.isAr
                                          ? 'حساب محلي فقط'
                                          : 'Local account only'),
                              style: TextStyle(
                                color: signedIn ? MizaColors.primary : muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    signedIn
                        ? (s.isFr
                            ? 'Synchronisez vos dépenses, plafonds et objectifs vers votre cloud Supabase sécurisé.'
                            : s.isAr
                                ? 'قم بمزامنة مصاريفك وسقوف الفئات وأهداف الادخار مع سحابة Supabase الآمنة.'
                                : 'Sync your local expenses, category caps, and savings goals to your private Supabase cloud.')
                        : (s.isFr
                            ? 'Vos données sont enregistrées sur ce téléphone. Connectez-vous avec un compte cloud pour activer la synchronisation Supabase.'
                            : s.isAr
                                ? 'بياناتك محفوظة على هذا الهاتف. سجّل الدخول بحساب سحابي لتفعيل المزامنة عبر Supabase.'
                                : 'Your data is saved locally on this phone. Sign in with a cloud account to enable Supabase sync.'),
                    style: TextStyle(color: muted, fontSize: 13, height: 1.45),
                  ),
                  if (_lastSyncResult != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: (_lastSyncResult!.ok
                                ? MizaColors.primary
                                : MizaColors.error)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_lastSyncResult!.ok
                                  ? MizaColors.primary
                                  : MizaColors.error)
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _lastSyncResult!.ok
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 17,
                            color: _lastSyncResult!.ok
                                ? MizaColors.primary
                                : MizaColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _lastSyncResult!.message,
                              style: TextStyle(
                                color: text,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MizaColors.primary,
                        foregroundColor: MizaColors.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _syncing ? null : handleSyncNow,
                      icon: _syncing
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: MizaColors.onPrimary,
                              ),
                            )
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(
                        _syncing
                            ? (s.isFr
                                ? 'Synchronisation...'
                                : s.isAr
                                    ? 'جارٍ المزامنة...'
                                    : 'Syncing...')
                            : (s.isFr
                                ? 'Synchroniser maintenant'
                                : s.isAr
                                    ? 'مزامنة الآن'
                                    : 'Sync Now'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: text,
                        side: BorderSide(color: outline),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _exportCsv(settings, s);
                      },
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(
                        s.isFr
                            ? 'Sauvegarder en CSV'
                            : s.isAr
                                ? 'حفظ نسخة CSV'
                                : 'Export CSV Backup',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCurrencyPicker(
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final options = [
      ('MAD', 'Moroccan Dirham', '1 MAD = 1 MAD'),
      ('USD', 'US Dollar (\$)', '1 USD ≈ 10.0 MAD'),
      ('EUR', 'Euro (€)', '1 EUR ≈ 10.8 MAD'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.isFr
                    ? 'Devise affichée'
                    : s.isAr
                        ? 'العملة المعروضة'
                        : 'Display Currency',
                style: TextStyle(
                  color: text,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.isFr
                    ? 'Stocké en MAD — tous les montants sont convertis automatiquement.'
                    : s.isAr
                        ? 'محفوظ بالدرهم — يتم تحويل جميع المبالغ تلقائيًا.'
                        : 'Stored safely in MAD — all amounts convert automatically.',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              for (final opt in options) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(
                    '${opt.$1} · ${opt.$2}',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    opt.$3,
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  trailing: settings.currency == opt.$1
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: MizaColors.primary,
                        )
                      : null,
                  onTap: () async {
                    await settings.setCurrency(opt.$1);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editLimit(
    BudgetProvider budget,
    SettingsProvider settings,
    MizaStrings s,
  ) async {
    final currentConverted = settings.convertFromMad(budget.monthlyLimit);
    final expenseProvider = context.read<ExpenseProvider>();
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _EditLimitDialog(
        initial: currentConverted,
        currencyLabel: settings.currencySymbol,
        title: '${s.monthlyLimit} (${settings.currencySymbol})',
        cancelLabel: s.cancel,
        saveLabel: s.save,
      ),
    );
    if (result != null && result > 0) {
      final newLimitMad = settings.convertToMad(result);
      final expenses = expenseProvider.expenses;
      final spentMad = budget.spentThisMonth(expenses);
      if (newLimitMad + 0.01 < spentMad) {
        if (mounted) {
          final minFormatted = settings.formatFromMad(spentMad, decimals: 2);
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  s.isFr
                      ? 'Impossible : vous avez d\u00e9j\u00e0 d\u00e9pens\u00e9 $minFormatted ce mois-ci.'
                      : s.isAr
                          ? '\u0644\u0627 \u064a\u0645\u0643\u0646 \u062a\u0642\u0644\u064a\u0644 \u0627\u0644\u0645\u064a\u0632\u0627\u0646\u064a\u0629 \u0639\u0646 \u0627\u0644\u0645\u0635\u0631\u0648\u0641 \u0627\u0644\u062d\u0627\u0644\u064a ($minFormatted).'
                          : 'Budget cannot be lower than already spent ($minFormatted).',
                ),
              ),
            );
        }
        return;
      }
      await budget.setMonthlyLimit(newLimitMad, minAllowedMad: spentMad);
    }
  }

  Future<void> _confirmSignOut(MizaStrings s) async {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = dark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final outline = dark ? MizaColors.darkOutline : MizaColors.lightOutline;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: s.signOut,
      barrierColor: Colors.black.withValues(alpha: 0.56),
      pageBuilder: (ctx, _, __) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Center(
          child: Container(
            width: 318,
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: outline),
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: elevated,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: text,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.signOutTitle,
                          style: TextStyle(
                            color: text,
                            fontWeight: FontWeight.w800,
                            fontSize: 17.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.signOutBody,
                    style: TextStyle(
                      color: muted,
                      fontSize: 13.2,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: elevated,
                            foregroundColor: text,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(
                            s.cancel,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: MizaColors.primary,
                            foregroundColor: MizaColors.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(
                            s.signOut,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final settings = context.read<SettingsProvider>();
    final budget = context.read<BudgetProvider>();
    final gamification = context.read<GamificationProvider>();
    final expenses = context.read<ExpenseProvider>();

    await MizaCloudService.signOut();
    await settings.logout();
    budget.clear();
    gamification.clear();
    expenses.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final card = scheme.surface;
    final elevated = theme.inputDecorationTheme.fillColor ??
        (dark ? MizaColors.darkElevated : MizaColors.lightElevated);
    final outline = scheme.outline;
    final text = scheme.onSurface;
    final muted = theme.textTheme.bodySmall?.color ??
        (dark ? MizaColors.darkMuted : MizaColors.lightMuted);

    final settings = context.watch<SettingsProvider>();
    final budget = context.watch<BudgetProvider>();
    final s = MizaStrings.of(context);
    final hasCustomPhoto = settings.hasProfilePhoto;
    final alertsOn = settings.budgetAlertsEnabled;
    final cloudSignedIn = MizaCloudService.isSignedIn;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
          children: [
            // ---- Header ----
            Row(
              children: [
                Text(
                  s.navProfile,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Spacer(),
                Material(
                  color: card,
                  shape: StadiumBorder(side: BorderSide(color: outline)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => _confirmSignOut(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Text(
                        s.signOut,
                        style: TextStyle(
                          color: text,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ---- Identity & Photo Options Card ----
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: outline),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: elevated,
                          shape: BoxShape.circle,
                          image: hasCustomPhoto
                              ? DecorationImage(
                                  image: FileImage(
                                    File(settings.profilePhotoPath!),
                                  ),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: hasCustomPhoto
                            ? null
                            : Icon(Icons.person_rounded, size: 28, color: muted),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              settings.displayName.isEmpty
                                  ? 'Miza User'
                                  : settings.displayName,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              settings.currentUserEmail != null &&
                                      settings.currentUserEmail!.isNotEmpty
                                  ? '${settings.currentUserEmail} • Personal'
                                  : '@${settings.currentUsername} • Personal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _PhotoOptionPill(
                          icon: Icons.person_outline_rounded,
                          label: s.defaultFace,
                          active: !hasCustomPhoto,
                          dark: dark,
                          elevated: elevated,
                          text: text,
                          onTap: () => settings.setProfilePhoto(null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PhotoOptionPill(
                          icon: Icons.upload_rounded,
                          label: s.uploadImage,
                          active: hasCustomPhoto,
                          dark: dark,
                          elevated: elevated,
                          text: text,
                          onTap: () => _pickPhoto(settings, s),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ---- 2x2 Preferences Grid ----
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.55,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _PrefTile(
                  icon: Icons.payments_outlined,
                  label: s.currency,
                  value: settings.currencyLabel,
                  card: card,
                  outline: outline,
                  text: text,
                  muted: muted,
                  onTap: () => _showCurrencyPicker(settings, s),
                ),
                _PrefTile(
                  icon: Icons.translate_rounded,
                  label: s.language,
                  value: _langLabel(settings.locale),
                  card: card,
                  outline: outline,
                  text: text,
                  muted: muted,
                  onTap: () => settings.setLocale(_nextLang(settings.locale)),
                ),
                _PrefTile(
                  icon: dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  label: s.appearance,
                  value: _themeLabel(settings.themeMode, s),
                  card: card,
                  outline: outline,
                  text: text,
                  muted: muted,
                  onTap: () =>
                      settings.setThemeMode(_nextTheme(settings.themeMode)),
                ),
                _PrefTile(
                  icon: Icons.shield_outlined,
                  label: s.monthlyLimit,
                  value: settings.formatFromMad(budget.monthlyLimit),
                  card: card,
                  outline: outline,
                  text: text,
                  muted: muted,
                  onTap: () => _editLimit(budget, settings, s),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ---- 3-Row Data Card (Alerts / Sync & Backup / Export CSV) ----
            Material(
              color: card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: outline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        alertsOn
                            ? Icons.notifications_none_rounded
                            : Icons.notifications_off_outlined,
                        size: 20,
                        color: text,
                      ),
                      title: Text(
                        s.budgetAlerts,
                        style: TextStyle(
                          color: text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: Text(
                        alertsOn
                            ? (s.isFr
                                ? 'Activé'
                                : s.isAr
                                    ? 'مفعّل'
                                    : 'On')
                            : (s.isFr
                                ? 'Désactivé'
                                : s.isAr
                                    ? 'متوقف'
                                    : 'Off'),
                        style: TextStyle(
                          color: alertsOn ? MizaColors.primary : muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      onTap: () => settings.setBudgetAlertsEnabled(!alertsOn),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        cloudSignedIn
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        size: 20,
                        color: text,
                      ),
                      title: Text(
                        s.isFr
                            ? 'Synchro & Sauvegarde'
                            : s.isAr
                                ? 'المزامنة والنسخ الاحتياطي'
                                : 'Sync & Backup',
                        style: TextStyle(
                          color: text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: muted,
                      ),
                      onTap: () => _showSyncStatusSheet(settings, s),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        Icons.download_rounded,
                        size: 20,
                        color: text,
                      ),
                      title: Text(
                        s.exportCsv,
                        style: TextStyle(
                          color: text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: _exporting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              '.csv',
                              style: TextStyle(
                                color: muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                      onTap: () => _exportCsv(settings, s),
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

class _PhotoOptionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool dark;
  final Color elevated;
  final Color text;
  final VoidCallback onTap;

  const _PhotoOptionPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.dark,
    required this.elevated,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? (dark ? Colors.white : MizaColors.dockBg) : elevated;
    final fg = active ? (dark ? MizaColors.lightText : Colors.white) : text;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrefTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color card;
  final Color outline;
  final Color text;
  final Color muted;
  final VoidCallback onTap;

  const _PrefTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.card,
    required this.outline,
    required this.text,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) =>
                      FadeTransition(opacity: anim, child: child),
                  child: Icon(
                    icon,
                    key: ValueKey(icon.codePoint),
                    size: 19,
                    color: text,
                  ),
                ),
                const Spacer(),
                Text(label, style: TextStyle(color: muted, fontSize: 11.5)),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
                  child: Text(
                    value,
                    key: ValueKey(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _EditLimitDialog extends StatefulWidget {
  final double initial;
  final String currencyLabel;
  final String title;
  final String cancelLabel;
  final String saveLabel;

  const _EditLimitDialog({
    required this.initial,
    required this.currencyLabel,
    required this.title,
    required this.cancelLabel,
    required this.saveLabel,
  });

  @override
  State<_EditLimitDialog> createState() => _EditLimitDialogState();
}

class _EditLimitDialogState extends State<_EditLimitDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initial.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: widget.currencyLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(widget.cancelLabel),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(
                _controller.text.trim().replaceAll(',', '.'),
              );
              if (val == null || val <= 0) return;
              Navigator.pop(context, val);
            },
            child: Text(widget.saveLabel),
          ),
        ],
      );
}