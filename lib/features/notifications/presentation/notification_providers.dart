import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_notification_repository.dart';
import '../domain/app_notification.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => SupabaseNotificationRepository(ref.watch(supabaseClientProvider)),
);

/// Notificaciones en tiempo real. Se reinicia al cambiar la sesión, así que
/// al cerrar sesión se corta la suscripción y no se filtran datos a otro usuario.
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) {
    return const Stream.empty();
  }
  return ref.watch(notificationRepositoryProvider).watch();
});

/// No leídas (para el badge de la campana).
final unreadCountProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).value?.where((n) => n.isUnread).length ?? 0,
);
