import 'package:flutter/foundation.dart';

/// Public client config from `--dart-define-from-file=env/<name>.json`. Never put secrets here (planning.md §11.2).
abstract final class Env {
  /// `development` (default) | `staging` | `production`.
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'development');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Deep link Supabase sends users back to (email confirmation, password reset).
  static const authRedirectUrl = 'com.kairon.kairon://login-callback';

  static bool get isDevelopment => appEnv == 'development';

  /// Throws [StateError] naming what is wrong (never a value). Called before anything else in `main`.
  static void ensureConfigured() {
    final problems = configProblems(
      appEnv: appEnv,
      apiBaseUrl: apiBaseUrl,
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      releaseBuild: kReleaseMode,
    );
    if (problems.isNotEmpty) throw StateError(problems.join('\n'));
  }

  /// Pure validation so it can be unit-tested with any values.
  @visibleForTesting
  static List<String> configProblems({
    required String appEnv,
    required String apiBaseUrl,
    required String supabaseUrl,
    required String supabaseAnonKey,
    required bool releaseBuild,
  }) {
    final problems = <String>[];
    final missing = {
      'API_BASE_URL': apiBaseUrl,
      'SUPABASE_URL': supabaseUrl,
      'SUPABASE_ANON_KEY': supabaseAnonKey,
    }.entries.where((e) => e.value.isEmpty).map((e) => e.key);
    if (missing.isNotEmpty) {
      problems.add('Missing ${missing.join(', ')}. Build with --dart-define-from-file=env/<name>.json');
    }
    if (!const {'development', 'staging', 'production'}.contains(appEnv)) {
      problems.add('APP_ENV must be development, staging or production.');
    }
    // A release APK goes to real phones: it must never point at a laptop.
    if (releaseBuild && appEnv == 'development') {
      problems.add('Release builds need APP_ENV=staging or production (use a debug/profile build for local APIs).');
    }
    if (appEnv != 'development') {
      for (final (name, url) in [('API_BASE_URL', apiBaseUrl), ('SUPABASE_URL', supabaseUrl)]) {
        if (url.isEmpty) continue;
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          problems.add('$name must be an https:// URL when APP_ENV=$appEnv.');
        } else if (isLocalHost(uri.host)) {
          problems.add('$name points at a local/private address; not allowed when APP_ENV=$appEnv.');
        }
      }
    }
    if (apiBaseUrl.isNotEmpty && !apiBaseUrl.replaceFirst(RegExp(r'/+$'), '').endsWith('/api/v1')) {
      problems.add('API_BASE_URL must end with /api/v1 (repositories use paths like /profile).');
    }
    return problems;
  }

  /// Loopback, emulator alias, and RFC 1918 / link-local ranges.
  @visibleForTesting
  static bool isLocalHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' || h.endsWith('.local') || h == '10.0.2.2' || h == '0.0.0.0' || h == '::1') return true;
    final parts = h.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null)) return false;
    final [a, b, _, _] = parts.cast<int>();
    return a == 127 || a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168) || (a == 169 && b == 254);
  }
}
