import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_attendance_repository.dart';
import '../domain/attendance_history.dart';
import '../domain/attendance_stats.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => SupabaseAttendanceRepository(ref.watch(supabaseClientProvider)),
);

final myStatsProvider = FutureProvider<AttendanceStats>((ref) async {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) {
    return AttendanceStats.empty;
  }
  return ref.watch(attendanceRepositoryProvider).myStats();
});

/// Participación mensual del usuario actual (últimos 5 meses).
final myMonthlyProvider = FutureProvider<List<MonthlyPoint>>((ref) async {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) return const [];
  return ref.watch(attendanceRepositoryProvider).myMonthly();
});

/// Roster de una misa (solo administrador).
final rosterProvider =
    FutureProvider.family<List<RosterRow>, String>((ref, massId) async {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) return const [];
  return ref.watch(attendanceRepositoryProvider).roster(massId);
});
