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
  try {
    Env.ensureConfigured();
  } on StateError catch (e) {
    // A mis-built APK: say so plainly instead of a blank crash (values are never printed).
    runApp(_ConfigErrorApp(e.message));
    return;
  }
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

class _ConfigErrorApp extends StatelessWidget {
  const _ConfigErrorApp(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kairon is not configured', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Text(message),
            ],
          ),
        ),
      ),
    ),
  );
}
