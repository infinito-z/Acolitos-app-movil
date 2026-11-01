import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../masses/domain/mass.dart';
import '../domain/attendance_stats.dart';

class SupabaseAttendanceRepository implements AttendanceRepository {
  SupabaseAttendanceRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AttendanceStats> myStats() async {
    try {
      final rows = await _client.rpc('my_attendance_stats') as List<dynamic>;
      if (rows.isEmpty) return AttendanceStats.empty;
      return AttendanceStats.fromJson(rows.first as Map<String, dynamic>);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> record(String massId, AttendanceStatus status) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _client.from('attendance').upsert(
        {'mass_id': massId, 'acolyte_id': uid, 'status': status.db},
        onConflict: 'mass_id,acolyte_id',
      );
    } on PostgrestException catch (e) {
      // 42501: fuera de ventana o no asignado (la base es la autoridad).
      if (e.code == '42501') {
        throw const AppFailure(
          'No puedes registrar asistencia en esta misa (fuera de plazo o sin asignación).',
        );
      }
      throw mapError(e);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> clear(String massId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _client
          .from('attendance')
          .delete()
          .eq('mass_id', massId)
          .eq('acolyte_id', uid);
    } catch (e) {
      throw mapError(e);
    }
  }
}
