// Test end to end: la app real contra un Supabase local con datos de prueba.
//
// Preparar y ejecutar con scripts/e2e/run.sh (ver README, sección "Pruebas E2E").
// Requiere los datos de scripts/e2e/seed.sh: admin, dos acólitos y tres misas
// (hace 12 días con asistencia, hace 2 días pendiente y dentro de 3 días).
import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/core/config/env.dart';
import 'package:acolitos_app/core/errors/retry_policy.dart';
import 'package:acolitos_app/features/personal_events/presentation/personal_event_providers.dart';
import 'package:acolitos_app/features/schedule/presentation/availability_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/e2e_harness.dart';

const password = String.fromEnvironment('E2E_PASSWORD', defaultValue: 'E2e-Prueba-2026');
const adminEmail = 'admin@acolitos-e2e.pe';
const juanEmail = 'juan@acolitos-e2e.pe';
const inviteEmail = String.fromEnvironment('E2E_INVITE_EMAIL');
const inviteOtp = String.fromEnvironment('E2E_INVITE_OTP');

Future<RecordingScheduler> startApp(WidgetTester t) async {
  final reminders = RecordingScheduler();
  await t.pumpWidget(ProviderScope(
    retry: appRetry,
    overrides: [reminderSchedulerProvider.overrideWithValue(reminders)],
    child: const AcolitosApp(),
  ));
  await settle(t, 2500);
  return reminders;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
  });

  setUp(() async {
    failures.clear();
    await Supabase.instance.client.auth.signOut();
  });

  testWidgets('admin y acólito: misas, avisos, asistencia, calendario y perfil', (t) async {
    final reminders = await startApp(t);
    await shot(t, 'login');

    // ---------------- Login ----------------
    await step(t, 'login vacío muestra validación', () async {
      await tap(t, find.text('Ingresar'));
      await expectSoon(t, find.text('Escribe tu correo.'), 'mensaje "Escribe tu correo."', secs: 3);
    });
    await step(t, 'contraseña incorrecta muestra error y no entra', () async {
      await login(t, juanEmail, 'clave-incorrecta');
      await expectSoon(t, find.text('Correo o contraseña incorrectos.'), 'mensaje de credenciales');
      await shot(t, 'login_error');
    });
    await step(t, '"¿Olvidaste tu contraseña?" abre la recuperación y vuelve', () async {
      await tap(t, find.text('¿Olvidaste tu contraseña?'));
      await expectSoon(t, find.text('Recuperar contraseña'), 'pantalla de recuperación');
      await systemBack(t);
      await expectSoon(t, find.text('Ingresar'), 'volver al login');
    });

    // ---------------- Administrador ----------------
    await step(t, 'admin inicia sesión y ve la pestaña Admin', () async {
      await login(t, adminEmail, password);
      await expectSoon(t, find.text('Admin'), 'pestaña Admin');
      await shot(t, 'admin_inicio');
    });
    await step(t, 'admin programa una misa con todos los acólitos', () async {
      await goTab(t, 'Admin');
      await tap(t, find.text('Gestión de misas'));
      await tap(t, find.text('Programar nueva misa'));
      await tap(t, find.text('Publicar misa'));
      await expectSoon(t, find.text('Completa fecha, hora y tipo de celebración.'),
          'validación de misa', secs: 3);
      final pickers = byType('PickerField');
      await tap(t, pickers.at(0), why: 'fecha');
      await tap(t, find.text('Aceptar'));
      await tap(t, pickers.at(1), why: 'hora');
      await tap(t, find.text('Aceptar'));
      await tap(t, find.text('Selecciona…'));
      await tap(t, find.text('Solemnidad').last);
      await type(t, 'Título (opcional)', 'Misa E2E de prueba');
      await type(t, 'Observaciones', 'Llegar 30 min antes.');
      await tap(t, find.text('Seleccionar todos'));
      await shot(t, 'misa_form');
      await tap(t, find.text('Publicar misa'));
      await expectSoon(t, find.text('Misa E2E de prueba'), 'la misa nueva en la lista');
      await shot(t, 'misa_creada');
    });
    await step(t, 'admin abre el detalle de una misa (acólitos asignados)', () async {
      await tap(t, find.text('Misa E2E de prueba'));
      await expectSoon(t, find.text('Lugar'), 'detalle de misa cargado');
      await expectSoon(t, find.text('Juan Pérez'), 'Juan en la lista de asignados');
      await shot(t, 'admin_detalle_misa');
    });
    await step(t, 'admin publica un aviso fijado', () async {
      await goTab(t, 'Admin');
      await tap(t, find.text('Noticias y avisos'));
      await tap(t, find.text('Publicar aviso'));
      await type(t, 'Título', 'Retiro de acólitos E2E');
      await type(t, 'Mensaje', 'Este sábado nos reunimos a las 9:00 en la casa parroquial.');
      await tap(t, find.text('Fijar en Inicio'));
      await tap(t, find.text('Publicar').last);
      await expectSoon(t, find.text('Fijado'), 'aviso marcado como fijado');
      await shot(t, 'aviso_publicado');
    });
    await step(t, 'admin ve la lista de acólitos y el formulario de invitación', () async {
      await goTab(t, 'Admin');
      await tap(t, find.text('Acólitos'));
      await expectSoon(t, find.text('Juan Pérez Rojas'), 'Juan en la lista');
      final invite = find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').toLowerCase().contains('invitar'));
      await tap(t, invite, why: 'botón invitar');
      await expectSoon(t, find.text('Enviar invitación'), 'formulario de invitación');
      await tap(t, find.text('Cancelar').last);
    });
    await step(t, 'admin corrige una asistencia (Juan: no asistió)', () async {
      await goTab(t, 'Admin');
      await tap(t, find.text('Asistencias de acólitos'));
      // Los chips de esta pantalla recortan el título a 15 caracteres.
      await tap(t, find.textContaining('E2E · Misa de s'));
      await expectSoon(t, find.text('Juan Pérez Rojas'), 'roster con Juan');
      await tap(t, find.text('Pendiente').first);
      await tap(t, find.text('No asistió').last);
      await expectSoon(t, find.text('1 faltaron'), 'resumen con 1 falta');
      await shot(t, 'admin_corregido');
    });
    await step(t, 'admin cierra sesión', () => logout(t));

    // ---------------- Acólito ----------------
    await step(t, 'acólito entra, no ve Admin y ve el aviso fijado', () async {
      await login(t, juanEmail, password);
      await expectSoon(t, find.textContaining('Hola, Juan'), 'saludo');
      await expectSoon(t, find.text('Retiro de acólitos E2E'), 'aviso fijado en Inicio');
      check(find.text('Admin').evaluate().isEmpty, 'el acólito no debe ver Admin');
      await shot(t, 'acolito_inicio');
    });
    await step(t, 'acólito ve sus notificaciones y las marca leídas', () async {
      await tap(
        t,
        find.byWidgetPredicate((w) =>
            w is Semantics && (w.properties.label ?? '').startsWith('Notificaciones')),
        why: 'campana',
      );
      await expectSoon(t, find.text('Nueva misa asignada'), 'notificación de asignación');
      await tap(t, find.text('Marcar todas'));
      await expectSoon(t, find.text('Estás al día'), 'sin pendientes');
      await systemBack(t);
    });
    await step(t, 'acólito crea un evento personal con recordatorio', () async {
      await goTab(t, 'Calendario');
      await tap(t, find.text('Mi calendario'));
      await tap(t, byType('_AddEventButton'), why: 'agregar evento');
      await type(t, 'Título', 'Examen de Matemática');
      await tap(t, find.text('1 hora'));
      await tap(t, find.text('Guardar evento'));
      await expectSoon(t, find.text('Examen de Matemática'), 'evento en el calendario');
      check(reminders.calls.contains('schedule:Examen de Matemática'),
          'se pidió programar el recordatorio (${reminders.calls})');
      await shot(t, 'evento_creado');
    });
    await step(t, 'acólito ve la corrección del admin y registra su asistencia', () async {
      await goTab(t, 'Asistencias');
      await tap(t, find.textContaining('E2E · Misa de semana'));
      await expectSoon(t, find.text('Mi asistencia'), 'detalle de misa cargado');
      await expectSoon(t, find.text('No asistió'), 'corrección del admin visible');
      await tap(t, find.text('Deshacer registro'));
      await tap(t, find.text('Asistí'));
      await expectSoon(t, find.text('Asistió'), 'estado Asistió');
      await shot(t, 'asistencia_registrada');
      await systemBack(t);
    });
    await step(t, 'acólito no puede registrar una misa futura', () async {
      await goTab(t, 'Inicio');
      await tap(t, find.text('E2E · Misa dominical próxima').last);
      await expectSoon(t, find.text('El registro se habilita el día de la misa.'),
          'registro bloqueado');
      await systemBack(t);
    });
    await step(t, 'acólito edita su contacto (valida el teléfono)', () async {
      await goTab(t, 'Perfil');
      await tap(t, find.text('Editar datos de contacto'));
      await expectSoon(t, find.byType(TextField), 'formulario de contacto');
      await t.enterText(find.byType(TextField).at(0), 'abc-123');
      await t.enterText(find.byType(TextField).at(1), 'Av. Los Próceres 123, SJL');
      await tap(t, find.text('Guardar').last);
      await expectSoon(t, find.textContaining('Ingresa un teléfono válido'), 'error de teléfono',
          secs: 3);
      await t.enterText(find.byType(TextField).at(0), '987654321');
      await tap(t, find.text('Guardar').last);
      await expectSoon(t, find.text('987654321'), 'teléfono guardado en el perfil');
      await shot(t, 'perfil_guardado');
    });
    await step(t, 'acólito cierra sesión y se cancelan sus recordatorios', () async {
      await logout(t);
      check(reminders.calls.last == 'cancelAll', 'cancelAll al cerrar sesión');
    });

    stepLog.forEach(debugPrint);
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('horario semanal: disponibilidad, borrador, mínimo un acólito y publicación',
      (t) async {
    await startApp(t);

    Future<void> openPlanner() async {
      await goTab(t, 'Admin');
      await tap(t, find.text('Horario semanal'));
      await expectSoon(t, find.textContaining('Generar borrador'), 'botón Generar borrador');
    }

    await step(t, 'sin la disponibilidad de Juan, no se puede publicar', () async {
      await login(t, adminEmail, password);
      await openPlanner();
      await shot(t, 'semana_vacia');
      await tap(t, find.textContaining('Generar borrador'));
      await expectSoon(t, find.textContaining('Publicar semana'), 'borrador generado');
      await expectSoon(t, find.textContaining('Sin acólitos'), 'misas sin acólitos marcadas');
      await shot(t, 'semana_borrador_incompleto');
      await tap(t, find.textContaining('Publicar semana'));
      await expectSoon(t, find.textContaining('Cada misa necesita al menos un acólito'),
          'publicación rechazada por la regla del mínimo');
      await shot(t, 'semana_rechazada');
    });
    await step(t, 'el admin descarta el borrador', () async {
      await tap(t, find.text('Descartar borrador'));
      await tap(t, find.text('Descartar').last);
      await expectSoon(t, find.textContaining('Generar borrador'), 'semana otra vez vacía');
      check(find.textContaining('Publicar semana').evaluate().isEmpty, 'sin borradores');
      await logout(t);
    });
    await step(t, 'Juan marca su disponibilidad desde su perfil', () async {
      await login(t, juanEmail, password);
      await goTab(t, 'Perfil');
      await tap(t, find.text('Mi disponibilidad'));
      await expectSoon(t, find.text('Aún no marcaste horarios.'), 'pantalla de disponibilidad');
      Finder chip(String label) =>
          find.byWidgetPredicate((w) => w is SlotChip && w.slot.label == label);
      await tap(t, chip('Lunes 19:00'), why: 'Lunes 19:00');
      await tap(t, chip('Domingo 08:00'), why: 'Domingo 08:00');
      await expectSoon(t, find.text('Marcaste 2 horarios.'), 'contador de horarios');
      await shot(t, 'disponibilidad');
      await settle(t, 1000); // se guarda en segundo plano
      await systemBack(t);
      await logout(t);
    });
    await step(t, 'con su disponibilidad, el borrador cubre todo y se publica', () async {
      await login(t, adminEmail, password);
      await openPlanner();
      await tap(t, find.textContaining('Generar borrador'));
      await expectSoon(t, find.textContaining('Publicar semana'), 'borrador generado');
      check(find.textContaining('Sin acólitos').evaluate().isEmpty, 'todas las misas con acólito');
      await expectSoon(t, find.textContaining('Juan Pérez'), 'Juan asignado');
      await shot(t, 'semana_borrador_completo');
      await tap(t, find.textContaining('Publicar semana'));
      await expectSoon(t, find.textContaining('Semana publicada'), 'semana publicada');
      check(find.textContaining('Publicar semana').evaluate().isEmpty, 'ya no hay borradores');
      await shot(t, 'semana_publicada');
      await logout(t);
    });

    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('invitación: código → contraseña → inicio → la sesión persiste', (t) async {
    await startApp(t);

    await step(t, 'canjea el código de invitación', () async {
      await tap(t, find.text('Tengo un código de invitación'));
      await type(t, 'Correo', inviteEmail);
      await type(t, 'Código', inviteOtp);
      await tap(t, find.text('Verificar código'));
      await expectSoon(t, find.text('Crea tu contraseña'), 'pantalla de contraseña');
    });
    await step(t, 'exige 8 caracteres y luego entra', () async {
      await t.enterText(find.byType(TextField).at(0), 'corta');
      await t.enterText(find.byType(TextField).at(1), 'corta');
      await tap(t, find.text('Guardar y entrar'));
      await expectSoon(t, find.text('Usa al menos 8 caracteres.'), 'validación', secs: 3);
      await t.enterText(find.byType(TextField).at(0), 'NuevaClave2026');
      await t.enterText(find.byType(TextField).at(1), 'NuevaClave2026');
      await tap(t, find.text('Guardar y entrar'));
      await expectSoon(t, find.textContaining('Hola, Ana'), 'Inicio del nuevo acólito');
    });
    await step(t, 'al reabrir la app sigue con sesión', () async {
      await t.pumpWidget(const SizedBox());
      await startApp(t);
      await expectSoon(t, find.textContaining('Hola, Ana'), 'sesión restaurada');
      await logout(t);
    });
    await step(t, 'entra con la contraseña nueva', () async {
      await login(t, inviteEmail, 'NuevaClave2026');
      await expectSoon(t, find.textContaining('Hola, Ana'), 'login con la nueva contraseña');
      await logout(t);
    });

    expect(failures, isEmpty, reason: failures.join('\n'));
  },
      skip: inviteOtp.isEmpty,
      timeout: const Timeout(Duration(minutes: 5)));
}
