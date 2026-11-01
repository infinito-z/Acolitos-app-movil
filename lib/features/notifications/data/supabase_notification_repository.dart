import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/app_notification.dart';

/// Cuántas notificaciones se muestran (las más recientes).
const notificationLimit = 50;

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<AppNotification>> watch() => _client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(notificationLimit)
      .map((rows) => rows.map(AppNotification.fromJson).toList());

  @override
  Future<void> markRead(String id) async {
    try {
      await _client
          .from('notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', id)
          .filter('read_at', 'is', null);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> markAllRead() async {
    try {
      await _client.rpc('mark_all_notifications_read');
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.from('notifications').delete().eq('id', id);
    } catch (e) {
      throw mapError(e);
    }
  }
}
