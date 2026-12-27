import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../masses/domain/mass.dart';
import '../domain/schedule.dart';

class SupabaseScheduleRepository implements ScheduleRepository {
  SupabaseScheduleRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<MassSlot>> slots() => _guard(() async {
        final rows = await _client
            .from('mass_slots')
            .select('id,weekday,starts_at,kind');
        // Orden en el cliente: en postgrest-dart `order` es descendente por defecto.
        return rows.map(MassSlot.fromJson).toList()..sort(MassSlot.compare);
      });

  @override
  Future<void> addSlot({
    required int weekday,
    required int hour,
    required int minute,
    required MassKind kind,
  }) =>
      _guard(() => _client.from('mass_slots').insert({
            'weekday': weekday,
            'starts_at':
                '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
            'kind': kind.name,
          }));

  @override
  Future<void> deleteSlot(String slotId) =>
      _guard(() => _client.from('mass_slots').delete().eq('id', slotId));

  @override
  Future<Set<String>> availabilityOf(String acolyteId) => _guard(() async {
        final rows = await _client
            .from('acolyte_availability')
            .select('slot_id')
            .eq('acolyte_id', acolyteId);
        return {for (final r in rows) r['slot_id'] as String};
      });

  @override
  Future<void> setAvailable(String acolyteId, String slotId, bool available) =>
      _guard(() async {
        if (available) {
          await _client.from('acolyte_availability').upsert(
            {'acolyte_id': acolyteId, 'slot_id': slotId},
            ignoreDuplicates: true,
          );
        } else {
          await _client
              .from('acolyte_availability')
              .delete()
              .eq('acolyte_id', acolyteId)
              .eq('slot_id', slotId);
        }
      });

  @override
  Future<Map<String, Set<String>>> availabilityBySlot() => _guard(() async {
        final rows =
            await _client.from('acolyte_availability').select('acolyte_id,slot_id');
        final map = <String, Set<String>>{};
        for (final r in rows) {
          (map[r['slot_id'] as String] ??= {}).add(r['acolyte_id'] as String);
        }
        return map;
      });

  @override
  Future<Map<String, List<AcolyteSummary>>> crews(List<String> massIds) => _guard(() async {
        if (massIds.isEmpty) return const {};
        final rows = await _client
            .from('mass_assignments')
            .select('mass_id,profiles!mass_assignments_acolyte_id_fkey(id,first_names,last_names)')
            .inFilter('mass_id', massIds);
        final map = <String, List<AcolyteSummary>>{};
        for (final r in rows) {
          final p = r['profiles'];
          if (p == null) continue;
          (map[r['mass_id'] as String] ??= [])
              .add(AcolyteSummary.fromJson(p as Map<String, dynamic>));
        }
        for (final list in map.values) {
          list.sort((a, b) => a.shortName.compareTo(b.shortName));
        }
        return map;
      });

  @override
  Future<int> createDrafts(List<PlannedMass> masses) => _guard(() async {
        final n = await _client.rpc('admin_create_draft_masses', params: {
          'p_masses': [for (final m in masses) m.toJson()],
        });
        return n as int;
      });

  @override
  Future<int> publishDrafts(DateTime from, DateTime to) => _guard(() async {
        final n = await _client.rpc('admin_publish_drafts', params: {
          'p_from': from.toUtc().toIso8601String(),
          'p_to': to.toUtc().toIso8601String(),
        });
        return n as int;
      });

  @override
  Future<int> discardDrafts(DateTime from, DateTime to) => _guard(() async {
        final n = await _client.rpc('admin_discard_drafts', params: {
          'p_from': from.toUtc().toIso8601String(),
          'p_to': to.toUtc().toIso8601String(),
        });
        return n as int;
      });
}
