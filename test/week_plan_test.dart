import 'dart:math';

import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/schedule/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';

MassSlot _slot(String id, int weekday, int hour, [int minute = 0]) => MassSlot(
      id: id,
      weekday: weekday,
      hour: hour,
      minute: minute,
      kind: weekday == 7 ? MassKind.dominical : MassKind.semana,
    );

/// Horario base de la parroquia.
final base = [
  for (var d = 1; d <= 6; d++) _slot('d$d', d, 19),
  _slot('s8', 7, 8),
  _slot('s10', 7, 10),
  _slot('s12', 7, 12),
  _slot('s18', 7, 18),
  _slot('s1930', 7, 19, 30),
];

final monday = DateTime.utc(2026, 11, 30);

PlannedMass _at(List<PlannedMass> plan, int day, int hour, [int minute = 0]) =>
    plan.firstWhere((p) => p.startsAt
        .isAtSameMomentAs(fromLima(DateTime.utc(2026, 11, 30 + day, hour, minute))));

void main() {
  group('planningMonday', () {
    test('un domingo apunta al lunes de mañana', () {
      // Domingo 29 nov 2026, 10:00 en Lima.
      expect(planningMonday(fromLima(DateTime.utc(2026, 11, 29, 10))), DateTime.utc(2026, 11, 30));
    });
    test('un lunes apunta al lunes siguiente', () {
      expect(planningMonday(fromLima(DateTime.utc(2026, 11, 30, 8))), DateTime.utc(2026, 12, 7));
    });
    test('usa la fecha de Lima, no la UTC', () {
      // Domingo 23:30 en Lima = lunes 04:30 UTC.
      expect(planningMonday(fromLima(DateTime.utc(2026, 11, 29, 23, 30))), DateTime.utc(2026, 11, 30));
    });
  });

  test('genera las 11 misas de la semana con su nombre litúrgico', () {
    final plan = planWeek(
      monday: monday,
      slots: base,
      availability: const {},
      activeIds: const {},
    );
    expect(plan, hasLength(11));
    expect(_at(plan, 0, 19).title, 'San Andrés, apóstol');
    expect(_at(plan, 1, 19).title, 'Misa de semana');
    expect(_at(plan, 6, 8).title, 'II Domingo de Adviento');
    expect(_at(plan, 6, 19, 30).kind, MassKind.dominical);
    expect(plan.first.startsAt.isBefore(plan.last.startsAt), isTrue);
  });

  test('una solemnidad entre semana se marca como solemnidad', () {
    final plan = planWeek(
      monday: DateTime.utc(2026, 12, 7),
      slots: base,
      availability: const {},
      activeIds: const {},
    );
    final inmaculada = plan.firstWhere((p) => toLima(p.startsAt).day == 8);
    expect(inmaculada.kind, MassKind.solemnidad);
    expect(inmaculada.title, 'La Inmaculada Concepción de la Virgen María');
  });

  test('entre semana asigna a quien marcó ese día', () {
    final plan = planWeek(
      monday: monday,
      slots: base,
      availability: {
        'd1': {'juan'},
        'd3': {'juan', 'maria'},
        'd6': {'juan'},
      },
      activeIds: {'juan', 'maria'},
    );
    expect(_at(plan, 0, 19).acolyteIds, ['juan']);
    expect(_at(plan, 2, 19).acolyteIds, unorderedEquals(['juan', 'maria']));
    expect(_at(plan, 5, 19).acolyteIds, ['juan']);
    expect(_at(plan, 1, 19).acolyteIds, isEmpty);
  });

  test('el domingo cada acólito va a UNA de las misas que marcó', () {
    final availability = {
      's8': {'a', 'b', 'c', 'd'},
      's10': {'a', 'b', 'c'},
      's12': {'a', 'c'},
      's18': {'e'},
      's1930': {'d', 'e'},
    };
    for (var seed = 0; seed < 50; seed++) {
      final plan = planWeek(
        monday: monday,
        slots: base,
        availability: availability,
        activeIds: {'a', 'b', 'c', 'd', 'e'},
        random: Random(seed),
      );
      final sunday = [
        for (final h in [(8, 0), (10, 0), (12, 0), (18, 0), (19, 30)]) _at(plan, 6, h.$1, h.$2),
      ];
      final all = [for (final m in sunday) ...m.acolyteIds];
      // Nadie repite y todos los disponibles quedan asignados.
      expect(all.toSet().length, all.length, reason: 'seed $seed');
      expect(all.toSet(), {'a', 'b', 'c', 'd', 'e'});
      // Cada uno quedó en un horario que marcó.
      for (final m in sunday) {
        final slotId = ['s8', 's10', 's12', 's18', 's1930'][sunday.indexOf(m)];
        expect(availability[slotId]!.containsAll(m.acolyteIds), isTrue);
      }
      // Con 5 acólitos y 5 misas, el reparto cubre todas (mínimo uno).
      expect(sunday.every((m) => m.acolyteIds.isNotEmpty), isTrue, reason: 'seed $seed');
    }
  });

  test('con menos acólitos que misas, cubre todas con quien las marcó', () {
    for (var seed = 0; seed < 30; seed++) {
      final plan = planWeek(
        monday: monday,
        slots: base,
        availability: {
          's8': {'juan'},
          's10': {'maria'},
          's12': {'maria'},
          's18': {'maria'},
          's1930': {'maria'},
        },
        activeIds: {'juan', 'maria'},
        random: Random(seed),
      );
      expect(_at(plan, 6, 8).acolyteIds, ['juan']);
      for (final h in [(10, 0), (12, 0), (18, 0), (19, 30)]) {
        expect(_at(plan, 6, h.$1, h.$2).acolyteIds, ['maria'], reason: 'seed $seed $h');
      }
    }
  });

  test('una misa que nadie marcó queda vacía (el admin la completa)', () {
    final plan = planWeek(
      monday: monday,
      slots: base,
      availability: {
        's8': {'juan'},
      },
      activeIds: {'juan'},
    );
    expect(_at(plan, 6, 8).acolyteIds, ['juan']);
    expect(_at(plan, 6, 10).acolyteIds, isEmpty);
  });

  test('si sobran acólitos nadie repite misa el mismo día', () {
    final plan = planWeek(
      monday: monday,
      slots: base,
      availability: {
        for (final s in ['s8', 's10', 's12', 's18', 's1930']) s: {'a', 'b', 'c', 'd', 'e', 'f'},
      },
      activeIds: {'a', 'b', 'c', 'd', 'e', 'f'},
      random: Random(1),
    );
    final sunday = [for (final p in plan) if (toLima(p.startsAt).weekday == 7) ...p.acolyteIds];
    expect(sunday.length, 6);
    expect(sunday.toSet().length, 6);
  });

  test('ignora a los inactivos y no duplica misas existentes', () {
    final existing = {fromLima(DateTime.utc(2026, 11, 30, 19))};
    final plan = planWeek(
      monday: monday,
      slots: base,
      availability: {
        'd2': {'juan', 'baja'},
      },
      activeIds: {'juan'},
      existing: existing,
    );
    expect(plan, hasLength(10));
    expect(_at(plan, 1, 19).acolyteIds, ['juan']);
  });

  test('weekRange cubre de lunes 00:00 a lunes siguiente en Lima', () {
    final r = weekRange(monday);
    expect(r.from, fromLima(DateTime.utc(2026, 11, 30)));
    expect(r.to, fromLima(DateTime.utc(2026, 12, 7)));
  });
}
