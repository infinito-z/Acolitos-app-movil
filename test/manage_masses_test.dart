import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/masses/presentation/calendar_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

Future<(TestApp, FakeMassRepository)> pumpManage(
  WidgetTester tester, {
  List<MassEntry> entries = const [],
}) async {
  final repo = FakeMassRepository(entries);
  final app = await pumpApp(tester, role: AppRole.admin, masses: repo);
  await app.go('/admin/misas');
  return (app, repo);
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('el panel admin enlaza a la gestión de misas', (tester) async {
    final app = await pumpApp(tester, role: AppRole.admin);
    await app.go('/admin');
    await tester.tap(find.text('Gestión de misas'));
    await tester.pumpAndSettle();
    expect(find.text('Programar nueva misa'), findsOneWidget);
  });

  testWidgets('Próximas y Pasadas separan por el día de hoy', (tester) async {
    await pumpManage(tester, entries: [
      MassEntry(mass: testMass('p1', title: 'Misa pasada', at: limaToday(hour: 9, days: -3)), assigned: false),
      MassEntry(mass: testMass('f1', title: 'Misa futura', at: limaToday(hour: 9, days: 2)), assigned: false),
    ]);
    expect(find.text('Misa futura'), findsOneWidget);
    expect(find.text('Misa pasada'), findsNothing);

    await tester.tap(find.text('Pasadas'));
    await tester.pumpAndSettle();
    expect(find.text('Misa pasada'), findsOneWidget);
    expect(find.text('Misa futura'), findsNothing);
  });

  testWidgets('estado vacío', (tester) async {
    await pumpManage(tester);
    expect(find.text('No hay misas próximas'), findsOneWidget);
    await tester.tap(find.text('Pasadas'));
    await tester.pumpAndSettle();
    expect(find.text('No hay misas pasadas'), findsOneWidget);
  });

  testWidgets('programar sin completar muestra el error y no guarda', (tester) async {
    final (_, repo) = await pumpManage(tester);
    await tester.tap(find.text('Programar nueva misa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar misa'));
    await tester.pumpAndSettle();
    expect(find.text('Completa fecha, hora y tipo de celebración.'), findsOneWidget);
    expect(repo.saved, isEmpty);
  });

  testWidgets('programar una misa con fecha, tipo y acólitos asignados', (tester) async {
    final (app, repo) = await pumpManage(tester);
    await tester.tap(find.text('Programar nueva misa'));
    await tester.pumpAndSettle();
    expect(find.text('Programar misa'), findsOneWidget);
    expect(find.text('Acólitos asignados (0)'), findsOneWidget);

    // Fecha: el selector abre en hoy; "Aceptar" lo confirma.
    await tester.tap(find.text('Selecciona…').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    // Tipo de celebración.
    await tester.tap(find.text('Selecciona…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vigilia').last);
    await tester.pumpAndSettle();

    // Asignar a dos acólitos.
    await tester.tap(find.text('Mateo Quispe'));
    await tester.tap(find.text('Valeria Huamán'));
    await tester.pumpAndSettle();
    expect(find.text('Acólitos asignados (2)'), findsOneWidget);

    await tester.tap(find.text('Publicar misa'));
    await tester.pumpAndSettle();

    expect(repo.saved, hasLength(1));
    final d = repo.saved.single;
    expect(d.id, isNull);
    expect(d.kind, MassKind.vigilia);
    expect(d.title, 'Vigilia'); // sin título propio usa el tipo
    expect(d.location, 'Templo parroquial');
    expect(d.acolyteIds, {'u1', 'u3'});
    // 09:00 hora de Lima de hoy.
    expect(d.startsAt, limaToday(hour: 9));

    // La hoja se cierra, el calendario salta a esa fecha y aparece en la lista.
    expect(find.text('Programar misa'), findsNothing);
    expect(app.container.read(calendarControllerProvider).selected,
        limaDate(DateTime.now()));
    expect(find.text('Misa publicada. Ya aparece en el calendario de todos los acólitos.'),
        findsOneWidget);
    expect(find.text('Vigilia'), findsOneWidget);
    endTest();
  });

  testWidgets('"Seleccionar todos" y "Quitar todos"', (tester) async {
    await pumpManage(tester);
    await tester.tap(find.text('Programar nueva misa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seleccionar todos'));
    await tester.pumpAndSettle();
    expect(find.text('Acólitos asignados (3)'), findsOneWidget);
    await tester.tap(find.text('Quitar todos'));
    await tester.pumpAndSettle();
    expect(find.text('Acólitos asignados (0)'), findsOneWidget);
  });

  testWidgets('editar precarga datos, conserva id y sincroniza asignados',
      (tester) async {
    final mass = testMass('m1', title: 'Misa de acción de gracias', at: limaToday(hour: 18, days: 1));
    final repo = FakeMassRepository([MassEntry(mass: mass, assigned: false)])
      ..setCrew('m1', {'u1', 'u2'});
    final app = await pumpApp(tester, role: AppRole.admin, masses: repo);
    await app.go('/admin/misas');

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar misa'), findsOneWidget);
    expect(find.text('Acólitos asignados (2)'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);

    await tester.tap(find.text('Sebastián Rojas')); // quitar a u2
    await tester.tap(find.text('Valeria Huamán')); // agregar a u3
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    final d = repo.saved.single;
    expect(d.id, 'm1');
    expect(d.kind, MassKind.vigilia);
    expect(d.acolyteIds, {'u1', 'u3'});
    expect(find.text('Cambios guardados. Se actualizaron en el calendario de todos.'),
        findsOneWidget);
    expect(app.container.read(calendarControllerProvider).selected,
        limaDate(mass.startsAt));
    endTest();
  });

  testWidgets('un error del servidor se muestra en la hoja y no la cierra',
      (tester) async {
    final (_, repo) = await pumpManage(tester);
    repo.failWith = 'No tienes permiso para realizar esta acción.';
    await tester.tap(find.text('Programar nueva misa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selecciona…').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selecciona…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solemnidad').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar misa'));
    await tester.pumpAndSettle();

    expect(find.text('No tienes permiso para realizar esta acción.'), findsOneWidget);
    expect(find.text('Programar misa'), findsOneWidget);
    expect(repo.saved, isEmpty);
  });

  testWidgets('eliminar pide confirmación y borra la misa', (tester) async {
    final (_, repo) = await pumpManage(tester, entries: [
      MassEntry(mass: testMass('m1', title: 'Misa a borrar', at: limaToday(hour: 9, days: 2)), assigned: false),
    ]);
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar esta misa?'), findsOneWidget);
    expect(find.textContaining('se perderán sus registros de asistencia'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.deleted, isEmpty);

    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(repo.deleted, ['m1']);
    expect(find.text('Misa a borrar'), findsNothing);
    expect(find.text('Misa eliminada del calendario general.'), findsOneWidget);
    endTest();
  });
}
