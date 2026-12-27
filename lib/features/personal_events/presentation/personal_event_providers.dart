import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/lima_time.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_personal_event_repository.dart';
import '../domain/personal_event.dart';
import '../domain/reminder_scheduler.dart';

final personalEventRepositoryProvider = Provider<PersonalEventRepository>(
  (ref) => SupabasePersonalEventRepository(ref.watch(supabaseClientProvider)),
);

/// `main` lo sobrescribe con la implementación real (notificaciones locales).
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const NoopReminderScheduler(),
);

/// Mis eventos privados. Al cargar, deja programados sus recordatorios
/// (cubre cambios hechos desde otro dispositivo o tras reinstalar).
final personalEventsProvider = FutureProvider<List<PersonalEvent>>((ref) async {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) return const [];
  final events = await ref.watch(personalEventRepositoryProvider).list();
  try {
    await ref.read(reminderSchedulerProvider).replaceAll(events);
  } catch (e) {
    // Un fallo de notificaciones no debe impedir ver el calendario.
    debugPrint('No se pudieron programar los recordatorios: $e');
  }
  return events;
});

/// Eventos agrupados por día calendario de Lima.
Map<DateTime, List<PersonalEvent>> groupEventsByDay(List<PersonalEvent> events) {
  final map = <DateTime, List<PersonalEvent>>{};
  for (final e in events) {
    map.putIfAbsent(limaDate(e.startsAt), () => []).add(e);
  }
  for (final list in map.values) {
    list.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }
  return map;
}

/// Resultado de guardar: si hay recordatorio pero no hay permiso de notificaciones.
class SaveOutcome {
  const SaveOutcome({required this.needsNotificationPermission});

  final bool needsNotificationPermission;
}

/// Guarda el evento, programa su recordatorio y refresca la lista.
Future<SaveOutcome> savePersonalEvent(WidgetRef ref, PersonalEventDraft draft) async {
  final saved = await ref.read(personalEventRepositoryProvider).save(draft);
  var denied = false;
  final scheduler = ref.read(reminderSchedulerProvider);
  try {
    if (saved.reminder != ReminderOption.none) {
      denied = !await scheduler.requestPermission();
    }
    await scheduler.schedule(saved);
  } catch (e) {
    debugPrint('No se pudo programar el recordatorio: $e');
  }
  ref.invalidate(personalEventsProvider);
  return SaveOutcome(needsNotificationPermission: denied);
}

Future<void> deletePersonalEvent(WidgetRef ref, String id) async {
  await ref.read(personalEventRepositoryProvider).delete(id);
  try {
    await ref.read(reminderSchedulerProvider).cancel(id);
  } catch (e) {
    debugPrint('No se pudo cancelar el recordatorio: $e');
  }
  ref.invalidate(personalEventsProvider);
}
