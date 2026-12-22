import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../../repositories/local_auth_repository.dart' as local;

class ErrorMapper {
  static String toUserMessage(Object error, {String lang = 'en'}) {
    // 1. Local validation / repository AuthException (already human-readable)
    if (error is local.AuthException) {
      return error.message;
    }

    // 2. Supabase Cloud AuthException (including AuthApiException 422, 400, 429)
    if (error is sb.AuthException) {
      final code = error.code?.toLowerCase() ?? '';
      final msg = error.message.toLowerCase();

      if (code == 'user_already_exists' || msg.contains('already registered')) {
        return _t(
          lang,
          en: 'An account with this email already exists. Please sign in instead.',
          fr: 'Un compte existe déjà avec cet e-mail. Veuillez vous connecter.',
          ar: 'يوجد حساب مسجل بهذا البريد الإلكتروني بالفعل. يرجى تسجيل الدخول.',
        );
      }
      if (code == 'invalid_credentials' || msg.contains('invalid login')) {
        return _t(
          lang,
          en: 'Incorrect email or password. Please try again.',
          fr: 'E-mail ou mot de passe incorrect. Veuillez réessayer.',
          ar: 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
        );
      }
      if (code == 'weak_password' || msg.contains('password')) {
        return _t(
          lang,
          en: 'Password must be at least 6 characters long.',
          fr: 'Le mot de passe doit contenir au moins 6 caractères.',
          ar: 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل.',
        );
      }
      if (code == 'email_not_confirmed') {
        return _t(
          lang,
          en: 'Please verify your email address before signing in.',
          fr: 'Veuillez confirmer votre adresse e-mail avant de vous connecter.',
          ar: 'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.',
        );
      }
      if (code == 'over_request_rate_limit' || error.statusCode == '429') {
        return _t(
          lang,
          en: 'Too many attempts. Please wait a moment and try again.',
          fr: 'Trop de tentatives. Veuillez patienter quelques instants.',
          ar: 'محاولات كثيرة جداً. يرجى الانتظار قليلاً والمحاولة مرة أخرى.',
        );
      }
    }

    // 3. PostgreSQL / RLS errors
    if (error is sb.PostgrestException) {
      if (error.code == '23505') {
        return _t(
          lang,
          en: 'This record already exists.',
          fr: 'Cet élément existe déjà.',
          ar: 'هذا السجل موجود بالفعل.',
        );
      }
      if (error.code == '42501') {
        return _t(
          lang,
          en: 'You do not have permission to perform this action.',
          fr: 'Vous n’avez pas l’autorisation d’effectuer cette action.',
          ar: 'ليس لديك صلاحية للقيام بهذا الإجراء.',
        );
      }
    }

    // 4. Edge Functions (nour-chat / scan-receipt)
    if (error is sb.FunctionException) {
      if (error.status == 429) {
        return _t(
          lang,
          en: 'AI service is busy right now. Please try again in a few seconds.',
          fr: 'Le service IA est temporairement surchargé. Réessayez dans quelques secondes.',
          ar: 'خدمة الذكاء الاصطناعي مشغولة حالياً. يرجى المحاولة بعد قليل.',
        );
      }
      return _t(
        lang,
        en: 'Unable to reach AI service. Your local data remains safe.',
        fr: 'Impossible de joindre le service IA. Vos données locales restent intactes.',
        ar: 'تعذر الاتصال بخدمة الذكاء الاصطناعي. بياناتك المحلية محفوظة.',
      );
    }

    // 5. Network / Offline errors
    if (error is SocketException || error is TimeoutException) {
      return _t(
        lang,
        en: 'No internet connection. Please check your network and try again.',
        fr: 'Aucune connexion Internet. Vérifiez votre réseau et réessayez.',
        ar: 'لا يوجد اتصال بالإنترنت. يرجى التحقق من الشبكة.',
      );
    }

    // 6. Safe generic fallback (never expose raw exception strings)
    return _t(
      lang,
      en: 'Something went wrong. Please try again.',
      fr: 'Une erreur est survenue. Veuillez réessayer.',
      ar: 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
    );
  }

  static String _t(
    String lang, {
    required String en,
    required String fr,
    required String ar,
  }) {
    switch (lang) {
      case 'fr':
        return fr;
      case 'ar':
        return ar;
      default:
        return en;
    }
  }
}