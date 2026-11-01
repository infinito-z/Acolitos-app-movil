import 'package:acolitos_app/features/personal_events/domain/personal_event.dart';
import 'package:acolitos_app/features/personal_events/domain/reminder_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

PersonalEvent event({
  required DateTime at,
  ReminderOption reminder = ReminderOption.min15,
  String? location,
  String id = 'e1',
}) =>
    PersonalEvent(
      id: id,
      title: 'Examen',
      startsAt: at,
      reminder: reminder,
      location: location,
    );

void main() {
  final now = DateTime.utc(2026, 11, 1, 12);

  group('reminderFireTime', () {
    test('sin aviso no programa nada', () {
      expect(
        reminderFireTime(
          event(at: DateTime.utc(2026, 11, 2), reminder: ReminderOption.none),
          now: now,
        ),
        isNull,
      );
    });

    test('15 min y 1 hora antes del inicio', () {
      final at = DateTime.utc(2026, 11, 2, 14);
      expect(reminderFireTime(event(at: at), now: now), DateTime.utc(2026, 11, 2, 13, 45));
      expect(
        reminderFireTime(event(at: at, reminder: ReminderOption.hour1), now: now),
        DateTime.utc(2026, 11, 2, 13),
      );
    });

    test('si la hora del aviso ya pasó no se programa', () {
      // Empieza en 10 min y el aviso era 15 min antes.
      final at = now.add(const Duration(minutes: 10));
      expect(reminderFireTime(event(at: at), now: now), isNull);
      // Justo ahora tampoco (no es futuro).
      expect(
        reminderFireTime(event(at: now.add(const Duration(minutes: 15))), now: now),
        isNull,
      );
    });
  });

  group('reminderText', () {
    test('con lugar', () {
      final t = reminderText(event(at: now, location: ' Salón parroquial '));
      expect(t.title, 'Examen');
      expect(t.body, 'Comienza en 15 minutos · Salón parroquial');
    });

    test('sin lugar y a 1 hora', () {
      final t = reminderText(event(at: now, reminder: ReminderOption.hour1));
      expect(t.body, 'Comienza en 1 hora');
    });
  });

  group('stableNotificationId', () {
    test('es determinista, positivo de 31 bits y distinto entre eventos', () {
      const a = '6f1b1c0e-0000-4000-8000-000000000001';
      const b = '6f1b1c0e-0000-4000-8000-000000000002';
      expect(stableNotificationId(a), stableNotificationId(a));
      expect(stableNotificationId(a), isNot(stableNotificationId(b)));
      for (final id in [a, b, '', 'x' * 100]) {
        final n = stableNotificationId(id);
        expect(n, greaterThanOrEqualTo(0));
        expect(n, lessThanOrEqualTo(0x7fffffff));
      }
    });

    test('valor fijo (no cambia entre versiones de Dart)', () {
      // FNV-1a de "abc" = 0x1A47E90B (32 bits); se enmascara a 31 bits.
      expect(stableNotificationId('abc'), 0x1A47E90B & 0x7fffffff);
    });
  });

  group('PersonalEvent.fromJson', () {
    test('mapea recordatorio y lugar nulo', () {
      final e = PersonalEvent.fromJson({
        'id': 'x',
        'title': 'Cumpleaños',
        'starts_at': '2026-11-07T18:00:00+00:00',
        'location': null,
        'reminder_minutes': 60,
      });
      expect(e.reminder, ReminderOption.hour1);
      expect(e.location, isNull);
      expect(e.startsAt, DateTime.utc(2026, 11, 7, 18));
    });

    test('recordatorio nulo = sin aviso', () {
      final e = PersonalEvent.fromJson({
        'id': 'x',
        'title': 'a',
        'starts_at': '2026-11-07T18:00:00Z',
        'reminder_minutes': null,
      });
      expect(e.reminder, ReminderOption.none);
    });
  });
}
