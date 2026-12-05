/// Public client config from `--dart-define-from-file=env/dev.json`. Never put secrets here (planning.md §11.2).
abstract final class Env {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Deep link Supabase sends users back to (email confirmation, password reset).
  static const authRedirectUrl = 'com.kairon.kairon://login-callback';

  static void ensureConfigured() {
    final missing = {
      'API_BASE_URL': apiBaseUrl,
      'SUPABASE_URL': supabaseUrl,
      'SUPABASE_ANON_KEY': supabaseAnonKey,
    }.entries.where((e) => e.value.isEmpty).map((e) => e.key);
    if (missing.isNotEmpty) {
      throw StateError('Missing ${missing.join(', ')}. Run with --dart-define-from-file=env/dev.json');
    }
  }
}
