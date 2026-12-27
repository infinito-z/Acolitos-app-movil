import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/masses/presentation/mass_providers.dart';
import 'features/personal_events/presentation/personal_event_providers.dart';

class AcolitosApp extends ConsumerWidget {
  const AcolitosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Al cerrar sesión no deben quedar recordatorios del usuario anterior.
    ref.listen(authControllerProvider, (prev, next) {
      if (next == AuthStatus.signedOut) {
        ref.read(reminderSchedulerProvider).cancelAll();
      }
    });
    // La cadena de misas es un diamante (misas → mis asignaciones → entradas).
    // Si nadie la escucha mientras cambia la sesión, Riverpod la reconstruye
    // de forma perezosa dentro del build de la primera pantalla que la lee y
    // falla con "setState() called during build". Escucharla aquí hace que se
    // actualice en el ciclo normal del scheduler (con sesión cerrada no hace
    // consultas: los providers devuelven vacío).
    ref.listen(massEntriesProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Acólitos San Juan Macías',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Todas las pantallas empiezan con cabecera negra: íconos claros en
        // la barra de estado; barra de navegación clara con íconos oscuros.
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      routerConfig: ref.watch(appRouterProvider),
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
