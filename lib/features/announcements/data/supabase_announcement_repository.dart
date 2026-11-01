import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/announcement.dart';

class SupabaseAnnouncementRepository implements AnnouncementRepository {
  SupabaseAnnouncementRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<Announcement>> watchAll() => _client
      .from('announcements')
      .stream(primaryKey: ['id'])
      .order('published_at', ascending: false)
      .map((rows) => rows.map(Announcement.fromJson).toList());

  Map<String, dynamic> _fields(AnnouncementDraft d) => {
        'category': d.category.name,
        'title': d.title.trim(),
        'body': d.body.trim(),
      };

  @override
  Future<void> create(AnnouncementDraft draft) async {
    try {
      final row = await _client
          .from('announcements')
          .insert(_fields(draft))
          .select('id')
          .single();
      if (draft.pinned) await _setPinned(row['id'] as String, true);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> update(Announcement existing, AnnouncementDraft draft) async {
    try {
      await _client
          .from('announcements')
          .update(_fields(draft))
          .eq('id', existing.id);
      if (draft.pinned != existing.isPinned) {
        await _setPinned(existing.id, draft.pinned);
      }
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.from('announcements').delete().eq('id', id);
    } catch (e) {
      throw mapError(e);
    }
  }

  // Desfija el aviso anterior en la misma transacción (RPC del servidor).
  Future<void> _setPinned(String id, bool pinned) => _client
      .rpc('set_announcement_pin', params: {'p_id': id, 'p_pinned': pinned});
}
