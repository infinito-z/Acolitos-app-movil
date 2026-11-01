import 'personal_event.dart';

/// Programa/cancela las notificaciones locales de los recordatorios.
abstract interface class ReminderScheduler {
  /// Pide permiso de notificaciones (Android 13+/iOS). `true` si está concedido.
  Future<bool> requestPermission();

  /// Programa (o reprograma) el recordatorio del evento. Cancela el anterior;
  /// no programa nada si no hay aviso o la hora ya pasó.
  Future<void> schedule(PersonalEvent event);

  Future<void> cancel(String eventId);

  /// Deja programados exactamente estos eventos (sincroniza tras cargar/iniciar sesión).
  Future<void> replaceAll(List<PersonalEvent> events);

  /// Cancela todo (al cerrar sesión: no deben quedar avisos de otro usuario).
  Future<void> cancelAll();
}

/// Instante en que debe sonar el recordatorio, o `null` si no aplica.
DateTime? reminderFireTime(PersonalEvent e, {DateTime? now}) {
  final minutes = e.reminder.minutes;
  if (minutes == null) return null;
  final fire = e.startsAt.subtract(Duration(minutes: minutes));
  return fire.isAfter((now ?? DateTime.now()).toUtc()) ? fire : null;
}

/// Texto de la notificación.
({String title, String body}) reminderText(PersonalEvent e) {
  final when = e.reminder == ReminderOption.hour1 ? '1 hora' : '15 minutos';
  final place = (e.location?.trim().isNotEmpty ?? false) ? ' · ${e.location!.trim()}' : '';
  return (title: e.title, body: 'Comienza en $when$place');
}

/// Id numérico estable (FNV-1a de 31 bits) para una notificación.
/// `String.hashCode` no garantiza el mismo valor entre ejecuciones y aquí hace
/// falta poder cancelar tras reiniciar la app.
int stableNotificationId(String eventId) {
  var h = 0x811c9dc5;
  for (final c in eventId.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

/// Implementación vacía (tests, web o antes de inicializar).
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> schedule(PersonalEvent event) async {}
  @override
  Future<void> cancel(String eventId) async {}
  @override
  Future<void> replaceAll(List<PersonalEvent> events) async {}
  @override
  Future<void> cancelAll() async {}
}
