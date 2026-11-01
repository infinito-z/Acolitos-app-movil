import '../../masses/domain/mass.dart';
import 'attendance_history.dart';

/// Estadísticas del acólito actual (RPC `my_attendance_stats`).
class AttendanceStats {
  const AttendanceStats({
    required this.attended,
    required this.missed,
    required this.pending,
    required this.upcoming,
    required this.pct,
  });

  static const empty =
      AttendanceStats(attended: 0, missed: 0, pending: 0, upcoming: 0, pct: 0);

  final int attended;
  final int missed;
  final int pending;
  final int upcoming;
  final int pct;

  factory AttendanceStats.fromJson(Map<String, dynamic> j) => AttendanceStats(
        attended: (j['attended'] as num).toInt(),
        missed: (j['missed'] as num).toInt(),
        pending: (j['pending'] as num).toInt(),
        upcoming: (j['upcoming'] as num).toInt(),
        pct: (j['pct'] as num).toInt(),
      );
}

abstract interface class AttendanceRepository {
  Future<AttendanceStats> myStats();

  /// Registra (o corrige) la asistencia propia. La base valida asignación y ventana.
  Future<void> record(String massId, AttendanceStatus status);

  /// "Deshacer registro": vuelve a Pendiente.
  Future<void> clear(String massId);

  /// Participación de los últimos [months] meses del usuario actual.
  Future<List<MonthlyPoint>> myMonthly({int months = 5});

  /// Admin: acólitos asignados a la misa con su estado y % anual.
  Future<List<RosterRow>> roster(String massId);

  /// Admin: corrige la asistencia de un acólito. `status == null` la deja pendiente.
  /// Sin límite de ventana (la base lo permite solo al administrador).
  Future<void> setForAcolyte(
    String massId,
    String acolyteId,
    AttendanceStatus? status,
  );
}
