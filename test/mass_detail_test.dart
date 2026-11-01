import 'package:acolitos_app/features/attendance/domain/attendance_stats.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  FakeMassRepository repoWith(Mass mass, {bool assigned = true, AttendanceStatus? status}) {
    final repo = FakeMassRepository([MassEntry(mass: mass, assigned: assigned, status: status)])
      ..setCrew(mass.id, {'u1', 'u2'});
    return repo;
  }

  testWidgets('muestra hora, lugar, observaciones y acólitos asignados', (tester) async {
    final mass = Mass(
      id: 'm1',
      startsAt: limaToday(hour: 19),
      kind: MassKind.vigilia,
      title: 'Vigilia de Todos los Santos',
      location: 'Templo parroquial',
      notes: 'Llegar a las 18:15 con alba limpia.',
    );
    final app = await pumpApp(tester, masses: repoWith(mass));
    await app.go('/misa/m1');

    expect(find.text('Vigilia de Todos los Santos'), findsOneWidget);
    expect(find.text('19:00 h'), findsOneWidget);
    expect(find.text('Templo parroquial'), findsOneWidget);
    expect(find.text('Llegar a las 18:15 con alba limpia.'), findsOneWidget);
    expect(find.text('Mateo Quispe'), findsOneWidget);
    expect(find.text('Sebastián Rojas'), findsOneWidget);
    expect(find.text('Valeria Huamán'), findsNothing); // no asignada
  });

  testWidgets('sin observaciones muestra el texto por defecto', (tester) async {
    final app = await pumpApp(tester, masses: repoWith(testMass('m1')));
    await app.go('/misa/m1');
    expect(find.text('Sin observaciones.'), findsOneWidget);
  });

  testWidgets('registrar "Asistí" guarda y actualiza el estado', (tester) async {
    final masses = repoWith(testMass('m1'));
    final attendance = FakeAttendanceRepository(AttendanceStats.empty, masses);
    final app = await pumpApp(tester, masses: masses, attendance: attendance);
    await app.go('/misa/m1');

    expect(find.text('Confirma si participaste en esta misa.'), findsOneWidget);
    expect(find.text('Deshacer registro'), findsNothing);

    await tester.tap(find.text('Asistí'));
    await tester.pumpAndSettle();
    expect(attendance.calls, ['record:m1:asistio']);
    expect(find.text('Asistió'), findsOneWidget);
    expect(find.text('Deshacer registro'), findsOneWidget);
    expect(find.text('Asistencia registrada. ¡Gracias por servir!'), findsOneWidget);
    endTest();
  });

  testWidgets('puede corregir a "No asistí" y deshacer', (tester) async {
    final masses = repoWith(testMass('m1'), status: AttendanceStatus.asistio);
    final attendance = FakeAttendanceRepository(AttendanceStats.empty, masses);
    final app = await pumpApp(tester, masses: masses, attendance: attendance);
    await app.go('/misa/m1');
    expect(find.text('Asistió'), findsOneWidget);

    await tester.tap(find.text('No asistí'));
    await tester.pumpAndSettle();
    expect(find.text('No asistió'), findsOneWidget);

    await tester.tap(find.text('Deshacer registro'));
    await tester.pumpAndSettle();
    expect(attendance.calls, ['record:m1:no_asistio', 'clear:m1']);
    expect(find.text('Pendiente'), findsOneWidget);
    endTest();
  });

  testWidgets('un error del servidor se muestra y no cambia el estado', (tester) async {
    final masses = repoWith(testMass('m1'));
    final attendance = FakeAttendanceRepository(AttendanceStats.empty, masses)
      ..failWith = 'No puedes registrar asistencia en esta misa.';
    final app = await pumpApp(tester, masses: masses, attendance: attendance);
    await app.go('/misa/m1');

    await tester.tap(find.text('Asistí'));
    await tester.pumpAndSettle();
    expect(find.text('No puedes registrar asistencia en esta misa.'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
  });

  testWidgets('antes del día de la misa el registro está bloqueado', (tester) async {
    final app = await pumpApp(
      tester,
      masses: repoWith(testMass('m1', at: limaToday(hour: 9, days: 3))),
    );
    await app.go('/misa/m1');
    expect(find.text('El registro se habilita el día de la misa.'), findsOneWidget);
    expect(find.text('Asistí'), findsNothing);
  });

  testWidgets('pasado el plazo de 7 días el registro se cierra', (tester) async {
    final app = await pumpApp(
      tester,
      masses: repoWith(testMass('m1', at: limaToday(hour: 9, days: -10))),
    );
    await app.go('/misa/m1');
    expect(find.textContaining('El plazo para registrar'), findsOneWidget);
    expect(find.text('Asistí'), findsNothing);
  });

  testWidgets('quien no está asignado no ve "Mi asistencia"', (tester) async {
    final app = await pumpApp(
      tester,
      masses: repoWith(testMass('m1'), assigned: false),
    );
    await app.go('/misa/m1');
    expect(find.text('Mi asistencia'), findsNothing);
  });

  testWidgets('"Editar misa" solo para el administrador', (tester) async {
    final acolito = await pumpApp(tester, masses: repoWith(testMass('m1')));
    await acolito.go('/misa/m1');
    expect(find.text('Editar misa'), findsNothing);
  });

  testWidgets('el administrador ve "Editar misa" con los datos cargados', (tester) async {
    final app = await pumpApp(
      tester,
      role: AppRole.admin,
      masses: repoWith(testMass('m1'), assigned: false),
    );
    await app.go('/misa/m1');
    await tester.tap(find.text('Editar misa'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.text('Acólitos asignados (2)'), findsOneWidget);
    expect(find.text('Quitar a un acólito borra su registro de asistencia en esta misa.'),
        findsOneWidget);
  });

  testWidgets('misa eliminada: muestra aviso y permite volver', (tester) async {
    final repo = repoWith(testMass('m1'));
    final app = await pumpApp(tester, masses: repo);
    await app.go('/misa/m1');
    expect(find.text('Vigilia de Todos los Santos'), findsOneWidget);

    await repo.delete('m1');
    await tester.pumpAndSettle();
    expect(find.text('Esta misa ya no existe'), findsOneWidget);
  });

  testWidgets('el detalle cambia en vivo cuando el admin edita la misa', (tester) async {
    final repo = repoWith(testMass('m1'));
    final app = await pumpApp(tester, masses: repo);
    await app.go('/misa/m1');
    expect(find.text('19:00 h'), findsOneWidget);

    await repo.save(MassDraft(
      id: 'm1',
      startsAt: limaToday(hour: 20),
      kind: MassKind.vigilia,
      title: 'Vigilia (editada)',
      location: 'Capilla',
      notes: '',
      acolyteIds: const {'u1'},
    ));
    await tester.pumpAndSettle();
    expect(find.text('Vigilia (editada)'), findsOneWidget);
    expect(find.text('20:00 h'), findsOneWidget);
    expect(find.text('Capilla'), findsOneWidget);
    expect(find.text('Sebastián Rojas'), findsNothing);
  });
}
