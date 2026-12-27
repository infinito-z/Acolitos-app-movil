import 'package:acolitos_app/features/masses/domain/calendar_grid.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:flutter_test/flutter_test.dart';

MassEntry entry(String id, DateTime at) => MassEntry(
      mass: Mass(
        id: id,
        startsAt: at,
        kind: MassKind.dominical,
        title: id,
        location: 'Templo',
      ),
      assigned: true,
    );

void main() {
  group('buildMonthGrid (semana empieza en lunes)', () {
    test('octubre 2026: empieza jueves, 35 celdas', () {
      final g = buildMonthGrid(2026, 10);
      expect(g.length, 35);
      expect(g.first.date, DateTime.utc(2026, 9, 28)); // lunes anterior
      expect(g.first.inMonth, isFalse);
      expect(g[3].date, DateTime.utc(2026, 10, 1));
      expect(g[3].inMonth, isTrue);
      expect(g.last.date, DateTime.utc(2026, 11, 1));
    });

    test('noviembre 2026: empieza domingo, necesita 6 filas (42)', () {
      final g = buildMonthGrid(2026, 11);
      expect(g.length, 42);
      expect(g.first.date, DateTime.utc(2026, 10, 26));
      expect(g[6].date, DateTime.utc(2026, 11, 1));
      expect(g.where((c) => c.inMonth).length, 30);
      expect(g.last.date, DateTime.utc(2026, 12, 6));
    });

    test('febrero 2027 empieza lunes: 4 filas exactas (28)', () {
      expect(buildMonthGrid(2027, 2).length, 28);
    });

    test('el último día del mes siempre aparece en la cuadrícula', () {
      for (var m = 1; m <= 12; m++) {
        final g = buildMonthGrid(2026, m);
        final last = DateTime.utc(2026, m + 1, 0);
        expect(g.any((c) => c.inMonth && c.date == last), isTrue, reason: 'mes $m');
      }
    });

    test('cada fila arranca en lunes y los días son consecutivos', () {
      for (final (y, m) in [(2026, 2), (2027, 2), (2026, 12), (2028, 2)]) {
        final g = buildMonthGrid(y, m);
        expect(g.length % 7, 0);
        for (var r = 0; r < g.length; r += 7) {
          expect(g[r].date.weekday, DateTime.monday);
        }
        for (var i = 1; i < g.length; i++) {
          expect(g[i].date.difference(g[i - 1].date).inDays, 1);
        }
        expect(g.where((c) => c.inMonth).length, DateTime.utc(y, m + 1, 0).day);
      }
    });
  });

  group('groupByDay (día calendario de Lima)', () {
    test('02:00 UTC del 1-nov es 21:00 del 31-oct en Lima', () {
      final byDay = groupByDay([entry('a', DateTime.utc(2026, 11, 1, 2))]);
      expect(byDay.keys.single, DateTime.utc(2026, 10, 31));
    });

    test('agrupa y ordena por hora dentro del día', () {
      final byDay = groupByDay([
        entry('tarde', DateTime.utc(2026, 11, 1, 23)), // 18:00 Lima, 1-nov
        entry('manana', DateTime.utc(2026, 11, 1, 14)), // 09:00 Lima, 1-nov
        entry('otro', DateTime.utc(2026, 11, 8, 14)),
      ]);
      expect(byDay[DateTime.utc(2026, 11, 1)]!.map((e) => e.mass.id), ['manana', 'tarde']);
      expect(byDay.length, 2);
    });
  });
}
