import '../../../core/utils/lima_time.dart';
import '../../auth/domain/profile.dart';
import '../../masses/domain/mass.dart';

/// Filtro del historial personal.
enum HistoryFilter {
  todas('Todas'),
  asistio('Asistió'),
  noAsistio('No asistió'),
  pendiente('Pendientes');

  const HistoryFilter(this.label);
  final String label;

  bool matches(AttendanceStatus? s) => switch (this) {
        todas => true,
        asistio => s == AttendanceStatus.asistio,
        noAsistio => s == AttendanceStatus.noAsistio,
        pendiente => s == null,
      };
}

/// Historial del acólito: misas asignadas cuyo día ya llegó (hoy o antes),
/// de la más reciente a la más antigua. Las futuras no cuentan (igual que
/// `my_attendance_stats`: "upcoming" no es pendiente).
List<MassEntry> attendanceHistory(
  List<MassEntry> all, {
  HistoryFilter filter = HistoryFilter.todas,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final list = all
      .where((e) =>
          e.assigned &&
          limaDaysBetween(e.mass.startsAt, at) >= 0 &&
          filter.matches(e.status))
      .toList()
    ..sort((a, b) => b.mass.startsAt.compareTo(a.mass.startsAt));
  return list;
}

/// Misas ya realizadas (hoy o antes) para consultar el roster, recientes primero.
List<Mass> rosterMasses(List<Mass> all, {int limit = 7, DateTime? now}) {
  final at = now ?? DateTime.now();
  final list = all.where((m) => limaDaysBetween(m.startsAt, at) >= 0).toList()
    ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
  return list.take(limit).toList();
}

/// Participación de un mes (RPC `monthly_participation`).
class MonthlyPoint {
  const MonthlyPoint({
    required this.monthStart,
    required this.attended,
    required this.missed,
    required this.pct,
  });

  /// Primer día del mes (fecha de pared, sin zona).
  final DateTime monthStart;
  final int attended;
  final int missed;
  final int pct;

  factory MonthlyPoint.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse(j['month_start'] as String);
    return MonthlyPoint(
      monthStart: DateTime.utc(d.year, d.month),
      attended: (j['attended'] as num).toInt(),
      missed: (j['missed'] as num).toInt(),
      pct: (j['pct'] as num).toInt(),
    );
  }
}

/// Fila del roster de una misa (RPC `mass_roster`). `status == null` = pendiente.
class RosterRow {
  const RosterRow({
    required this.acolyteId,
    required this.firstNames,
    required this.lastNames,
    required this.category,
    required this.status,
    required this.yearlyPct,
  });

  final String acolyteId;
  final String firstNames;
  final String lastNames;
  final AcolyteCategory category;
  final AttendanceStatus? status;
  final int yearlyPct;

  String get fullName => '$firstNames $lastNames';

  String get initials {
    final a = firstNames.trim();
    final b = lastNames.trim();
    return '${a.isEmpty ? '' : a[0]}${b.isEmpty ? '' : b[0]}'.toUpperCase();
  }

  factory RosterRow.fromJson(Map<String, dynamic> j) => RosterRow(
        acolyteId: j['acolyte_id'] as String,
        firstNames: j['first_names'] as String,
        lastNames: j['last_names'] as String,
        category: AcolyteCategory.values.byName(j['category'] as String),
        status: j['status'] == null
            ? null
            : AttendanceStatus.fromDb(j['status'] as String),
        yearlyPct: (j['yearly_pct'] as num?)?.toInt() ?? 0,
      );
}

/// Totales de un roster para la barra de resumen.
class RosterSummary {
  const RosterSummary({
    required this.attended,
    required this.missed,
    required this.pending,
  });

  factory RosterSummary.of(List<RosterRow> rows) => RosterSummary(
        attended:
            rows.where((r) => r.status == AttendanceStatus.asistio).length,
        missed:
            rows.where((r) => r.status == AttendanceStatus.noAsistio).length,
        pending: rows.where((r) => r.status == null).length,
      );

  final int attended;
  final int missed;
  final int pending;

  int get total => attended + missed + pending;

  double _share(int n) => total == 0 ? 0 : n / total;
  double get attendedShare => _share(attended);
  double get missedShare => _share(missed);
  double get pendingShare => _share(pending);
}
