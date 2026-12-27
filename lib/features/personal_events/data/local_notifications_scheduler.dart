import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/personal_event.dart';
import '../domain/reminder_scheduler.dart';

/// Recordatorios con notificaciones locales (sin servidor ni FCM).
///
/// En Android se usan alarmas inexactas: no requieren el permiso especial de
/// alarmas exactas, a cambio de que el aviso pueda retrasarse unos minutos.
class LocalNotificationsReminderScheduler implements ReminderScheduler {
  LocalNotificationsReminderScheduler([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _channelId = 'recordatorios';
  static const _channelName = 'Recordatorios';

  late final tz.Location _lima;

  /// Debe llamarse una vez antes de `runApp`.
  Future<void> init() async {
    tzdata.initializeTimeZones();
    _lima = tz.getLocation('America/Lima');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, badge: false, sound: true) ??
          false;
    }
    return false;
  }

  @override
  Future<void> schedule(PersonalEvent event) async {
    final id = stableNotificationId(event.id);
    await _plugin.cancel(id: id);
    final fire = reminderFireTime(event);
    if (fire == null) return;

    final text = reminderText(event);
    await _plugin.zonedSchedule(
      id: id,
      title: text.title,
      body: text.body,
      scheduledDate: tz.TZDateTime.from(fire, _lima),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Avisos de tus eventos personales',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: event.id,
    );
  }

  @override
  Future<void> cancel(String eventId) =>
      _plugin.cancel(id: stableNotificationId(eventId));

  @override
  Future<void> replaceAll(List<PersonalEvent> events) async {
    await _plugin.cancelAllPendingNotifications();
    for (final e in events) {
      await schedule(e);
    }
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAllPendingNotifications();
}
