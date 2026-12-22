import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/gamification_provider.dart';
import '../providers/settings_provider.dart';
import '../repositories/local_auth_repository.dart';
import '../services/miza_cloud_service.dart';
import '../core/utils/error_mapper.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  static const int _minNameLen = 2;
  static const int _maxNameLen = 60;
  static const int _minUsernameLen = 3;
  static const int _maxUsernameLen = 24;
  static const int _maxEmailLen = 254;
  static const int _minPasswordLen = 6;
  static const int _maxPasswordLen = 72;

  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9._-]+$');
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  bool _isSignUp = true;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  bool _slowNetwork = false;

  String? _bannerError;
  String? _nameError;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  Timer? _slowTimer;
  late final AnimationController _shakeController;

  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  final _nameFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _shakeController.dispose();
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _nameFocus.dispose();
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _triggerShake({FocusNode? focusTarget}) {
    try {
      _shakeController.forward(from: 0);
    } catch (_) {
      // Keep validation usable if the animation controller cannot start.
    }
    if (focusTarget != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          try {
            focusTarget.requestFocus();
          } catch (_) {}
        }
      });
    }
  }

  void _clearFieldErrors() {
    _bannerError = null;
    _nameError = null;
    _usernameError = null;
    _emailError = null;
    _passwordError = null;
    _confirmError = null;
  }

  void _switchAuthMode(bool signUpMode) {
    if (_isSignUp == signUpMode || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSignUp = signUpMode;
      _slowNetwork = false;
      _obscurePassword = true;
      _obscureConfirm = true;
      _clearFieldErrors();
      _fullNameController.clear();
      _usernameController.clear();
      _emailController.clear();
      _passwordController.clear();
      _confirmController.clear();
    });
  }

  String _friendlyError(Object e, MizaStrings s) {
    if (e is TimeoutException) {
      return s.isFr
          ? 'Connexion lente ou expirée. Vérifiez votre Wi-Fi et réessayez.'
          : s.isAr
              ? 'الاتصال بطيء أو انتهت المهلة. تحقق من الإنترنت ثم حاول مرة أخرى.'
              : 'Connection timed out. Please check your internet and try again.';
    }
    if (e is SocketException) {
      return s.isFr
          ? 'Pas de connexion Internet. Activez le Wi-Fi et réessayez.'
          : s.isAr
              ? 'لا يوجد اتصال بالإنترنت. فعّل الشبكة وحاول مرة أخرى.'
              : 'No internet connection. Connect to Wi-Fi and try again.';
    }

    final raw = e.toString();
    final lower = raw.toLowerCase();

    if (lower.contains('already registered') ||
        lower.contains('already exists') ||
        lower.contains('user_already_exists')) {
      return s.isFr
          ? 'Cet e-mail est déjà utilisé. Essayez de vous connecter.'
          : s.isAr
              ? 'هذا البريد الإلكتروني مسجل بالفعل. جرّب تسجيل الدخول.'
              : 'This email is already registered. Try signing in instead.';
    }
    if (lower.contains('invalid login credentials')) {
      return s.isFr
          ? 'E-mail ou mot de passe incorrect.'
          : s.isAr
              ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
              : 'Incorrect email or password.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return s.isFr
          ? 'Trop de tentatives. Patientez un instant avant de réessayayer.'
          : s.isAr
              ? 'محاولات كثيرة جدًا. انتظر قليلًا ثم حاول مرة أخرى.'
              : 'Too many attempts. Please wait a moment and try again.';
    }
    if (lower.contains('clientexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('network is unreachable')) {
      return s.isFr
          ? 'Serveur inaccessible. Vérifiez votre connexion Internet.'
          : s.isAr
              ? 'تعذر الوصول إلى الخادم. تحقق من اتصال الإنترنت.'
              : 'Could not reach the server. Check your internet connection.';
    }

    final match = RegExp(r'message:\s*([^,\)]+)').firstMatch(raw);
    if (match != null) {
      return match.group(1)!.trim();
    }
    return raw.replaceFirst('Exception: ', '').trim();
  }

  bool _validateForm(MizaStrings s) {
    final fullName =
        _fullNameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    String? nameErr;
    String? userErr;
    String? emailErr;
    String? passErr;
    String? confirmErr;
    FocusNode? firstInvalidFocus;

    if (_isSignUp) {
      if (fullName.isEmpty) {
        nameErr = s.isFr
            ? 'Veuillez entrer votre nom complet.'
            : s.isAr
                ? 'يرجى إدخال الاسم الكامل.'
                : 'Please enter your full name.';
        firstInvalidFocus ??= _nameFocus;
      } else if (fullName.length < _minNameLen ||
          fullName.length > _maxNameLen ||
          fullName.contains('<') ||
          fullName.contains('>')) {
        nameErr = s.isFr
            ? 'Nom invalide (2 à 60 caractères).'
            : s.isAr
                ? 'الاسم غير صالح (2 إلى 60 حرفًا).'
                : 'Enter a valid full name (2–60 characters).';
        firstInvalidFocus ??= _nameFocus;
      }

      if (username.isEmpty) {
        userErr = s.isFr
            ? 'Veuillez choisir un nom d’utilisateur.'
            : s.isAr
                ? 'يرجى اختيار اسم مستخدم.'
                : 'Please choose a username.';
        firstInvalidFocus ??= _usernameFocus;
      } else if (username.length < _minUsernameLen ||
          username.length > _maxUsernameLen ||
          !_usernameRegex.hasMatch(username)) {
        userErr = s.isFr
            ? '3–24 caractères (lettres, chiffres, . _ -).'
            : s.isAr
                ? '3 إلى 24 حرفًا (أحرف، أرقام، . _ -).'
                : '3–24 chars (letters, numbers, dots, _ or -).';
        firstInvalidFocus ??= _usernameFocus;
      }

      if (email.isEmpty) {
        emailErr = s.isFr
            ? 'Veuillez entrer votre adresse e-mail.'
            : s.isAr
                ? 'يرجى إدخال البريد الإلكتروني.'
                : 'Please enter your email address.';
        firstInvalidFocus ??= _emailFocus;
      } else if (email.length > _maxEmailLen || !_emailRegex.hasMatch(email)) {
        emailErr = s.isFr
            ? 'Adresse e-mail invalide (ex: nom@gmail.com).'
            : s.isAr
                ? 'بريد إلكتروني غير صالح (مثال: name@gmail.com).'
                : 'Enter a valid email (e.g. name@gmail.com).';
        firstInvalidFocus ??= _emailFocus;
      }

      if (password.isEmpty) {
        passErr = s.isFr
            ? 'Veuillez entrer un mot de passe.'
            : s.isAr
                ? 'يرجى إدخال كلمة المرور.'
                : 'Please enter a password.';
        firstInvalidFocus ??= _passwordFocus;
      } else if (password.trim().isEmpty ||
          password.length < _minPasswordLen ||
          password.length > _maxPasswordLen) {
        passErr = s.isFr
            ? 'Le mot de passe doit contenir 6 à 72 caractères.'
            : s.isAr
                ? 'يجب أن تتكون كلمة المرور من 6 إلى 72 حرفًا.'
                : 'Password must be 6–72 characters.';
        firstInvalidFocus ??= _passwordFocus;
      }

      if (confirm.isEmpty) {
        confirmErr = s.isFr
            ? 'Veuillez confirmer votre mot de passe.'
            : s.isAr
                ? 'يرجى تأكيد كلمة المرور.'
                : 'Please confirm your password.';
        firstInvalidFocus ??= _confirmFocus;
      } else if (password != confirm) {
        confirmErr = s.isFr
            ? 'Les mots de passe ne correspondent pas.'
            : s.isAr
                ? 'كلمتا المرور غير متطابقتين.'
                : 'Passwords do not match.';
        firstInvalidFocus ??= _confirmFocus;
      }
    } else {
      if (email.isEmpty) {
        emailErr = s.isFr
            ? 'Veuillez entrer votre e-mail.'
            : s.isAr
                ? 'يرجى إدخال البريد الإلكتروني.'
                : 'Please enter your email address.';
        firstInvalidFocus ??= _emailFocus;
      } else if (email.length > _maxEmailLen ||
          (email.contains('@') && !_emailRegex.hasMatch(email))) {
        emailErr = s.isFr
            ? 'Adresse e-mail invalide.'
            : s.isAr
                ? 'بريد إلكتروني غير صالح.'
                : 'Enter a valid email address.';
        firstInvalidFocus ??= _emailFocus;
      }

      if (password.isEmpty) {
        passErr = s.isFr
            ? 'Veuillez entrer votre mot de passe.'
            : s.isAr
                ? 'يرجى إدخال كلمة المرور.'
                : 'Please enter your password.';
        firstInvalidFocus ??= _passwordFocus;
      } else if (password.length > _maxPasswordLen) {
        passErr = s.isFr
            ? 'Mot de passe trop long (max 72 caractères).'
            : s.isAr
                ? 'كلمة المرور طويلة جدًا (الحد الأقصى 72 حرفًا).'
                : 'Password too long (max 72 characters).';
        firstInvalidFocus ??= _passwordFocus;
      }
    }

    final hasError = nameErr != null ||
        userErr != null ||
        emailErr != null ||
        passErr != null ||
        confirmErr != null;

    setState(() {
      _bannerError = hasError
          ? (s.isFr
              ? 'Veuillez corriger les champs indiqués.'
              : s.isAr
                  ? 'يرجى تصحيح الحقول الموضحة.'
                  : 'Please correct the highlighted fields.')
          : null;
      _nameError = nameErr;
      _usernameError = userErr;
      _emailError = emailErr;
      _passwordError = passErr;
      _confirmError = confirmErr;
    });

    if (hasError) {
      _triggerShake(focusTarget: firstInvalidFocus);
      return false;
    }
    return true;
  }

  Future<void> _syncCloudInBackground({
    required BudgetProvider budget,
    required ExpenseProvider expenses,
  }) async {
    try {
      final snapshot = await MizaCloudService.fetchCloudSnapshot()
          .timeout(const Duration(seconds: 12));
      if (snapshot != null) {
        await budget.applyCloudSnapshot(snapshot);
        await expenses.applyCloudExpenses(snapshot.expenses);
      }
      await MizaCloudService.syncAllToCloud(
        expenses: expenses.expenses,
        monthlyLimitMad: budget.monthlyLimit,
        categoryCapsMad: budget.categoryCaps,
        goals: budget.goals,
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Background sync failure should never block authentication UX.
    }
  }

  Future<void> _submit() async {
    try {
      if (_loading) return;
      final s = MizaStrings.of(context, listen: false);

      if (!_validateForm(s)) {
        return;
      }

      FocusScope.of(context).unfocus();
      _slowTimer?.cancel();
      setState(() {
        _loading = true;
        _slowNetwork = false;
        _bannerError = null;
      });

      _slowTimer = Timer(const Duration(seconds: 4), () {
        if (mounted && _loading) {
          setState(() => _slowNetwork = true);
        }
      });

      final auth = LocalAuthRepository.instance;
      final fullName =
          _fullNameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final username = _usernameController.text.trim();
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;
      final confirm = _confirmController.text;

      LocalUser user;

      if (_isSignUp) {
        if (MizaCloudService.isReady) {
          try {
            final res = await MizaCloudService.signUp(
              email: email,
              password: password,
              displayName: fullName,
              username: username,
            ).timeout(const Duration(seconds: 15));

            final cloudUser = res.user;
            if (cloudUser == null || res.session == null) {
              throw const AuthException(
                'Account created. Please check your email to confirm, then sign in.',
              );
            }
            user = await auth.upsertCloudUser(
              id: cloudUser.id,
              fullName: fullName,
              username: username,
              email: email,
              password: password,
            );
          } on SocketException {
            user = await auth.register(
              fullName: fullName,
              username: username,
              email: email,
              password: password,
              confirmPassword: confirm,
            );
          } on TimeoutException {
            user = await auth.register(
              fullName: fullName,
              username: username,
              email: email,
              password: password,
              confirmPassword: confirm,
            );
          } on AuthRetryableFetchException {
            user = await auth.register(
              fullName: fullName,
              username: username,
              email: email,
              password: password,
              confirmPassword: confirm,
            );
          }
        } else {
          user = await auth.register(
            fullName: fullName,
            username: username,
            email: email,
            password: password,
            confirmPassword: confirm,
          );
        }
      } else {
        if (MizaCloudService.isReady && email.contains('@')) {
          try {
            final res = await MizaCloudService.signIn(
              email: email,
              password: password,
            ).timeout(const Duration(seconds: 15));

            final cloudUser = res.user;
            if (cloudUser == null) {
              throw const AuthException(
                'Could not sign in. Check your credentials.',
              );
            }
            final metaName = (cloudUser.userMetadata?['display_name'] ?? '')
                .toString()
                .trim();
            final metaUsername =
                (cloudUser.userMetadata?['username'] ?? '').toString().trim();
            user = await auth.upsertCloudUser(
              id: cloudUser.id,
              fullName: metaName.isNotEmpty ? metaName : email.split('@').first,
              username: metaUsername.isNotEmpty
                  ? metaUsername
                  : email.split('@').first,
              email: email,
              password: password,
            );
          } on SocketException {
            user = await auth.login(username: email, password: password);
          } on TimeoutException {
            user = await auth.login(username: email, password: password);
          } on AuthRetryableFetchException {
            user = await auth.login(username: email, password: password);
          }
        } else {
          user = await auth.login(username: email, password: password);
        }
      }

      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final budget = context.read<BudgetProvider>();
      final expenses = context.read<ExpenseProvider>();
      final gamification = context.read<GamificationProvider>();

      await Future.wait([
        budget.loadForUser(user.id),
        expenses.loadForUser(user.id),
        gamification.loadForUser(user.id),
      ]);
      await settings.setActiveUser(user);

      unawaited(
        _syncCloudInBackground(budget: budget, expenses: expenses),
      );
    } catch (e, stackTrace) {
      debugPrint('Unexpected auth exception: $e');
      debugPrintStack(stackTrace: stackTrace, label: 'Auth submit');
      if (!mounted) return;
      final lang = Localizations.localeOf(context).languageCode;
      setState(() {
        _bannerError = ErrorMapper.toUserMessage(e, lang: lang);
      });
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() {
          _loading = false;
          _slowNetwork = false;
        });
      }
    }
  }

  Future<void> _openForgotPasswordSheet() async {
    final s = MizaStrings.of(context, listen: false);
    final settings = context.read<SettingsProvider>();
    final budget = context.read<BudgetProvider>();
    final expenses = context.read<ExpenseProvider>();
    final gamification = context.read<GamificationProvider>();

    final emailCtrl = TextEditingController(text: _emailController.text.trim());
    final codeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool codeSent = false;
    bool busy = false;
    String? sheetError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? MizaColors.darkCard
          : MizaColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final dark = Theme.of(ctx).brightness == Brightness.dark;
            final text = dark ? MizaColors.darkText : MizaColors.lightText;
            final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;
            final elevated =
                dark ? MizaColors.darkElevated : MizaColors.lightElevated;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Reset Password',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    codeSent
                        ? 'Enter the 6-digit code sent to your email and choose a new password.'
                        : 'Enter your account email to receive a 6-digit recovery code.',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  _AuthField(
                    controller: emailCtrl,
                    hint: 'student@example.com',
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    maxLength: _maxEmailLen,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(RegExp(r'\s')),
                    ],
                    elevated: elevated,
                    text: text,
                    muted: muted,
                  ),
                  if (codeSent) ...[
                    const SizedBox(height: 12),
                    _AuthField(
                      controller: codeCtrl,
                      hint: '6-digit code',
                      icon: Icons.pin_outlined,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      elevated: elevated,
                      text: text,
                      muted: muted,
                    ),
                    const SizedBox(height: 12),
                    _AuthField(
                      controller: newPassCtrl,
                      hint: 'New password (6–72 characters)',
                      icon: Icons.lock_reset_rounded,
                      obscure: true,
                      maxLength: _maxPasswordLen,
                      elevated: elevated,
                      text: text,
                      muted: muted,
                    ),
                  ],
                  if (sheetError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      sheetError!,
                      style: const TextStyle(
                        color: MizaColors.error,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: MizaColors.primary,
                      foregroundColor: MizaColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            final mail = emailCtrl.text.trim().toLowerCase();
                            if (!_emailRegex.hasMatch(mail)) {
                              setSheetState(
                                () =>
                                    sheetError = 'Enter a valid email address.',
                              );
                              return;
                            }
                            setSheetState(() {
                              busy = true;
                              sheetError = null;
                            });
                            try {
                              if (!codeSent) {
                                await MizaCloudService.sendPasswordResetOtp(
                                        mail)
                                    .timeout(const Duration(seconds: 15));
                                setSheetState(() {
                                  codeSent = true;
                                  busy = false;
                                });
                              } else {
                                final code = codeCtrl.text.trim();
                                final newPass = newPassCtrl.text;
                                if (code.length < 6) {
                                  throw const AuthException(
                                    'Enter the 6-digit code from your email.',
                                  );
                                }
                                if (newPass.length < _minPasswordLen ||
                                    newPass.length > _maxPasswordLen) {
                                  throw const AuthException(
                                    'New password must be 6 to 72 characters.',
                                  );
                                }
                                final cloudUser = await MizaCloudService
                                    .verifyRecoveryAndSetPassword(
                                  email: mail,
                                  otpCode: code,
                                  newPassword: newPass,
                                ).timeout(const Duration(seconds: 15));
                                if (cloudUser != null) {
                                  final metaName = (cloudUser
                                              .userMetadata?['display_name'] ??
                                          '')
                                      .toString()
                                      .trim();
                                  final metaUsername =
                                      (cloudUser.userMetadata?['username'] ??
                                              '')
                                          .toString()
                                          .trim();
                                  final localUser = await LocalAuthRepository
                                      .instance
                                      .upsertCloudUser(
                                    id: cloudUser.id,
                                    fullName: metaName.isNotEmpty
                                        ? metaName
                                        : mail.split('@').first,
                                    username: metaUsername.isNotEmpty
                                        ? metaUsername
                                        : mail.split('@').first,
                                    email: mail,
                                    password: newPass,
                                  );
                                  await Future.wait([
                                    budget.loadForUser(localUser.id),
                                    expenses.loadForUser(localUser.id),
                                    gamification.loadForUser(localUser.id),
                                  ]);
                                  await settings.setActiveUser(localUser);
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              }
                            } catch (e) {
                              setSheetState(() {
                                sheetError = _friendlyError(e, s);
                                busy = false;
                              });
                            }
                          },
                    child: Text(
                      busy
                          ? 'Please wait...'
                          : (codeSent
                              ? 'Update Password & Sign In'
                              : 'Send Code'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
    final s = MizaStrings.of(context);

    final waitingLabel = _isSignUp
        ? (s.isFr
            ? 'Création du compte... Veuillez patienter'
            : s.isAr
                ? 'جارٍ إنشاء الحساب... يرجى الانتظار'
                : 'Creating account... Please wait')
        : (s.isFr
            ? 'Connexion... Veuillez patienter'
            : s.isAr
                ? 'جارٍ تسجيل الدخول... يرجى الانتظار'
                : 'Signing in... Please wait');

    final slowNetworkLabel = s.isFr
        ? 'Connexion au serveur en cours... Veuillez patienter ou vérifier votre Internet.'
        : s.isAr
            ? 'جارٍ الاتصال بالخادم... يرجى الانتظار أو التحقق من الإنترنت.'
            : 'Connecting to server... Please wait or check your internet.';

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                    decoration: BoxDecoration(
                      color: MizaColors.primary,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: MizaColors.dockBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.asset(
                                  dark
                                      ? 'assets/logo/miza_ai_logo_dark.jpeg'
                                      : 'assets/logo/miza_ai_logo_light.jpeg',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const Spacer(),
                            const Text(
                              'MIZA AI',
                              style: TextStyle(
                                color: MizaColors.onPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _isSignUp
                              ? s.createAccount
                              : (s.isFr
                                  ? 'Bon retour'
                                  : s.isAr
                                      ? 'مرحبًا بعودتك'
                                      : 'Welcome Back'),
                          style: const TextStyle(
                            color: MizaColors.onPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 28,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isSignUp
                              ? (s.isFr
                                  ? 'Créez votre compte cloud ${settings.currency} synchronisé sur tous vos appareils.'
                                  : s.isAr
                                      ? 'أنشئ حسابك السحابي بعملة ${settings.currency} للمزامنة عبر جميع أجهزتك.'
                                      : 'Create your ${settings.currency} cloud account synced across all your devices.')
                              : (s.isFr
                                  ? 'Connectez-vous pour retrouver votre portefeuille ${settings.currency}.'
                                  : s.isAr
                                      ? 'سجّل الدخول للوصول إلى محفظتك بعملة ${settings.currency} وأهدافك.'
                                      : 'Sign in to access your ${settings.currency} wallet and savings goals.'),
                          style: TextStyle(
                            color: MizaColors.onPrimary.withValues(alpha: 0.9),
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: _shakeController,
                    builder: (context, child) {
                      final progress = _shakeController.value;
                      final decay = 1.0 - progress;
                      final dx = math.sin(progress * math.pi * 6) * 9.0 * decay;
                      return Transform.translate(
                        offset: Offset(dx, 0),
                        child: child,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: outline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: elevated,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _ModeTab(
                                    label: s.signIn,
                                    active: !_isSignUp,
                                    dark: dark,
                                    text: text,
                                    muted: muted,
                                    onTap: () => _switchAuthMode(false),
                                  ),
                                ),
                                Expanded(
                                  child: _ModeTab(
                                    label: s.createAccount,
                                    active: _isSignUp,
                                    dark: dark,
                                    text: text,
                                    muted: muted,
                                    onTap: () => _switchAuthMode(true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_isSignUp) ...[
                            _FieldLabel(s.fullName, text),
                            const SizedBox(height: 6),
                            _AuthField(
                              controller: _fullNameController,
                              focusNode: _nameFocus,
                              hint: 'Ahmed Mansouri',
                              icon: Icons.person_outline_rounded,
                              errorText: _nameError,
                              maxLength: _maxNameLen,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) {
                                if (_nameError != null) {
                                  setState(() => _nameError = null);
                                }
                              },
                              inputFormatters: [
                                FilteringTextInputFormatter.deny(
                                  RegExp(r'[<>]'),
                                ),
                              ],
                              elevated: elevated,
                              text: text,
                              muted: muted,
                            ),
                            const SizedBox(height: 14),
                            _FieldLabel(s.username, text),
                            const SizedBox(height: 6),
                            _AuthField(
                              controller: _usernameController,
                              focusNode: _usernameFocus,
                              hint: 'ahmed12',
                              icon: Icons.alternate_email_rounded,
                              errorText: _usernameError,
                              maxLength: _maxUsernameLen,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) {
                                if (_usernameError != null) {
                                  setState(() => _usernameError = null);
                                }
                              },
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[a-zA-Z0-9._-]'),
                                ),
                              ],
                              elevated: elevated,
                              text: text,
                              muted: muted,
                            ),
                            const SizedBox(height: 14),
                          ],
                          _FieldLabel(
                            s.isFr
                                ? 'E-mail'
                                : s.isAr
                                    ? 'البريد الإلكتروني'
                                    : 'Email',
                            text,
                          ),
                          const SizedBox(height: 6),
                          _AuthField(
                            controller: _emailController,
                            focusNode: _emailFocus,
                            hint: 'student@example.com',
                            icon: Icons.mail_outline_rounded,
                            errorText: _emailError,
                            keyboardType: TextInputType.emailAddress,
                            maxLength: _maxEmailLen,
                            textInputAction: TextInputAction.next,
                            onChanged: (_) {
                              if (_emailError != null) {
                                setState(() => _emailError = null);
                              }
                            },
                            inputFormatters: [
                              FilteringTextInputFormatter.deny(RegExp(r'\s')),
                            ],
                            elevated: elevated,
                            text: text,
                            muted: muted,
                          ),
                          const SizedBox(height: 14),
                          _FieldLabel(s.password, text),
                          const SizedBox(height: 6),
                          _AuthField(
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            hint: '••••••••',
                            icon: Icons.vpn_key_outlined,
                            errorText: _passwordError,
                            obscure: _obscurePassword,
                            maxLength: _maxPasswordLen,
                            textInputAction: _isSignUp
                                ? TextInputAction.next
                                : TextInputAction.done,
                            onChanged: (_) {
                              if (_passwordError != null) {
                                setState(() => _passwordError = null);
                              }
                            },
                            elevated: elevated,
                            text: text,
                            muted: muted,
                            onSubmitted: _isSignUp ? null : (_) => _submit(),
                            suffix: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 19,
                                color: muted,
                              ),
                            ),
                          ),
                          if (!_isSignUp) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed:
                                    _loading ? null : _openForgotPasswordSheet,
                                child: const Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    color: MizaColors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (_isSignUp) ...[
                            const SizedBox(height: 6),
                            Text(
                              s.isFr
                                  ? '6–72 caractères'
                                  : s.isAr
                                      ? 'من 6 إلى 72 حرفًا'
                                      : '6–72 characters',
                              style: TextStyle(color: muted, fontSize: 11.5),
                            ),
                            const SizedBox(height: 12),
                            _FieldLabel(s.confirmPassword, text),
                            const SizedBox(height: 6),
                            _AuthField(
                              controller: _confirmController,
                              focusNode: _confirmFocus,
                              hint: '••••••••',
                              icon: Icons.lock_outline_rounded,
                              errorText: _confirmError,
                              obscure: _obscureConfirm,
                              maxLength: _maxPasswordLen,
                              textInputAction: TextInputAction.done,
                              onChanged: (_) {
                                if (_confirmError != null) {
                                  setState(() => _confirmError = null);
                                }
                              },
                              elevated: elevated,
                              text: text,
                              muted: muted,
                              onSubmitted: (_) => _submit(),
                              suffix: IconButton(
                                onPressed: () => setState(
                                  () => _obscureConfirm = !_obscureConfirm,
                                ),
                                icon: Icon(
                                  _obscureConfirm
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 19,
                                  color: muted,
                                ),
                              ),
                            ),
                          ],
                          if (_slowNetwork && _loading) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    MizaColors.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      MizaColors.primary.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.wifi_tethering_rounded,
                                    size: 18,
                                    color: MizaColors.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      slowNetworkLabel,
                                      style: TextStyle(
                                        color: text,
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_bannerError != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: MizaColors.error.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      MizaColors.error.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    size: 18,
                                    color: MizaColors.error,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _bannerError!,
                                      style: const TextStyle(
                                        color: MizaColors.error,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    dark ? Colors.white : MizaColors.dockBg,
                                foregroundColor:
                                    dark ? MizaColors.lightText : Colors.white,
                                disabledBackgroundColor: dark
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : MizaColors.dockBg.withValues(alpha: 0.85),
                                disabledForegroundColor:
                                    dark ? MizaColors.lightText : Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: dark
                                                ? MizaColors.lightText
                                                : Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          waitingLabel,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _isSignUp
                                              ? s.createAccount
                                              : s.signIn,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool active;
  final bool dark;
  final Color text;
  final Color muted;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.active,
    required this.dark,
    required this.text,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg =
        active ? (dark ? Colors.white : MizaColors.dockBg) : Colors.transparent;
    final fg = active ? (dark ? MizaColors.lightText : Colors.white) : muted;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final Color color;

  const _FieldLabel(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final IconData icon;
  final Color elevated;
  final Color text;
  final Color muted;
  final String? errorText;
  final bool obscure;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final ValueChanged<String>? onSubmitted;

  const _AuthField({
    required this.controller,
    this.focusNode,
    required this.hint,
    required this.icon,
    required this.elevated,
    required this.text,
    required this.muted,
    this.errorText,
    this.obscure = false,
    this.maxLength,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.suffix,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          focusNode: focusNode,
          obscureText: obscure,
          maxLength: maxLength,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: TextStyle(color: text, fontSize: 14),
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: TextStyle(color: muted.withValues(alpha: 0.75)),
            prefixIcon: Icon(
              icon,
              size: 19,
              color: hasError ? MizaColors.error : muted,
            ),
            suffixIcon: suffix,
            filled: true,
            fillColor: elevated,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: hasError
                  ? const BorderSide(color: MizaColors.error, width: 1.4)
                  : BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: hasError ? MizaColors.error : MizaColors.primary,
                width: 1.6,
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              errorText!,
              style: const TextStyle(
                color: MizaColors.error,
                fontSize: 11.8,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
