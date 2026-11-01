/// Tipos que genera la base con triggers (`notification_type`).
enum NotificationType {
  massUpdated('mass_updated'),
  massCancelled('mass_cancelled'),
  assigned('assigned'),
  announcement('announcement');

  const NotificationType(this.db);
  final String db;

  static NotificationType fromDb(String v) =>
      values.firstWhere((t) => t.db == v, orElse: () => announcement);
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.massId,
    this.announcementId,
    this.readAt,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String body;

  /// Instante UTC.
  final DateTime createdAt;
  final String? massId;
  final String? announcementId;
  final DateTime? readAt;

  bool get isUnread => readAt == null;

  AppNotification markedRead(DateTime at) => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        createdAt: createdAt,
        massId: massId,
        announcementId: announcementId,
        readAt: readAt ?? at,
      );

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        type: NotificationType.fromDb(j['type'] as String),
        title: j['title'] as String,
        body: (j['body'] as String?) ?? '',
        createdAt: DateTime.parse(j['created_at'] as String).toUtc(),
        massId: j['mass_id'] as String?,
        announcementId: j['announcement_id'] as String?,
        readAt: j['read_at'] == null
            ? null
            : DateTime.parse(j['read_at'] as String).toUtc(),
      );
}

/// Ids de notificaciones no leídas que no estaban en [previous].
/// Con `previous == null` (primera carga) no hay nada "nuevo".
List<AppNotification> newlyArrived(
  List<AppNotification>? previous,
  List<AppNotification> current,
) {
  if (previous == null) return const [];
  final seen = {for (final n in previous) n.id};
  return [
    for (final n in current)
      if (n.isUnread && !seen.contains(n.id)) n,
  ];
}

abstract interface class NotificationRepository {
  /// Últimas notificaciones del usuario, recientes primero, en tiempo real.
  Stream<List<AppNotification>> watch();

  Future<void> markRead(String id);
  Future<void> markAllRead();
  Future<void> delete(String id);
}
