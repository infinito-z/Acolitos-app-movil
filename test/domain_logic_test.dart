import 'package:acolitos_app/core/utils/date_fmt.dart';
import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_window.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/masses/domain/mass_selectors.dart';
import 'package:flutter_test/flutter_test.dart';

// Lima = UTC-5. Misa: sábado 31 oct 2026, 19:00 Lima = 2026-11-01 00:00 UTC.
final massStart = DateTime.utc(2026, 11, 1, 0, 0);

DateTime lima(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime.utc(y, m, d, h + 5, min);

void main() {
  group('zona Lima', () {
    test('conversión y fecha de pared', () {
      expect(toLima(massStart), DateTime.utc(2026, 10, 31, 19));
      expect(limaDate(massStart), DateTime.utc(2026, 10, 31));
    });

    test('inicio de hoy en Lima ignora la hora UTC', () {
      // 02:00 UTC del 1-nov sigue siendo 31-oct en Lima (21:00).
      expect(
        startOfTodayLimaUtc(DateTime.utc(2026, 11, 1, 2)),
        DateTime.utc(2026, 10, 31, 5),
      );
    });

    test('días entre fechas cuenta días calendario de Lima', () {
      expect(limaDaysBetween(lima(2026, 10, 31, 23, 59), lima(2026, 11, 1, 0, 1)), 1);
      expect(limaDaysBetween(lima(2026, 10, 31, 0), lima(2026, 10, 31, 23, 59)), 0);
    });
  });

  group('formatos', () {
    test('día corto, largo, mes y hora', () {
      expect(dayShort(massStart), 'sáb 31 oct');
      expect(dayLong(massStart), 'Sábado 31 de octubre');
      expect(monthAbbr(massStart), 'OCT');
      expect(dayOfMonth(massStart), 31);
      expect(timeHm(massStart), '19:00');
    });

    test('hoy / mañana / fecha', () {
      final now = lima(2026, 10, 31, 10);
      expect(relativeWhen(massStart, now: now), 'Hoy · 19:00');
      expect(relativeWhen(lima(2026, 11, 1, 9), now: now), 'Mañana · 09:00');
      expect(relativeWhen(lima(2026, 11, 8, 9), now: now), 'dom 8 nov · 09:00');
    });
  });

  group('ventana de asistencia (día de la misa + 7 días, Lima)', () {
    test('bloqueada hasta el día de la misa', () {
      final now = lima(2026, 10, 30, 23, 59);
      expect(isAttendanceWindowOpen(massStart, now: now), isFalse);
      expect(isAttendanceNotYetOpen(massStart, now: now), isTrue);
    });

    test('abre a las 00:00 del día de la misa (aunque sea antes de la hora)', () {
      expect(isAttendanceWindowOpen(massStart, now: lima(2026, 10, 31, 0, 0)), isTrue);
      expect(isAttendanceWindowOpen(massStart, now: lima(2026, 10, 31, 8)), isTrue);
    });

    test('sigue abierta hasta el día +7 y cierra a medianoche', () {
      expect(isAttendanceWindowOpen(massStart, now: lima(2026, 11, 7, 23, 59)), isTrue);
      expect(isAttendanceWindowOpen(massStart, now: lima(2026, 11, 8, 0, 0)), isFalse);
    });
  });

  group('selección de misas', () {
    MassEntry entry(String id, DateTime at,
            {bool assigned = true, AttendanceStatus? status}) =>
        MassEntry(
          mass: Mass(
            id: id,
            startsAt: at,
            kind: MassKind.dominical,
            title: id,
            location: 'Templo',
          ),
          assigned: assigned,
          status: status,
        );

    final now = lima(2026, 10, 31, 10);

    test('el acólito solo ve las suyas; el admin ve todas', () {
      final all = [
        entry('a', lima(2026, 10, 31, 19)),
        entry('b', lima(2026, 11, 1, 9), assigned: false),
      ];
      expect(visibleMasses(all, isAdmin: false).map((e) => e.mass.id), ['a']);
      expect(visibleMasses(all, isAdmin: true).map((e) => e.mass.id), ['a', 'b']);
    });

    test('la de hoy ya registrada se salta; otra día registrada no', () {
      final all = [
        entry('hoy', lima(2026, 10, 31, 9), status: AttendanceStatus.asistio),
        entry('man', lima(2026, 11, 1, 9)),
      ];
      expect(nextMass(all, now: now)?.mass.id, 'man');

      final futuraRegistrada = [
        entry('man', lima(2026, 11, 1, 9), status: AttendanceStatus.asistio),
      ];
      expect(nextMass(futuraRegistrada, now: now)?.mass.id, 'man');
    });

    test('sin misas devuelve null', () {
      expect(nextMass(const [], now: now), isNull);
    });
  });
}
