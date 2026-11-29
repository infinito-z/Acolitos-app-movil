enum MassKind {
  dominical('Misa dominical'),
  semana('Misa de semana'),
  solemnidad('Solemnidad'),
  difuntos('Misa de difuntos'),
  vigilia('Vigilia'),
  sacramento('Matrimonio / Bautizo');

  const MassKind(this.label);
  final String label;
}

/// Asistencia registrada. "Pendiente" = sin registro (null).
enum AttendanceStatus {
  asistio('asistio'),
  noAsistio('no_asistio');

  const AttendanceStatus(this.db);

  /// Valor en la columna `attendance.status`.
  final String db;

  static AttendanceStatus fromDb(String v) =>
      values.firstWhere((s) => s.db == v);
}

class Mass {
  const Mass({
    required this.id,
    required this.startsAt,
    required this.kind,
    required this.title,
    required this.location,
    this.notes,
    this.isDraft = false,
  });

  final String id;

  /// Instante UTC; se muestra siempre en hora de Lima.
  final DateTime startsAt;
  final MassKind kind;
  final String title;
  final String location;
  final String? notes;

  /// Borrador del horario semanal: solo lo ve el admin, aún sin notificar.
  final bool isDraft;

  factory Mass.fromJson(Map<String, dynamic> j) => Mass(
        id: j['id'] as String,
        startsAt: DateTime.parse(j['starts_at'] as String).toUtc(),
        kind: MassKind.values.byName(j['kind'] as String),
        title: j['title'] as String,
        location: j['location'] as String,
        notes: j['notes'] as String?,
        isDraft: j['is_draft'] as bool? ?? false,
      );
}

/// Una misa vista por el usuario actual: ¿está asignado? ¿qué registró?
class MassEntry {
  const MassEntry({required this.mass, required this.assigned, this.status});

  final Mass mass;
  final bool assigned;
  final AttendanceStatus? status;
}

/// Acólito resumido (selector de asignados y lista de la misa).
class AcolyteSummary {
  const AcolyteSummary({
    required this.id,
    required this.firstNames,
    required this.lastNames,
  });

  final String id;
  final String firstNames;
  final String lastNames;

  String get shortName => '${firstNames.trim().split(' ').first} '
      '${lastNames.trim().split(' ').first}';

  String get initials {
    final a = firstNames.trim();
    final b = lastNames.trim();
    return '${a.isEmpty ? '' : a[0]}${b.isEmpty ? '' : b[0]}'.toUpperCase();
  }

  factory AcolyteSummary.fromJson(Map<String, dynamic> j) => AcolyteSummary(
        id: j['id'] as String,
        firstNames: j['first_names'] as String,
        lastNames: j['last_names'] as String,
      );
}

/// Datos del formulario de misa. `id == null` crea; con id edita.
class MassDraft {
  const MassDraft({
    this.id,
    required this.startsAt,
    required this.kind,
    required this.title,
    required this.location,
    required this.notes,
    required this.acolyteIds,
  });

  final String? id;
  final DateTime startsAt;
  final MassKind kind;
  final String title;
  final String location;
  final String notes;
  final Set<String> acolyteIds;
}

abstract interface class MassRepository {
  /// Misas recientes y futuras, en tiempo real (RLS: todas las activas ven todas).
  Stream<List<Mass>> watchMasses();

  /// Misas a las que está asignado el usuario actual -> su asistencia (null = pendiente).
  Future<Map<String, AttendanceStatus?>> myAssignments();

  Future<List<AcolyteSummary>> activeAcolytes();
  Future<List<AcolyteSummary>> crew(String massId);

  /// Crea o edita la misa y sincroniza los asignados en una sola transacción.
  Future<String> save(MassDraft draft);
  Future<void> delete(String massId);
}
