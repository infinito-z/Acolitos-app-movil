import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/mass.dart';

/// Cuánto hacia atrás se cargan las misas (calendario, historial reciente).
const massHistoryWindow = Duration(days: 400);

class SupabaseMassRepository implements MassRepository {
  SupabaseMassRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<Mass>> watchMasses() {
    final from = DateTime.now().toUtc().subtract(massHistoryWindow);
    return _client
        .from('masses')
        .stream(primaryKey: ['id'])
        .gte('starts_at', from.toIso8601String())
        .order('starts_at')
        .map((rows) => rows.map(Mass.fromJson).toList());
  }

  @override
  Future<Map<String, AttendanceStatus?>> myAssignments() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const {};
    try {
      final assigned = await _client
          .from('mass_assignments')
          .select('mass_id')
          .eq('acolyte_id', uid);
      final attendance = await _client
          .from('attendance')
          .select('mass_id,status')
          .eq('acolyte_id', uid);
      final status = {
        for (final r in attendance)
          r['mass_id'] as String: AttendanceStatus.fromDb(r['status'] as String),
      };
      return {
        for (final r in assigned)
          r['mass_id'] as String: status[r['mass_id'] as String],
      };
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<AcolyteSummary>> activeAcolytes() async {
    try {
      final rows = await _client
          .from('profiles')
          .select('id,first_names,last_names')
          .eq('is_active', true)
          .order('first_names')
          .order('last_names');
      return rows.map(AcolyteSummary.fromJson).toList();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<AcolyteSummary>> crew(String massId) async {
    try {
      // mass_assignments tiene dos FK a profiles (acolyte_id y assigned_by):
      // hay que nombrar la relación o PostgREST responde PGRST201 (ambigua).
      final rows = await _client
          .from('mass_assignments')
          .select('profiles!mass_assignments_acolyte_id_fkey(id,first_names,last_names)')
          .eq('mass_id', massId);
      final list = [
        for (final r in rows)
          if (r['profiles'] != null)
            AcolyteSummary.fromJson(r['profiles'] as Map<String, dynamic>),
      ]..sort((a, b) => a.shortName.compareTo(b.shortName));
      return list;
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<String> save(MassDraft d) async {
    try {
      final id = await _client.rpc('admin_save_mass', params: {
        'p_id': d.id,
        'p_starts_at': d.startsAt.toUtc().toIso8601String(),
        'p_kind': d.kind.name,
        'p_title': d.title.trim(),
        'p_location': d.location.trim(),
        'p_notes': d.notes.trim(),
        'p_acolytes': d.acolyteIds.toList(),
      });
      return id as String;
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> delete(String massId) async {
    try {
      await _client.from('masses').delete().eq('id', massId);
    } catch (e) {
      throw mapError(e);
    }
  }
}
