import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/personal_event.dart';

class SupabasePersonalEventRepository implements PersonalEventRepository {
  SupabasePersonalEventRepository(this._client);

  final SupabaseClient _client;

  static const _window = Duration(days: 400);

  @override
  Future<List<PersonalEvent>> list() async {
    try {
      final from = DateTime.now().toUtc().subtract(_window);
      final rows = await _client
          .from('personal_events')
          .select()
          .gte('starts_at', from.toIso8601String())
          .order('starts_at');
      return rows.map(PersonalEvent.fromJson).toList();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<PersonalEvent> save(PersonalEventDraft d) async {
    final fields = {
      'title': d.title.trim(),
      'starts_at': d.startsAt.toUtc().toIso8601String(),
      'location': d.location.trim().isEmpty ? null : d.location.trim(),
      'reminder_minutes': d.reminder.minutes,
    };
    try {
      // owner_id lo fija la base (default auth.uid()) y RLS exige que sea el propio.
      final row = d.id == null
          ? await _client.from('personal_events').insert(fields).select().single()
          : await _client
              .from('personal_events')
              .update(fields)
              .eq('id', d.id!)
              .select()
              .single();
      return PersonalEvent.fromJson(row);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.from('personal_events').delete().eq('id', id);
    } catch (e) {
      throw mapError(e);
    }
  }
}
