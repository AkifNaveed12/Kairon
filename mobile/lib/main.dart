import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/env.dart';
import 'core/networking/secure_session_storage.dart';
import 'core/telemetry/app_telemetry.dart';
import 'features/notifications/data/notifications_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Env.ensureConfigured();
  AppTelemetry.install(dsn: Env.sentryDsn);
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(localStorage: SecureSessionStorage()),
  );
  runApp(
    ProviderScope(overrides: [deviceNotificationsEnabledProvider.overrideWithValue(true)], child: const KaironApp()),
  );
}
