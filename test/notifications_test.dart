import 'package:acolitos_app/core/utils/date_fmt.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/notifications/domain/app_notification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

DateTime lima(int y, int m, int d, [int h = 12, int min = 0]) =>
    DateTime.utc(y, m, d, h + 5, min);

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  group('lógica', () {
    test('timeAgo: minutos, horas, ayer y fecha', () {
      final now = lima(2026, 11, 1, 15);
      expect(timeAgo(now.subtract(const Duration(seconds: 20)), now: now), 'Ahora');
      expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), 'hace 5 min');
      expect(timeAgo(lima(2026, 11, 1, 12), now: now), 'hace 3 h');
      expect(timeAgo(lima(2026, 10, 31, 20), now: now), 'Ayer');
      expect(timeAgo(lima(2026, 10, 28, 10), now: now), 'mié 28 oct');
    });

    test('newlyArrived ignora la primera carga y las ya leídas', () {
      final a = testNotification('a');
      final b = testNotification('b');
      final c = testNotification('c', read: true);
      expect(newlyArrived(null, [a, b]), isEmpty);
      expect(newlyArrived([a], [b, a]).map((n) => n.id), ['b']);
      expect(newlyArrived([a], [c, a]), isEmpty);
    });

    test('desde JSON con tipo desconocido cae en aviso', () {
      final n = AppNotification.fromJson({
        'id': 'x',
        'type': 'otro',
        'title': 't',
        'body': null,
        'created_at': '2026-11-01T10:00:00Z',
        'read_at': null,
        'mass_id': null,
        'announcement_id': null,
      });
      expect(n.type, NotificationType.announcement);
      expect(n.body, '');
      expect(n.isUnread, isTrue);
    });
  });

  group('campana en Inicio', () {
    testWidgets('sin no leídas no muestra badge', (tester) async {
      await pumpApp(
        tester,
        notifications: FakeNotificationRepository([testNotification('a', read: true)]),
      );
      expect(find.byKey(const ValueKey('bell-badge')), findsNothing);
    });

    testWidgets('muestra el número de no leídas y 9+ si son muchas', (tester) async {
      await pumpApp(
        tester,
        notifications: FakeNotificationRepository([
          for (var i = 0; i < 3; i++) testNotification('n$i'),
        ]),
      );
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('más de 9 se muestra como 9+', (tester) async {
      await pumpApp(
        tester,
        notifications: FakeNotificationRepository([
          for (var i = 0; i < 12; i++) testNotification('n$i'),
        ]),
      );
      expect(find.text('9+'), findsOneWidget);
    });

    testWidgets('tocar la campana abre la lista', (tester) async {
      await pumpApp(
        tester,
        notifications: FakeNotificationRepository([testNotification('a')]),
      );
      await tester.tap(find.byIcon(LucideIcons.bell));
      await tester.pumpAndSettle();
      expect(find.text('Notificaciones'), findsOneWidget);
      expect(find.text('Retiro de acólitos'), findsOneWidget);
    });
  });

  group('pantalla de notificaciones', () {
    testWidgets('lista con no leídas resaltadas y contador', (tester) async {
      final app = await pumpApp(
        tester,
        notifications: FakeNotificationRepository([
          testNotification('a', title: 'Nueva misa asignada', type: NotificationType.assigned),
          testNotification('b', title: 'Aviso viejo', read: true),
        ]),
      );
      await app.go('/notificaciones');
      expect(find.text('1 sin leer'), findsOneWidget);
      expect(find.text('Nueva misa asignada'), findsOneWidget);
      expect(find.text('Aviso viejo'), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot')), findsOneWidget);
    });

    testWidgets('vacío muestra mensaje y "Estás al día"', (tester) async {
      final app = await pumpApp(tester);
      await app.go('/notificaciones');
      expect(find.text('Sin notificaciones'), findsOneWidget);
      expect(find.text('Estás al día'), findsOneWidget);
    });

    testWidgets('marcar todas deja el contador en cero', (tester) async {
      final repo = FakeNotificationRepository([
        testNotification('a'),
        testNotification('b'),
      ]);
      final app = await pumpApp(tester, notifications: repo);
      await app.go('/notificaciones');
      await tester.tap(find.text('Marcar todas'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['readAll']);
      expect(find.text('Estás al día'), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    });

    testWidgets('tocar una de misa la marca leída y abre la misa', (tester) async {
      final masses = FakeMassRepository([
        MassEntry(
          mass: testMass('m1', title: 'Vigilia de Todos los Santos'),
          assigned: true,
        ),
      ]);
      final repo = FakeNotificationRepository([
        testNotification('a',
            type: NotificationType.assigned, title: 'Nueva misa asignada', massId: 'm1'),
      ]);
      final app = await pumpApp(tester, masses: masses, notifications: repo);
      await app.go('/notificaciones');
      await tester.tap(find.text('Nueva misa asignada'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['read:a']);
      expect(find.text('MISA OFICIAL'), findsOneWidget);
    });

    testWidgets('una cancelada (sin misa) solo se marca leída', (tester) async {
      final repo = FakeNotificationRepository([
        testNotification('a', type: NotificationType.massCancelled, title: 'Misa cancelada'),
      ]);
      final app = await pumpApp(tester, notifications: repo);
      await app.go('/notificaciones');
      await tester.tap(find.text('Misa cancelada'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['read:a']);
      expect(find.text('Notificaciones'), findsOneWidget);
    });

    testWidgets('deslizar descarta la notificación', (tester) async {
      final repo = FakeNotificationRepository([testNotification('a', title: 'Para borrar')]);
      final app = await pumpApp(tester, notifications: repo);
      await app.go('/notificaciones');
      await tester.drag(find.text('Para borrar'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(repo.calls, ['delete:a']);
      expect(find.text('Para borrar'), findsNothing);
    });

    testWidgets('un error del servidor se informa con un toast', (tester) async {
      final repo = FakeNotificationRepository([testNotification('a')])
        ..failWith = 'No tienes permiso para realizar esta acción.';
      final app = await pumpApp(tester, notifications: repo);
      await app.go('/notificaciones');
      await tester.tap(find.text('Marcar todas'));
      await tester.pumpAndSettle();
      expect(find.text('No tienes permiso para realizar esta acción.'), findsOneWidget);
      endTest();
    });
  });

  group('tiempo real', () {
    testWidgets('una notificación nueva sube el badge y avisa con un toast',
        (tester) async {
      final repo = FakeNotificationRepository([testNotification('a', read: true)]);
      await pumpApp(tester, notifications: repo);
      expect(find.byKey(const ValueKey('bell-badge')), findsNothing);

      repo.push(testNotification('b', title: 'Misa actualizada'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('bell-badge')), findsOneWidget);
      expect(find.text('Misa actualizada'), findsOneWidget); // toast
      endTest();
    });

    testWidgets('las ya existentes al abrir no disparan toast', (tester) async {
      await pumpApp(
        tester,
        notifications: FakeNotificationRepository([testNotification('a', title: 'Vieja')]),
      );
      expect(find.text('Vieja'), findsNothing);
    });
  });
}
