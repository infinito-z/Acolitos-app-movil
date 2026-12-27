import 'package:flutter/foundation.dart';

/// Recordatorio previo al evento. Coincide con el `check` de la base (15 o 60 min).
enum ReminderOption {
  none('Sin aviso', null),
  min15('15 min', 15),
  hour1('1 hora', 60);

  const ReminderOption(this.label, this.minutes);
  final String label;
  final int? minutes;

  static ReminderOption fromMinutes(int? m) => values.firstWhere(
        (r) => r.minutes == m,
        orElse: () => ReminderOption.none,
      );
}

/// Evento del calendario privado: solo lo ve su dueño (RLS), ni el admin.
@immutable
class PersonalEvent {
  const PersonalEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.reminder,
    this.location,
  });

  final String id;
  final String title;

  /// Instante UTC; se muestra en hora de Lima.
  final DateTime startsAt;
  final String? location;
  final ReminderOption reminder;

  factory PersonalEvent.fromJson(Map<String, dynamic> j) => PersonalEvent(
        id: j['id'] as String,
        title: j['title'] as String,
        startsAt: DateTime.parse(j['starts_at'] as String).toUtc(),
        location: j['location'] as String?,
        reminder: ReminderOption.fromMinutes(
          (j['reminder_minutes'] as num?)?.toInt(),
        ),
      );
}

/// Datos del formulario. `id == null` crea; con id edita.
class PersonalEventDraft {
  const PersonalEventDraft({
    this.id,
    required this.title,
    required this.startsAt,
    required this.location,
    required this.reminder,
  });

  final String? id;
  final String title;
  final DateTime startsAt;
  final String location;
  final ReminderOption reminder;
}

abstract interface class PersonalEventRepository {
  /// Eventos propios recientes y futuros, por fecha.
  Future<List<PersonalEvent>> list();

  /// Crea o edita según `draft.id` y devuelve el evento guardado.
  Future<PersonalEvent> save(PersonalEventDraft draft);

  Future<void> delete(String id);
}
