import 'dart:typed_data';

import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_stats.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/profile/domain/profile_details.dart';
import 'package:acolitos_app/features/profile/presentation/edit_contact_sheet.dart';
import 'package:acolitos_app/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

DateTime lima(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h + 5);

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  group('edad y antigüedad', () {
    final now = lima(2026, 11, 1);

    test('cumple años hoy: ya cuenta', () {
      expect(completedYears(DateTime.utc(2012, 11, 1), now: now), 14);
    });

    test('cumple mañana: aún no', () {
      expect(completedYears(DateTime.utc(2012, 11, 2), now: now), 13);
    });

    test('mes posterior: aún no; mes anterior: sí', () {
      expect(completedYears(DateTime.utc(2012, 12, 1), now: now), 13);
      expect(completedYears(DateTime.utc(2012, 10, 31), now: now), 14);
    });

    test('29 de febrero se celebra el 1 de marzo en años no bisiestos', () {
      expect(completedYears(DateTime.utc(2012, 2, 29), now: lima(2026, 2, 28)), 13);
      expect(completedYears(DateTime.utc(2012, 2, 29), now: lima(2026, 3, 1)), 14);
    });

    test('usa el día de Lima: 23:30 en Lima aún es el mismo día', () {
      // 2026-11-02 04:30 UTC = 2026-11-01 23:30 Lima.
      expect(
        completedYears(DateTime.utc(2012, 11, 2), now: DateTime.utc(2026, 11, 2, 4, 30)),
        13,
      );
    });

    test('fecha futura no da años negativos', () {
      expect(completedYears(DateTime.utc(2030, 1, 1), now: now), 0);
    });
  });

  group('teléfono', () {
    test('vacío es válido', () => expect(validatePhone('  '), ''));
    test('acepta formatos comunes', () {
      expect(validatePhone('987 654 321'), '987 654 321');
      expect(validatePhone('+51 987-654-321'), '+51 987-654-321');
    });
    test('rechaza letras y textos muy cortos', () {
      expect(() => validatePhone('abc'), throwsA(anything));
      expect(() => validatePhone('12'), throwsA(anything));
    });
  });

  group('pantalla de perfil', () {
    final today = limaDate(DateTime.now());
    final details = ProfileDetails(
      birthDate: DateTime.utc(today.year - 14, today.month, today.day),
      phone: '987 654 321',
      address: 'Av. Los Olivos 123',
    );

    testWidgets('muestra datos personales, edad y estadísticas', (tester) async {
      final app = await pumpApp(
        tester,
        profileRepo: FakeProfileRepository(details),
        attendance: FakeAttendanceRepository(const AttendanceStats(
          attended: 9,
          missed: 1,
          pending: 0,
          upcoming: 0,
          pct: 90,
        )),
      );
      await app.go('/perfil');

      expect(find.text('Mateo Alonso Quispe Vargas'), findsOneWidget);
      expect(find.text('14 años'), findsOneWidget);
      expect(find.textContaining('20 de febrero de 2021 · '), findsOneWidget);
      expect(find.text('Mayores'), findsWidgets);
      expect(find.text('987 654 321'), findsOneWidget);
      expect(find.text('mateo@correo.pe'), findsOneWidget);
      expect(find.text('Av. Los Olivos 123'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
    });

    testWidgets('el historial reciente lista las últimas 3 misas', (tester) async {
      final masses = FakeMassRepository([
        for (var i = 1; i <= 4; i++)
          MassEntry(
            mass: testMass('m$i', title: 'Misa $i', at: limaToday(days: -i)),
            assigned: true,
            status: AttendanceStatus.asistio,
          ),
      ]);
      final app = await pumpApp(tester, masses: masses);
      await app.go('/perfil');

      expect(find.text('Misa 1'), findsOneWidget);
      expect(find.text('Misa 3'), findsOneWidget);
      expect(find.text('Misa 4'), findsNothing);
    });

    testWidgets('el administrador no ve estadísticas personales', (tester) async {
      final app = await pumpApp(tester, role: AppRole.admin);
      await app.go('/perfil');
      expect(find.text('Misas servidas'), findsNothing);
      expect(find.text('Historial reciente'), findsNothing);
      expect(find.text('Administrador'), findsOneWidget);
    });

    testWidgets('editar contacto guarda y refresca los datos', (tester) async {
      final repo = FakeProfileRepository(details);
      final app = await pumpApp(tester, profileRepo: repo);
      await app.go('/perfil');

      await tester.ensureVisible(find.text('Editar datos de contacto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar datos de contacto'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '912 345 678');
      await tester.enterText(find.byType(TextField).at(1), 'Jr. Lima 45');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(repo.calls, ['contact:912 345 678|Jr. Lima 45']);
      expect(find.text('912 345 678'), findsOneWidget);
      expect(find.text('Jr. Lima 45'), findsOneWidget);
      expect(find.text('Datos de contacto actualizados.'), findsOneWidget);
      endTest();
    });

    testWidgets('un teléfono inválido no se guarda', (tester) async {
      final repo = FakeProfileRepository(details);
      final app = await pumpApp(tester, profileRepo: repo);
      await app.go('/perfil');

      await tester.ensureVisible(find.text('Editar datos de contacto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar datos de contacto'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'no es un número');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(repo.calls, isEmpty);
      expect(find.textContaining('teléfono válido'), findsOneWidget);
    });

    testWidgets('subir foto llama al repositorio con la imagen elegida',
        (tester) async {
      final repo = FakeProfileRepository(details);
      final app = await pumpApp(
        tester,
        profileRepo: repo,
        picker: () async => PickedImage(Uint8List.fromList([1, 2, 3]), 'png'),
      );
      await app.go('/perfil');

      await tester.tap(find.byIcon(LucideIcons.camera));
      await tester.pumpAndSettle();

      expect(repo.calls, ['avatar:3:png']);
      expect(find.text('Foto de perfil actualizada.'), findsOneWidget);
      endTest();
    });

    testWidgets('cancelar el selector no sube nada', (tester) async {
      final repo = FakeProfileRepository(details);
      final app = await pumpApp(tester, profileRepo: repo, picker: () async => null);
      await app.go('/perfil');

      await tester.tap(find.byIcon(LucideIcons.camera));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
    });

    testWidgets('un error al subir la foto se informa', (tester) async {
      final repo = FakeProfileRepository(details)..failWith = 'Usa una imagen JPG, PNG o WebP.';
      final app = await pumpApp(
        tester,
        profileRepo: repo,
        picker: () async => PickedImage(Uint8List(1), 'gif'),
      );
      await app.go('/perfil');

      await tester.tap(find.byIcon(LucideIcons.camera));
      await tester.pumpAndSettle();
      expect(find.text('Usa una imagen JPG, PNG o WebP.'), findsOneWidget);
      endTest();
    });
  });
}
