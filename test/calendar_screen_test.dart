import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/masses/domain/calendar_grid.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/masses/presentation/calendar_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  final today = limaDate(DateTime.now());
  final monthLabel = '${monthNames[today.month - 1]} ${today.year}';

  testWidgets('muestra el mes actual y las misas de hoy con su estado', (tester) async {
    final app = await pumpApp(
      tester,
      masses: FakeMassRepository([
        MassEntry(mass: testMass('hoy', title: 'Misa de hoy'), assigned: true),
        MassEntry(
          mass: testMass('otra', title: 'Misa ajena', at: limaToday(hour: 8)),
          assigned: false,
        ),
      ]),
    );
    await app.go('/calendario');

    expect(find.text(monthLabel), findsOneWidget);
    expect(find.text('Misa de hoy'), findsOneWidget);
    expect(find.text('Misa ajena'), findsOneWidget);
    // El estado solo aparece en la misa a la que estoy asignado.
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Misa oficial'), findsOneWidget); // leyenda
  });

  testWidgets('día sin misas muestra el estado vacío', (tester) async {
    final app = await pumpApp(tester, masses: FakeMassRepository());
    await app.go('/calendario');
    expect(find.text('Sin misas este día'), findsOneWidget);
  });

  testWidgets('seleccionar un día cambia la lista; las flechas cambian de mes',
      (tester) async {
    final app = await pumpApp(
      tester,
      masses: FakeMassRepository([
        MassEntry(mass: testMass('hoy', title: 'Misa de hoy'), assigned: true),
        MassEntry(
          mass: testMass('futura', title: 'Misa futura', at: limaToday(hour: 9, days: 2)),
          assigned: true,
        ),
      ]),
    );
    await app.go('/calendario');
    expect(find.text('Misa futura'), findsNothing);

    app.container
        .read(calendarControllerProvider.notifier)
        .jumpTo(today.add(const Duration(days: 2)));
    await tester.pumpAndSettle();
    expect(find.text('Misa futura'), findsOneWidget);
    expect(find.text('Misa de hoy'), findsNothing);

    // Las flechas mueven el mes visible sin perder la selección.
    app.container.read(calendarControllerProvider.notifier).jumpTo(today);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();
    final prev = DateTime.utc(today.year, today.month - 1, 1);
    expect(find.text('${monthNames[prev.month - 1]} ${prev.year}'), findsOneWidget);
    await tester.tap(find.byTooltip('Mes siguiente'));
    await tester.pumpAndSettle();
    expect(find.text(monthLabel), findsOneWidget);
  });

  testWidgets('tocar un día de la cuadrícula lo selecciona', (tester) async {
    final app = await pumpApp(
      tester,
      masses: FakeMassRepository([
        MassEntry(mass: testMass('hoy', title: 'Misa de hoy'), assigned: true),
      ]),
    );
    await app.go('/calendario');
    expect(find.text('Misa de hoy'), findsOneWidget);

    // Un día del mes visible distinto de hoy (el 15 o el 14).
    final other = today.day == 15 ? 14 : 15;
    await tester.tap(find.text('$other').first);
    await tester.pumpAndSettle();
    expect(app.container.read(calendarControllerProvider).selected.day, other);
    expect(find.text('Misa de hoy'), findsNothing);
    expect(find.text('Sin misas este día'), findsOneWidget);
  });

  testWidgets('una misa nueva del admin aparece sin recargar', (tester) async {
    final repo = FakeMassRepository();
    final app = await pumpApp(tester, masses: repo);
    await app.go('/calendario');
    expect(find.text('Sin misas este día'), findsOneWidget);

    await repo.save(MassDraft(
      startsAt: limaToday(hour: 19),
      kind: MassKind.vigilia,
      title: 'Vigilia nueva',
      location: 'Templo',
      notes: '',
      acolyteIds: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.text('Vigilia nueva'), findsOneWidget);
    expect(find.text('Sin misas este día'), findsNothing);
  });

  testWidgets('tocar una misa abre su detalle', (tester) async {
    final app = await pumpApp(
      tester,
      masses: FakeMassRepository([
        MassEntry(mass: testMass('hoy', title: 'Misa de hoy'), assigned: true),
      ]),
    );
    await app.go('/calendario');
    await tester.tap(find.text('Misa de hoy'));
    await tester.pumpAndSettle();
    expect(find.text('MISA OFICIAL'), findsOneWidget);
    endTest();
  });
}
