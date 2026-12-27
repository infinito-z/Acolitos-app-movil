import 'package:acolitos_app/features/admin/domain/admin_models.dart';
import 'package:acolitos_app/features/admin/presentation/acolyte_form_sheet.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_history.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

AcolyteDraft draft({
  String email = 'a@b.pe',
  String first = 'Ana',
  String last = 'Soto',
  DateTime? joined,
  DateTime? birth,
}) =>
    AcolyteDraft(
      email: email,
      firstNames: first,
      lastNames: last,
      category: AcolyteCategory.menores,
      joinedOn: joined ?? DateTime.utc(2024, 3, 1),
      birthDate: birth,
    );

Finder get sheetFields =>
    find.descendant(of: find.byType(AcolyteSheet), matching: find.byType(TextField));

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  group('validación del formulario', () {
    test('un borrador correcto pasa', () {
      validateAcolyteDraft(draft(birth: DateTime.utc(2012, 5, 5)), inviting: true);
    });

    test('correo inválido solo importa al invitar', () {
      expect(() => validateAcolyteDraft(draft(email: 'x'), inviting: true),
          throwsA(anything));
      validateAcolyteDraft(draft(email: ''), inviting: false);
    });

    test('nombres y apellidos son obligatorios', () {
      expect(() => validateAcolyteDraft(draft(first: ' '), inviting: false),
          throwsA(anything));
      expect(() => validateAcolyteDraft(draft(last: ''), inviting: false),
          throwsA(anything));
    });

    test('ingreso futuro y nacimiento posterior al ingreso fallan', () {
      expect(
        () => validateAcolyteDraft(
          draft(joined: DateTime.now().add(const Duration(days: 5))),
          inviting: false,
        ),
        throwsA(anything),
      );
      expect(
        () => validateAcolyteDraft(
          draft(birth: DateTime.utc(2025, 1, 1)),
          inviting: false,
        ),
        throwsA(anything),
      );
    });
  });

  group('panel de administración', () {
    testWidgets('muestra los KPIs y la participación del grupo', (tester) async {
      final admin = FakeAdminRepository(
        kpisValue: const AdminKpis(
          activeAcolytes: 24,
          avgAttendance: 87,
          massesThisMonth: 12,
          announcements: 5,
        ),
      )..monthly = [
          MonthlyPoint(
            monthStart: DateTime.utc(2026, 10),
            attended: 8,
            missed: 2,
            pct: 80,
          ),
        ];
      final app = await pumpApp(tester, role: AppRole.admin, admin: admin);
      await app.go('/admin');

      expect(find.text('24'), findsOneWidget);
      expect(find.text('87%'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Participación del grupo'), findsOneWidget);
      expect(find.text('Oct'), findsOneWidget);
    });
  });

  group('gestión de acólitos', () {
    FakeAdminRepository repo() => FakeAdminRepository(records: [
          testRecord('u1', 'Mateo', category: AcolyteCategory.mayores),
          testRecord('u2', 'Valeria'),
          testRecord('u3', 'Sebastián', active: false),
        ]);

    Future<void> open(WidgetTester tester, FakeAdminRepository admin) async {
      final app = await pumpApp(tester, role: AppRole.admin, admin: admin);
      await app.go('/admin/acolitos');
    }

    testWidgets('lista todos y marca los inactivos', (tester) async {
      await open(tester, repo());
      expect(find.text('Mateo Quispe'), findsOneWidget);
      expect(find.text('Valeria Quispe'), findsOneWidget);
      expect(find.text('Sebastián Quispe'), findsOneWidget);
      expect(find.text('Inactivo'), findsOneWidget);
      expect(find.text('2 activos'), findsOneWidget);
    });

    testWidgets('la búsqueda filtra por nombre', (tester) async {
      await open(tester, repo());
      await tester.enterText(find.byType(TextField), 'vale');
      await tester.pumpAndSettle();
      expect(find.text('Valeria Quispe'), findsOneWidget);
      expect(find.text('Mateo Quispe'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Sin resultados'), findsOneWidget);
    });

    testWidgets('invitar envía correo, nombres y categoría', (tester) async {
      final admin = repo();
      await open(tester, admin);

      await tester.tap(find.text('Invitar nuevo acólito'));
      await tester.pumpAndSettle();
      final fields = sheetFields;
      await tester.enterText(fields.at(0), 'ana@correo.pe');
      await tester.enterText(fields.at(1), 'Ana María');
      await tester.enterText(fields.at(2), 'Soto Ruiz');
      await tester.tap(find.descendant(
          of: find.byType(AcolyteSheet), matching: find.text('Mayores')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar invitación'));
      await tester.pumpAndSettle();

      expect(admin.calls, ['invite:ana@correo.pe:Ana María:mayores']);
      expect(find.textContaining('Invitación enviada'), findsOneWidget);
      endTest();
    });

    testWidgets('invitar con correo inválido muestra el error y no envía',
        (tester) async {
      final admin = repo();
      await open(tester, admin);

      await tester.tap(find.text('Invitar nuevo acólito'));
      await tester.pumpAndSettle();
      await tester.enterText(sheetFields.at(0), 'no-es-correo');
      await tester.enterText(sheetFields.at(1), 'Ana');
      await tester.enterText(sheetFields.at(2), 'Soto');
      await tester.tap(find.text('Enviar invitación'));
      await tester.pumpAndSettle();

      expect(find.text('Ingresa un correo válido.'), findsOneWidget);
      expect(admin.calls, isEmpty);
    });

    testWidgets('un error del servidor se muestra en la hoja', (tester) async {
      final admin = repo()..failWith = 'Ya existe una cuenta con ese correo.';
      await open(tester, admin);

      await tester.tap(find.text('Invitar nuevo acólito'));
      await tester.pumpAndSettle();
      await tester.enterText(sheetFields.at(0), 'ana@correo.pe');
      await tester.enterText(sheetFields.at(1), 'Ana');
      await tester.enterText(sheetFields.at(2), 'Soto');
      await tester.tap(find.text('Enviar invitación'));
      await tester.pumpAndSettle();

      expect(find.text('Ya existe una cuenta con ese correo.'), findsOneWidget);
    });

    testWidgets('editar cambia nombre y categoría', (tester) async {
      final admin = repo();
      await open(tester, admin);

      await tester.tap(find.text('Valeria Quispe'));
      await tester.pumpAndSettle();
      expect(find.text('Editar acólito'), findsOneWidget);
      await tester.enterText(sheetFields.at(0), 'Valeria Isabel');
      await tester.tap(find.text('Intermedios'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(admin.calls, ['update:u2:Valeria Isabel:intermedios:activo']);
      expect(find.text('Valeria Isabel Quispe'), findsOneWidget);
      expect(find.text('Datos del acólito actualizados.'), findsOneWidget);
      endTest();
    });

    testWidgets('desactivar una cuenta la marca como inactiva', (tester) async {
      final admin = repo();
      await open(tester, admin);

      await tester.tap(find.text('Valeria Quispe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cuenta activa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(admin.calls, ['update:u2:Valeria:menores:inactivo']);
      expect(find.text('Inactivo'), findsNWidgets(2));
      endTest();
    });

    testWidgets('el admin no puede desactivarse a sí mismo', (tester) async {
      final admin = FakeAdminRepository(records: [
        AcolyteRecord(
          id: 'user-1',
          firstNames: 'Mateo Alonso',
          lastNames: 'Quispe Vargas',
          category: AcolyteCategory.mayores,
          role: AppRole.admin,
          joinedOn: DateTime.utc(2021, 2, 20),
          isActive: true,
        ),
      ]);
      await open(tester, admin);

      await tester.tap(find.text('Mateo Alonso Quispe Vargas'));
      await tester.pumpAndSettle();
      expect(find.text('Editar acólito'), findsOneWidget);
      expect(find.text('Cuenta activa'), findsNothing);
    });

    testWidgets('sin acólitos muestra estado vacío', (tester) async {
      await open(tester, FakeAdminRepository());
      expect(find.text('Sin resultados'), findsOneWidget);
    });
  });
}
