import 'package:acolitos_app/features/attendance/domain/attendance_history.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_stats.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

RosterRow rosterRow(String id, String first, AttendanceStatus? s) => RosterRow(
      acolyteId: id,
      firstNames: first,
      lastNames: 'Quispe',
      category: AcolyteCategory.mayores,
      status: s,
      yearlyPct: 80,
    );

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  group('Mis asistencias (acólito)', () {
    FakeMassRepository masses() => FakeMassRepository([
          MassEntry(
            mass: testMass('m1', title: 'Misa dominical', at: limaToday(days: -1)),
            assigned: true,
            status: AttendanceStatus.asistio,
          ),
          MassEntry(
            mass: testMass('m2', title: 'Misa de difuntos', at: limaToday(days: -3)),
            assigned: true,
            status: AttendanceStatus.noAsistio,
          ),
          MassEntry(
            mass: testMass('m3', title: 'Vigilia pascual', at: limaToday(days: -20)),
            assigned: true,
          ),
          MassEntry(
            mass: testMass('m4', title: 'Misa futura', at: limaToday(days: 5)),
            assigned: true,
          ),
          MassEntry(
            mass: testMass('m5', title: 'Misa ajena', at: limaToday(days: -2)),
            assigned: false,
          ),
        ]);

    FakeAttendanceRepository attendance() => FakeAttendanceRepository(
          const AttendanceStats(
            attended: 8,
            missed: 2,
            pending: 1,
            upcoming: 1,
            pct: 80,
          ),
        )..monthly = [
            for (final (m, p) in [(7, 60), (8, 70), (9, 90), (10, 100), (11, 50)])
              MonthlyPoint(
                monthStart: DateTime.utc(2026, m),
                attended: p ~/ 10,
                missed: 0,
                pct: p,
              ),
          ];

    testWidgets('muestra resumen, barras e historial sin futuras ni ajenas',
        (tester) async {
      final app = await pumpApp(tester, masses: masses(), attendance: attendance());
      await app.go('/asistencias');

      expect(find.text('Mis asistencias'), findsOneWidget);
      expect(find.text('80%'), findsWidgets);
      expect(find.text('Participación mensual'), findsOneWidget);
      expect(find.text('Jul'), findsOneWidget);
      expect(find.text('Misa dominical'), findsOneWidget);
      expect(find.text('Misa de difuntos'), findsOneWidget);
      expect(find.text('Vigilia pascual'), findsOneWidget);
      expect(find.text('Misa futura'), findsNothing);
      expect(find.text('Misa ajena'), findsNothing);
    });

    testWidgets('filtrar por "No asistió" deja solo esa misa', (tester) async {
      final app = await pumpApp(tester, masses: masses(), attendance: attendance());
      await app.go('/asistencias');

      await tester.tap(find.text('No asistió').first);
      await tester.pumpAndSettle();
      expect(find.text('Misa de difuntos'), findsOneWidget);
      expect(find.text('Misa dominical'), findsNothing);
    });

    testWidgets('filtro sin coincidencias muestra "Sin registros"', (tester) async {
      final only = FakeMassRepository([
        MassEntry(
          mass: testMass('m1', at: limaToday(days: -1)),
          assigned: true,
          status: AttendanceStatus.asistio,
        ),
      ]);
      final app = await pumpApp(tester, masses: only, attendance: attendance());
      await app.go('/asistencias');

      await tester.tap(find.text('Pendientes').last);
      await tester.pumpAndSettle();
      expect(find.text('Sin registros'), findsOneWidget);
    });

    testWidgets('tocar una fila abre el detalle de la misa', (tester) async {
      final app = await pumpApp(tester, masses: masses(), attendance: attendance());
      await app.go('/asistencias');

      await tester.tap(find.text('Misa dominical'));
      await tester.pumpAndSettle();
      expect(find.text('MISA OFICIAL'), findsOneWidget);
    });
  });

  group('Asistencias (administrador)', () {
    FakeMassRepository masses() => FakeMassRepository([
          MassEntry(
            mass: testMass('m1', title: 'Misa dominical', at: limaToday(days: -1)),
            assigned: false,
          ),
          MassEntry(
            mass: testMass('m2', title: 'Misa de difuntos', at: limaToday(days: -3)),
            assigned: false,
          ),
          MassEntry(
            mass: testMass('m3', title: 'Misa futura', at: limaToday(days: 4)),
            assigned: false,
          ),
        ]);

    FakeAttendanceRepository attendance() => FakeAttendanceRepository()
      ..rosters['m1'] = [
        rosterRow('u1', 'Mateo', AttendanceStatus.asistio),
        rosterRow('u2', 'Sebastián', AttendanceStatus.noAsistio),
        rosterRow('u3', 'Valeria', null),
      ]
      ..rosters['m2'] = [rosterRow('u1', 'Mateo', AttendanceStatus.asistio)];

    Future<TestApp> open(
      WidgetTester tester,
      FakeAttendanceRepository att, [
      FakeMassRepository? m,
    ]) async {
      final app = await pumpApp(
        tester,
        role: AppRole.admin,
        masses: m ?? masses(),
        attendance: att,
      );
      await app.go('/asistencias');
      return app;
    }

    testWidgets('lista la misa más reciente con su resumen', (tester) async {
      await open(tester, attendance());

      expect(find.text('Asistencias'), findsWidgets);
      expect(find.text('Mateo Quispe'), findsOneWidget);
      expect(find.text('Sebastián Quispe'), findsOneWidget);
      expect(find.text('Valeria Quispe'), findsOneWidget);
      expect(find.text('1 asistieron'), findsOneWidget);
      expect(find.text('1 faltaron'), findsOneWidget);
      expect(find.text('1 pend.'), findsOneWidget);
      expect(find.text('Mayores · 80% anual'), findsNWidgets(3));
    });

    testWidgets('cambiar de misa carga su roster', (tester) async {
      await open(tester, attendance());

      await tester.tap(find.text('Misa de difuntos'));
      await tester.pumpAndSettle();
      expect(find.text('Mateo Quispe'), findsOneWidget);
      expect(find.text('Valeria Quispe'), findsNothing);
    });

    testWidgets('corregir la asistencia de un acólito pendiente', (tester) async {
      final att = attendance();
      await open(tester, att);

      await tester.tap(find.text('Valeria Quispe'));
      await tester.pumpAndSettle();
      expect(find.text('Corregir asistencia'), findsOneWidget);

      await tester.tap(find.text('Asistió').last);
      await tester.pumpAndSettle();

      expect(att.calls, ['set:m1:u3:asistio']);
      expect(find.text('2 asistieron'), findsOneWidget);
      expect(find.text('0 pend.'), findsOneWidget);
      expect(find.text('Asistencia de Valeria corregida.'), findsOneWidget);
      endTest();
    });

    testWidgets('quitar el registro lo deja pendiente', (tester) async {
      final att = attendance();
      await open(tester, att);

      await tester.tap(find.text('Mateo Quispe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pendiente (quitar registro)'));
      await tester.pumpAndSettle();

      expect(att.calls, ['set:m1:u1:pendiente']);
      expect(find.text('0 asistieron'), findsOneWidget);
      expect(find.text('2 pend.'), findsOneWidget);
      endTest();
    });

    testWidgets('un error del servidor se muestra y la hoja sigue abierta',
        (tester) async {
      final att = attendance()
        ..failWith = 'No tienes permiso para realizar esta acción.';
      await open(tester, att);

      await tester.tap(find.text('Valeria Quispe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No asistió').last);
      await tester.pumpAndSettle();

      expect(find.text('No tienes permiso para realizar esta acción.'),
          findsOneWidget);
      expect(find.text('Corregir asistencia'), findsOneWidget);
    });

    testWidgets('elegir el estado actual no escribe nada', (tester) async {
      final att = attendance();
      await open(tester, att);

      await tester.tap(find.text('Mateo Quispe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asistió').last);
      await tester.pumpAndSettle();
      expect(att.calls, isEmpty);
    });

    testWidgets('sin misas realizadas muestra estado vacío', (tester) async {
      await open(tester, FakeAttendanceRepository(), FakeMassRepository());
      expect(find.text('Aún no hay misas realizadas'), findsOneWidget);
    });
  });
}
