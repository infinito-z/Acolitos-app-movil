import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/features/announcements/domain/announcement.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_stats.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'support/fake_auth_repository.dart';
import 'support/fakes.dart';

Future<void> pumpHome(
  WidgetTester tester, {
  AppRole role = AppRole.acolito,
  List<MassEntry> masses = const [],
  FakeAnnouncementRepository? announcements,
  AttendanceStats stats = AttendanceStats.empty,
}) async {
  tester.view.physicalSize = const Size(410 * 2, 900 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(
        auth: FakeAuthRepository(session: true, profile: testProfile(role: role)),
        announcements: announcements,
        masses: FakeMassRepository(masses),
        attendance: FakeAttendanceRepository(stats),
      ),
      child: const AcolitosApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('saludo, kicker de la parroquia y estado vacío', (tester) async {
    await pumpHome(tester);
    expect(find.text('Hola, Mateo'), findsOneWidget);
    expect(find.text('PARROQUIA SAN JUAN MACÍAS'), findsOneWidget);
    expect(find.text('Sin misas próximas'), findsOneWidget);
    expect(find.text('Sin avisos por ahora'), findsOneWidget);
    expect(find.text('Panel de administración'), findsNothing);
  });

  testWidgets('misa de hoy con ventana abierta: Registrar asistencia',
      (tester) async {
    await pumpHome(
      tester,
      masses: [MassEntry(mass: testMass('m1'), assigned: true)],
      stats: const AttendanceStats(
          attended: 5, missed: 1, pending: 0, upcoming: 8, pct: 83),
    );
    expect(find.text('TU PRÓXIMA MISA'), findsOneWidget);
    expect(find.text('Vigilia de Todos los Santos'), findsWidgets);
    expect(find.text('Hoy · 19:00'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Registrar asistencia'), findsOneWidget);
    // Estadísticas personales.
    expect(find.text('5'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);
  });

  testWidgets('misa futura: solo Ver detalle', (tester) async {
    await pumpHome(
      tester,
      masses: [
        MassEntry(mass: testMass('m2', at: limaToday(hour: 9, days: 3)), assigned: true),
      ],
    );
    expect(find.text('Ver detalle'), findsOneWidget);
    expect(find.text('Registrar asistencia'), findsNothing);
  });

  testWidgets('la misa de hoy ya registrada pasa a la siguiente', (tester) async {
    await pumpHome(
      tester,
      masses: [
        MassEntry(
          mass: testMass('hoy', title: 'Misa de hoy'),
          assigned: true,
          status: AttendanceStatus.asistio,
        ),
        MassEntry(
          mass: testMass('man', title: 'Misa de mañana', at: limaToday(hour: 9, days: 1)),
          assigned: true,
        ),
      ],
    );
    expect(find.text('Mañana · 09:00'), findsOneWidget);
    expect(find.text('Ver detalle'), findsOneWidget);
  });

  testWidgets('el acólito no ve misas a las que no está asignado', (tester) async {
    await pumpHome(
      tester,
      masses: [MassEntry(mass: testMass('x'), assigned: false)],
    );
    expect(find.text('Sin misas próximas'), findsOneWidget);
  });

  testWidgets('el administrador ve todas las misas y el acceso al panel',
      (tester) async {
    await pumpHome(
      tester,
      role: AppRole.admin,
      masses: [MassEntry(mass: testMass('x'), assigned: false)],
    );
    expect(find.text('PRÓXIMA MISA'), findsOneWidget);
    expect(find.text('Panel de administración'), findsOneWidget);
    // El admin no tiene estadísticas personales.
    expect(find.text('Tu asistencia'), findsNothing);
  });

  testWidgets('aviso fijado arriba; los demás se expanden al tocar',
      (tester) async {
    await pumpHome(
      tester,
      announcements: FakeAnnouncementRepository([
        testAnnouncement('p', title: 'Vigilia: llegar a las 18:15', body: 'Alba limpia.', pinned: true),
        testAnnouncement('n', title: 'Retiro de acólitos', body: 'Salida 7:30 am.'),
      ]),
    );
    expect(find.text('Vigilia: llegar a las 18:15'), findsOneWidget);
    expect(find.text('Alba limpia.'), findsOneWidget);
    expect(find.text('Retiro de acólitos'), findsOneWidget);
    expect(find.text('Salida 7:30 am.'), findsNothing);

    await tester.ensureVisible(find.byIcon(LucideIcons.chevronDown));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.chevronDown));
    await tester.pumpAndSettle();
    expect(find.text('Salida 7:30 am.'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(LucideIcons.chevronUp));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.chevronUp));
    await tester.pumpAndSettle();
    expect(find.text('Salida 7:30 am.'), findsNothing);
  });

  testWidgets('un aviso nuevo aparece sin recargar (tiempo real)', (tester) async {
    final repo = FakeAnnouncementRepository();
    await pumpHome(tester, announcements: repo);
    expect(find.text('Sin avisos por ahora'), findsOneWidget);

    await repo.create(const AnnouncementDraft(
      category: AnnouncementCategory.noticia,
      title: 'Misa de acción de gracias',
      body: 'Domingo 9:00.',
      pinned: false,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sin avisos por ahora'), findsNothing);
    expect(find.text('Misa de acción de gracias'), findsOneWidget);
  });
}
