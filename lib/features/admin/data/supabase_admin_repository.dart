import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../attendance/domain/attendance_history.dart';
import '../domain/admin_models.dart';

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AdminKpis> kpis() async {
    try {
      final rows = await _client.rpc('admin_dashboard') as List<dynamic>;
      if (rows.isEmpty) return AdminKpis.empty;
      return AdminKpis.fromJson(rows.first as Map<String, dynamic>);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<MonthlyPoint>> groupMonthly({int months = 5}) async {
    try {
      final rows = await _client.rpc(
        'monthly_participation',
        params: {'p_acolyte': null, 'p_months': months},
      ) as List<dynamic>;
      return [
        for (final r in rows) MonthlyPoint.fromJson(r as Map<String, dynamic>),
      ];
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<AcolyteRecord>> acolytes() async {
    try {
      final rows = await _client
          .from('profiles')
          .select('id,first_names,last_names,category,role,joined_on,is_active')
          .order('first_names')
          .order('last_names');
      return rows.map(AcolyteRecord.fromJson).toList();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<DateTime?> birthDate(String id) async {
    try {
      final row = await _client
          .from('profile_private')
          .select('birth_date')
          .eq('id', id)
          .maybeSingle();
      final b = row?['birth_date'] as String?;
      if (b == null) return null;
      final d = DateTime.parse(b);
      return DateTime.utc(d.year, d.month, d.day);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> invite(AcolyteDraft draft) async {
    await _callFunction({
      'action': 'invite',
      'email': draft.email.trim(),
      'firstNames': draft.firstNames.trim(),
      'lastNames': draft.lastNames.trim(),
      'category': draft.category.name,
      'joinedOn': _isoDate(draft.joinedOn),
      if (draft.birthDate != null) 'birthDate': _isoDate(draft.birthDate!),
    });
  }

  @override
  Future<void> update(AcolyteRecord existing, AcolyteDraft draft) async {
    try {
      await _client.from('profiles').update({
        'first_names': draft.firstNames.trim(),
        'last_names': draft.lastNames.trim(),
        'category': draft.category.name,
        'joined_on': _isoDate(draft.joinedOn),
      }).eq('id', existing.id);
      await _client.from('profile_private').update({
        'birth_date': draft.birthDate == null ? null : _isoDate(draft.birthDate!),
      }).eq('id', existing.id);
    } catch (e) {
      throw mapError(e);
    }
    if (draft.isActive != existing.isActive) {
      // Requiere service_role (ban en Auth): solo desde la Edge Function.
      await _callFunction({
        'action': 'set_active',
        'userId': existing.id,
        'active': draft.isActive,
      });
    }
  }

  Future<void> _callFunction(Map<String, dynamic> body) async {
    try {
      await _client.functions.invoke('admin-users', body: body);
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map ? details['error'] as String? : null;
      throw AppFailure(message ?? 'No se pudo completar la acción.');
    } catch (e) {
      throw mapError(e);
    }
  }
}
