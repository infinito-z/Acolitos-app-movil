import '../../attendance/domain/attendance_history.dart';
import '../../auth/domain/profile.dart';

/// KPIs del panel (RPC `admin_dashboard`).
class AdminKpis {
  const AdminKpis({
    required this.activeAcolytes,
    required this.avgAttendance,
    required this.massesThisMonth,
    required this.announcements,
  });

  static const empty = AdminKpis(
    activeAcolytes: 0,
    avgAttendance: 0,
    massesThisMonth: 0,
    announcements: 0,
  );

  final int activeAcolytes;
  final int avgAttendance;
  final int massesThisMonth;
  final int announcements;

  factory AdminKpis.fromJson(Map<String, dynamic> j) => AdminKpis(
        activeAcolytes: (j['active_acolytes'] as num).toInt(),
        avgAttendance: (j['avg_attendance'] as num).toInt(),
        massesThisMonth: (j['masses_this_month'] as num).toInt(),
        announcements: (j['announcements'] as num).toInt(),
      );
}

/// Acólito en el listado de administración.
class AcolyteRecord {
  const AcolyteRecord({
    required this.id,
    required this.firstNames,
    required this.lastNames,
    required this.category,
    required this.role,
    required this.joinedOn,
    required this.isActive,
  });

  final String id;
  final String firstNames;
  final String lastNames;
  final AcolyteCategory category;
  final AppRole role;
  final DateTime joinedOn;
  final bool isActive;

  String get fullName => '$firstNames $lastNames';

  String get initials {
    final a = firstNames.trim();
    final b = lastNames.trim();
    return '${a.isEmpty ? '' : a[0]}${b.isEmpty ? '' : b[0]}'.toUpperCase();
  }

  factory AcolyteRecord.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse(j['joined_on'] as String);
    return AcolyteRecord(
      id: j['id'] as String,
      firstNames: j['first_names'] as String,
      lastNames: j['last_names'] as String,
      category: AcolyteCategory.values.byName(j['category'] as String),
      role: AppRole.values.byName(j['role'] as String),
      joinedOn: DateTime.utc(d.year, d.month, d.day),
      isActive: j['is_active'] as bool,
    );
  }
}

/// Datos del formulario de acólito. `email` solo se usa al invitar.
class AcolyteDraft {
  const AcolyteDraft({
    this.email = '',
    required this.firstNames,
    required this.lastNames,
    required this.category,
    required this.joinedOn,
    this.birthDate,
    this.isActive = true,
  });

  final String email;
  final String firstNames;
  final String lastNames;
  final AcolyteCategory category;
  final DateTime joinedOn;
  final DateTime? birthDate;
  final bool isActive;
}

abstract interface class AdminRepository {
  Future<AdminKpis> kpis();

  /// Participación mensual de todo el grupo.
  Future<List<MonthlyPoint>> groupMonthly({int months = 5});

  Future<List<AcolyteRecord>> acolytes();

  /// Fecha de nacimiento (dato privado) del acólito.
  Future<DateTime?> birthDate(String id);

  /// Invita por correo (Edge Function `admin-users`).
  Future<void> invite(AcolyteDraft draft);

  /// Edita nombre, categoría, ingreso y nacimiento; activa/desactiva si cambió.
  Future<void> update(AcolyteRecord existing, AcolyteDraft draft);
}
