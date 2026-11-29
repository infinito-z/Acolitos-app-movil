import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/masses/presentation/calendar_controller.dart';
import 'package:acolitos_app/features/personal_events/domain/personal_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

Future<void> openPersonal(TestApp app) async {
  await app.go('/calendario');
  await app.tester.tap(find.text('Mi calendario'));
  await app.tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('los eventos solo aparecen en "Mi calendario"', (tester) async {
    final app = await pumpApp(
      tester,
      events: FakePersonalEventRepository([testEvent('e1', title: 'Catequesis')]),
      masses: FakeMassRepository([
        MassEntry(mass: testMass('m1', title: 'Misa de hoy'), assigned: true),
      ]),
    );
    await app.go('/calendario');
    expect(find.text('Misa de hoy'), findsOneWidget);
    expect(find.text('Catequesis'), findsNothing);
    expect(find.text('Evento personal (privado)'), findsNothing);
    expect(find.text('Evento'), findsNothing); // sin botón de crear

    await tester.tap(find.text('Mi calendario'));
    await tester.pumpAndSettle();
    expect(find.text('Misa de hoy'), findsOneWidget);
    expect(find.text('Catequesis'), findsOneWidget);
    expect(find.text('Privado'), findsOneWidget);
    expect(find.text('Evento personal (privado)'), findsOneWidget);
    expect(find.text('Evento'), findsOneWidget);

    await tester.tap(find.text('Misas oficiales'));
    await tester.pumpAndSettle();
    expect(find.text('Catequesis'), findsNothing);
  });

  testWidgets('día libre en Mi calendario', (tester) async {
    final app = await pumpApp(tester);
    await openPersonal(app);
    expect(find.text('Día libre'), findsOneWidget);
    expect(find.textContaining('Toca «Evento»'), findsOneWidget);
  });

  testWidgets('crear sin título muestra el error y no guarda', (tester) async {
    final events = FakePersonalEventRepository();
    final app = await pumpApp(tester, events: events);
    await openPersonal(app);
    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo evento'), findsOneWidget);
    await tester.tap(find.text('Guardar evento'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un título para el evento.'), findsOneWidget);
    expect(events.saved, isEmpty);
  });

  testWidgets('crear evento: guarda, programa el recordatorio y lo muestra',
      (tester) async {
    final events = FakePersonalEventRepository();
    final reminders = FakeReminderScheduler();
    final app = await pumpApp(tester, events: events, reminders: reminders);
    await openPersonal(app);

    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    expect(find.text('Privado'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Examen de Comunicación');
    await tester.enterText(find.byType(TextField).at(1), 'Colegio');
    await tester.tap(find.text('1 hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar evento'));
    await tester.pumpAndSettle();

    final d = events.saved.single;
    expect(d.id, isNull);
    expect(d.title, 'Examen de Comunicación');
    expect(d.location, 'Colegio');
    expect(d.reminder, ReminderOption.hour1);
    expect(d.startsAt, limaToday(hour: 9)); // día seleccionado, 09:00 Lima

    expect(reminders.permissionRequests, 1);
    // El aviso solo se programa si su hora aún no pasó (09:00 - 1 h puede ser pasado hoy).
    expect(reminders.calls, contains('schedule:e1'));
    expect(find.text('Examen de Comunicación'), findsOneWidget);
    expect(find.text('Evento guardado en tu calendario privado.'), findsOneWidget);
    endTest();
  });

  testWidgets('recordatorio por defecto 15 min; "Sin aviso" no pide permiso',
      (tester) async {
    final events = FakePersonalEventRepository();
    final reminders = FakeReminderScheduler();
    final app = await pumpApp(tester, events: events, reminders: reminders);
    await openPersonal(app);

    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Sin alarma');
    await tester.tap(find.text('Sin aviso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar evento'));
    await tester.pumpAndSettle();

    expect(events.saved.single.reminder, ReminderOption.none);
    expect(reminders.permissionRequests, 0);
    expect(reminders.scheduled, isEmpty);
    endTest();
  });

  testWidgets('si no hay permiso de notificaciones lo avisa pero guarda', (tester) async {
    final events = FakePersonalEventRepository();
    final reminders = FakeReminderScheduler()..permissionGranted = false;
    final app = await pumpApp(tester, events: events, reminders: reminders);
    await openPersonal(app);

    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Con aviso');
    await tester.tap(find.text('Guardar evento'));
    await tester.pumpAndSettle();

    expect(events.saved, hasLength(1));
    expect(
      find.text('Evento guardado. Activa las notificaciones para recibir el recordatorio.'),
      findsOneWidget,
    );
    endTest();
  });

  testWidgets('editar precarga los datos y reprograma el recordatorio', (tester) async {
    final future = limaToday(hour: 18, days: 1);
    final events = FakePersonalEventRepository([
      testEvent('e1', title: 'Almuerzo', at: future, location: 'Casa', reminder: ReminderOption.min15),
    ]);
    final reminders = FakeReminderScheduler();
    final app = await pumpApp(tester, events: events, reminders: reminders);
    app.container
        .read(calendarControllerProvider.notifier)
        .jumpTo(limaDate(future), personal: true);
    await app.go('/calendario');
    expect(reminders.scheduled.keys, ['e1']);

    await tester.tap(find.text('Almuerzo'));
    await tester.pumpAndSettle();
    expect(find.text('Editar evento'), findsOneWidget);
    // La hora y el lugar aparecen en la tarjeta y, ahora, precargados en la hoja.
    expect(find.text('18:00'), findsNWidgets(2));
    expect(find.text('Casa'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField).at(0), 'Almuerzo familiar');
    await tester.tap(find.text('Sin aviso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    expect(events.saved.single.id, 'e1');
    expect(events.items.single.title, 'Almuerzo familiar');
    expect(reminders.scheduled, isEmpty); // quitó el aviso
    expect(find.text('Almuerzo familiar'), findsOneWidget);
    expect(find.text('Evento actualizado.'), findsOneWidget);
    endTest();
  });

  testWidgets('eliminar pide confirmación, borra y cancela el recordatorio', (tester) async {
    final events = FakePersonalEventRepository([
      testEvent('e1', title: 'A borrar', at: limaToday(hour: 23)),
    ]);
    final reminders = FakeReminderScheduler();
    final app = await pumpApp(tester, events: events, reminders: reminders);
    await openPersonal(app);

    await tester.tap(find.byTooltip('Eliminar evento'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar este evento?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(events.deleted, isEmpty);

    await tester.tap(find.byTooltip('Eliminar evento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(events.deleted, ['e1']);
    expect(reminders.calls, contains('cancel:e1'));
    expect(find.text('A borrar'), findsNothing);
    expect(find.text('Evento eliminado.'), findsOneWidget);
    endTest();
  });

  testWidgets('un error del servidor se muestra en la hoja', (tester) async {
    final events = FakePersonalEventRepository()
      ..failWith = 'No se pudo guardar. Inténtalo de nuevo.';
    final app = await pumpApp(tester, events: events);
    await openPersonal(app);
    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'X');
    await tester.tap(find.text('Guardar evento'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo guardar. Inténtalo de nuevo.'), findsOneWidget);
    expect(find.text('Nuevo evento'), findsOneWidget);
  });

  testWidgets('al cargar, sincroniza los recordatorios con los eventos guardados',
      (tester) async {
    final reminders = FakeReminderScheduler();
    await pumpApp(
      tester,
      events: FakePersonalEventRepository([
        testEvent('futuro', at: limaToday(hour: 23, days: 3)),
        testEvent('sinaviso', at: limaToday(hour: 23, days: 3), reminder: ReminderOption.none),
        testEvent('pasado', at: limaToday(hour: 6, days: -2)),
      ]),
      reminders: reminders,
    );
    expect(reminders.calls, contains('replaceAll:3'));
    expect(reminders.scheduled.keys, ['futuro']);
  });

  testWidgets('cerrar sesión cancela todos los recordatorios', (tester) async {
    final reminders = FakeReminderScheduler();
    await pumpApp(tester, reminders: reminders);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(reminders.cancelAllCalls, greaterThanOrEqualTo(1));
  });

  testWidgets('Inicio mezcla misas y eventos y abre Mi calendario al tocar el evento',
      (tester) async {
    final app = await pumpApp(
      tester,
      masses: FakeMassRepository([
        MassEntry(
          mass: testMass('m1', title: 'Misa dominical', at: limaToday(hour: 9, days: 2)),
          assigned: true,
        ),
      ]),
      events: FakePersonalEventRepository([
        testEvent('e1', title: 'Catequesis', at: limaToday(hour: 16, days: 1)),
      ]),
    );
    expect(find.text('Misa dominical'), findsWidgets);
    expect(find.text('Catequesis'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);

    await tester.ensureVisible(find.text('Catequesis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catequesis'));
    await tester.pumpAndSettle();

    final cal = app.container.read(calendarControllerProvider);
    expect(cal.personal, isTrue);
    expect(cal.selected, limaDate(limaToday(hour: 16, days: 1)));
    expect(find.text('Mi calendario'), findsOneWidget);
    endTest();
  });
}
