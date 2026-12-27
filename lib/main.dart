import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/errors/retry_policy.dart';
import 'features/personal_events/data/local_notifications_scheduler.dart';
import 'features/personal_events/presentation/personal_event_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_PE');

  if (!Env.hasSupabase) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );

  final reminders = LocalNotificationsReminderScheduler();
  await reminders.init();

  runApp(
    ProviderScope(
      retry: appRetry,
      overrides: [reminderSchedulerProvider.overrideWithValue(reminders)],
      child: const AcolitosApp(),
    ),
  );
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Falta la configuración de Supabase.\n\n'
                'Ejecuta con:\nflutter run --dart-define-from-file=env/dev.json',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
}
