import 'dart:math';

import '../../../core/utils/lima_time.dart';
import '../../liturgy/liturgical_calendar.dart';
import '../../masses/domain/mass.dart';

const weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Un horario fijo del horario base (p. ej. domingo 08:00).
class MassSlot {
  const MassSlot({
    required this.id,
    required this.weekday,
    required this.hour,
    required this.minute,
    required this.kind,
  });

  final String id;

  /// 1 = lunes … 7 = domingo.
  final int weekday;
  final int hour;
  final int minute;
  final MassKind kind;

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get label => '${weekdayNames[weekday - 1]} $timeLabel';

  int get _order => weekday * 1440 + hour * 60 + minute;

  static int compare(MassSlot a, MassSlot b) => a._order.compareTo(b._order);

  factory MassSlot.fromJson(Map<String, dynamic> j) {
    final parts = (j['starts_at'] as String).split(':');
    return MassSlot(
      id: j['id'] as String,
      weekday: j['weekday'] as int,
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
      kind: MassKind.values.byName(j['kind'] as String),
    );
  }
}

/// Misa propuesta para el borrador de la semana.
class PlannedMass {
  const PlannedMass({
    required this.startsAt,
    required this.kind,
    required this.title,
    required this.acolyteIds,
  });

  /// Instante UTC.
  final DateTime startsAt;
  final MassKind kind;
  final String title;
  final List<String> acolyteIds;

  Map<String, dynamic> toJson() => {
        'starts_at': startsAt.toUtc().toIso8601String(),
        'kind': kind.name,
        'title': title,
        'acolytes': acolyteIds,
      };
}

/// Semana que se planifica por defecto: la que empieza el próximo lunes
/// (estrictamente después de hoy, en Lima). Un domingo apunta a mañana.
DateTime planningMonday([DateTime? now]) {
  final today = limaDate(now ?? DateTime.now());
  final days = 8 - today.weekday; // lunes -> 7, domingo -> 1
  return DateTime.utc(today.year, today.month, today.day + days);
}

/// Lunes de la semana que contiene [day] (fecha de Lima).
DateTime mondayOf(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day - (day.weekday - 1));

/// [from, to) en instantes UTC de la semana que empieza en [monday] (Lima).
({DateTime from, DateTime to}) weekRange(DateTime monday) => (
      from: fromLima(DateTime.utc(monday.year, monday.month, monday.day)),
      to: fromLima(DateTime.utc(monday.year, monday.month, monday.day + 7)),
    );

/// Arma el borrador de la semana a partir del horario base y la disponibilidad.
///
/// Reparto, día por día. Cada acólito que marcó al menos un horario ese día
/// queda asignado a UNA de las misas que marcó:
/// 1. Primero se busca cubrir el mayor número posible de misas con un acólito
///    distinto cada una (emparejamiento máximo). Así, si existe una forma de
///    que ninguna misa quede vacía, se encuentra.
/// 2. El resto va a la misa que lleva menos acólitos entre las que marcó.
/// 3. Si aun así una misa quedó vacía (hay menos acólitos que misas), se
///    asigna a alguien que la marcó aunque ya tenga otra ese día: el que lleva
///    menos misas. Mínimo uno por misa siempre que alguien esté disponible; no
///    hay máximo.
/// Los empates se resuelven al azar. Entre semana suele haber un solo horario
/// por día, así que quien marcó el lunes queda en la misa del lunes.
///
/// - [availability]: slotId -> acólitos disponibles.
/// - [activeIds]: solo estos acólitos se asignan (activos).
/// - [existing]: instantes que ya tienen misa esa semana (no se duplican).
List<PlannedMass> planWeek({
  required DateTime monday,
  required List<MassSlot> slots,
  required Map<String, Set<String>> availability,
  required Set<String> activeIds,
  Set<DateTime> existing = const {},
  Random? random,
}) {
  final rng = random ?? Random();
  final result = <PlannedMass>[];

  for (var i = 0; i < 7; i++) {
    final date = DateTime.utc(monday.year, monday.month, monday.day + i);
    final liturgy = liturgicalDay(date);
    final daySlots = [
      for (final s in slots)
        if (s.weekday == date.weekday) s,
    ]..sort(MassSlot.compare);

    final planned = <String, _Planned>{};
    for (final s in daySlots) {
      final startsAt =
          fromLima(DateTime.utc(date.year, date.month, date.day, s.hour, s.minute));
      if (existing.any((e) => e.isAtSameMomentAs(startsAt))) continue;
      final kind = liturgy.rank == LiturgicalRank.solemnidad && s.kind == MassKind.semana
          ? MassKind.solemnidad
          : s.kind;
      planned[s.id] = _Planned(
        startsAt: startsAt,
        kind: kind,
        title: liturgy.isCelebration ? liturgy.name : s.kind.label,
      );
    }
    if (planned.isEmpty) continue;

    // Opciones de cada acólito ese día.
    final options = <String, List<String>>{};
    for (final slotId in planned.keys) {
      for (final a in availability[slotId] ?? const <String>{}) {
        if (activeIds.contains(a)) (options[a] ??= []).add(slotId);
      }
    }
    _assignDay(planned, options, rng);

    for (final p in planned.values) {
      result.add(PlannedMass(
        startsAt: p.startsAt,
        kind: p.kind,
        title: p.title,
        acolyteIds: p.crew,
      ));
    }
  }

  result.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return result;
}

/// Ver [planWeek]. Modifica `crew` de cada misa de [planned].
void _assignDay(
  Map<String, _Planned> planned,
  Map<String, List<String>> options,
  Random rng,
) {
  // Candidatos de cada misa.
  final candidates = <String, List<String>>{
    for (final slotId in planned.keys) slotId: [],
  };
  options.forEach((a, opts) {
    for (final o in opts) {
      candidates[o]!.add(a);
    }
  });

  // 1. Emparejamiento máximo misa <-> acólito (caminos de aumento).
  final matchOf = <String, String>{}; // acólito -> misa
  bool augment(String slotId, Set<String> seen) {
    for (final a in candidates[slotId]!..shuffle(rng)) {
      if (!seen.add(a)) continue;
      final current = matchOf[a];
      if (current == null || augment(current, seen)) {
        matchOf[a] = slotId;
        return true;
      }
    }
    return false;
  }

  final slotOrder = candidates.keys.toList()..shuffle(rng);
  slotOrder.sort((x, y) => candidates[x]!.length.compareTo(candidates[y]!.length));
  for (final slotId in slotOrder) {
    augment(slotId, <String>{});
  }
  matchOf.forEach((a, slotId) => planned[slotId]!.crew.add(a));

  // 2. Los demás, a la misa con menos acólitos entre las que marcaron.
  final rest = [
    for (final a in options.keys)
      if (!matchOf.containsKey(a)) a,
  ]..shuffle(rng);
  for (final a in rest) {
    final opts = options[a]!..shuffle(rng);
    opts.sort((x, y) => planned[x]!.crew.length.compareTo(planned[y]!.crew.length));
    planned[opts.first]!.crew.add(a);
  }

  // 3. Misas vacías: alguien que la marcó, aunque repita ese día.
  final load = <String, int>{for (final a in options.keys) a: 1};
  for (final slotId in slotOrder) {
    final crew = planned[slotId]!.crew;
    if (crew.isNotEmpty) continue;
    final who = candidates[slotId]!..shuffle(rng);
    if (who.isEmpty) continue;
    who.sort((x, y) => load[x]!.compareTo(load[y]!));
    crew.add(who.first);
    load[who.first] = load[who.first]! + 1;
  }
}

class _Planned {
  _Planned({required this.startsAt, required this.kind, required this.title});

  final DateTime startsAt;
  final MassKind kind;
  final String title;
  final crew = <String>[];
}

abstract interface class ScheduleRepository {
  Future<List<MassSlot>> slots();
  Future<void> addSlot({required int weekday, required int hour, required int minute, required MassKind kind});
  Future<void> deleteSlot(String slotId);

  /// Horarios que marcó el acólito.
  Future<Set<String>> availabilityOf(String acolyteId);
  Future<void> setAvailable(String acolyteId, String slotId, bool available);

  /// Solo admin: slotId -> acólitos disponibles.
  Future<Map<String, Set<String>>> availabilityBySlot();

  /// Acólitos asignados a cada misa.
  Future<Map<String, List<AcolyteSummary>>> crews(List<String> massIds);

  /// Devuelve cuántas misas se crearon (las que ya existían se omiten).
  Future<int> createDrafts(List<PlannedMass> masses);
  Future<int> publishDrafts(DateTime from, DateTime to);
  Future<int> discardDrafts(DateTime from, DateTime to);
}
