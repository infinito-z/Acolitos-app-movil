enum AnnouncementCategory {
  urgente('Urgente'),
  aviso('Aviso'),
  noticia('Noticia');

  const AnnouncementCategory(this.label);
  final String label;
}

class Announcement {
  const Announcement({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.isPinned,
    required this.publishedAt,
  });

  final String id;
  final AnnouncementCategory category;
  final String title;
  final String body;
  final bool isPinned;
  final DateTime publishedAt;

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
        id: j['id'] as String,
        category: AnnouncementCategory.values.byName(j['category'] as String),
        title: j['title'] as String,
        body: j['body'] as String,
        isPinned: j['is_pinned'] as bool,
        publishedAt: DateTime.parse(j['published_at'] as String).toUtc(),
      );
}

/// Datos del formulario de aviso.
class AnnouncementDraft {
  const AnnouncementDraft({
    required this.category,
    required this.title,
    required this.body,
    required this.pinned,
  });

  final AnnouncementCategory category;
  final String title;
  final String body;
  final bool pinned;
}

abstract interface class AnnouncementRepository {
  /// Todos los avisos, más recientes primero (se actualiza en tiempo real).
  Stream<List<Announcement>> watchAll();

  Future<void> create(AnnouncementDraft draft);
  Future<void> update(Announcement existing, AnnouncementDraft draft);
  Future<void> delete(String id);
}
