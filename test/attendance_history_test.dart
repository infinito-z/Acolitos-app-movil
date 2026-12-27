import 'package:acolitos_app/features/attendance/domain/attendance_history.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime lima(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime.utc(y, m, d, h + 5, min);

MassEntry entry(
  String id,
  DateTime at, {
  bool assigned = true,
  AttendanceStatus? status,
}) =>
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

RosterRow row(String id, AttendanceStatus? s) => RosterRow(
      acolyteId: id,
      firstNames: 'Ana María',
      lastNames: 'Pérez Soto',
      category: AcolyteCategory.mayores,
      status: s,
      yearlyPct: 80,
    );

void main() {
  final now = lima(2026, 10, 31, 10);

  group('historial personal', () {
    final all = [
      entry('futura', lima(2026, 11, 2, 9)),
      entry('hoy', lima(2026, 10, 31, 19)),
      entry('ayer', lima(2026, 10, 30, 19), status: AttendanceStatus.asistio),
      entry('vieja', lima(2026, 10, 1, 19), status: AttendanceStatus.noAsistio),
      entry('ajena', lima(2026, 10, 20, 19), assigned: false),
    ];

    test('solo asignadas cuyo día ya llegó, recientes primero', () {
      final ids = attendanceHistory(all, now: now).map((e) => e.mass.id);
      expect(ids, ['hoy', 'ayer', 'vieja']);
    });

    test('una misa de hoy a las 19:00 ya cuenta aunque falten horas', () {
      expect(attendanceHistory(all, now: now).first.mass.id, 'hoy');
    });

    test('filtros por estado', () {
      List<String> ids(HistoryFilter f) => attendanceHistory(all, filter: f, now: now)
          .map((e) => e.mass.id)
          .toList();
      expect(ids(HistoryFilter.asistio), ['ayer']);
      expect(ids(HistoryFilter.noAsistio), ['vieja']);
      expect(ids(HistoryFilter.pendiente), ['hoy']);
    });
  });

  group('misas del roster', () {
    test('solo hasta hoy, recientes primero y con tope', () {
      final masses = [
        for (var d = 1; d <= 12; d++) entry('m$d', lima(2026, 10, d, 19)).mass,
        entry('futura', lima(2026, 11, 3, 9)).mass,
      ];
      final list = rosterMasses(masses, now: now);
      expect(list.length, 7);
      expect(list.first.id, 'm12');
      expect(list.any((m) => m.id == 'futura'), isFalse);
    });
  });

  group('resumen del roster', () {
    test('cuenta por estado y reparte la barra', () {
      final s = RosterSummary.of([
        row('a', AttendanceStatus.asistio),
        row('b', AttendanceStatus.asistio),
        row('c', AttendanceStatus.noAsistio),
        row('d', null),
      ]);
      expect((s.attended, s.missed, s.pending, s.total), (2, 1, 1, 4));
      expect(s.attendedShare, 0.5);
      expect(s.missedShare + s.pendingShare, 0.5);
    });

    test('vacío no divide entre cero', () {
      final s = RosterSummary.of(const []);
      expect(s.total, 0);
      expect(s.attendedShare, 0);
    });
  });

  group('modelos desde JSON', () {
    test('fila de roster con estado nulo = pendiente', () {
      final r = RosterRow.fromJson({
        'acolyte_id': 'u1',
        'first_names': 'Ana María',
        'last_names': 'Pérez Soto',
        'category': 'mayores',
        'status': null,
        'yearly_pct': 75,
      });
      expect(r.status, isNull);
      expect(r.initials, 'AP');
      expect(r.category, AcolyteCategory.mayores);
    });

    test('punto mensual toma año y mes de la fecha', () {
      final p = MonthlyPoint.fromJson({
        'month_start': '2026-10-01',
        'attended': 3,
        'missed': 1,
        'pct': 75,
      });
      expect(p.monthStart, DateTime.utc(2026, 10));
      expect(p.pct, 75);
    });
  });
}
