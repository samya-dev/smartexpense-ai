class SupabaseConfig {
  SupabaseConfig._();

  static const String url = 'https://nzdjqjcyrmncobysuolf.supabase.co';
  static const String publishableKey = 'sb_publishable_aS2PVxyPsOKO4VUxcauQ7w_b6Ls2J7O';

  static bool get isConfigured =>
      url.startsWith('https://') &&
      publishableKey.isNotEmpty &&
      !publishableKey.startsWith('PASTE_');
}