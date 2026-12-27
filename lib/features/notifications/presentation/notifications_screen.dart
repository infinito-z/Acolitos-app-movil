import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../domain/app_notification.dart';
import 'notification_providers.dart';

/// Lista de notificaciones: marcar leídas, abrir el destino y descartar.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider);
    final list = async.value ?? const <AppNotification>[];
    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          NavyHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BackPill(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/inicio'),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Notificaciones',
                            style: TextStyle(
                                fontSize: 28, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            unread == 0
                                ? 'Estás al día'
                                : unread == 1
                                    ? '1 sin leer'
                                    : '$unread sin leer',
                            style: const TextStyle(
                                color: AppColors.onNavy, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    if (unread > 0)
                      TextButton(
                        onPressed: () => _run(
                          context,
                          () => ref
                              .read(notificationRepositoryProvider)
                              .markAllRead(),
                        ),
                        child: const Text(
                          'Marcar todas',
                          style: TextStyle(
                            color: AppColors.goldLight,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: async.hasError && !async.hasValue
                ? const EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudieron cargar',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  )
                : async.isLoading && !async.hasValue
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : list.isEmpty
                        ? const EmptyState(
                            icon: LucideIcons.bell,
                            title: 'Sin notificaciones',
                            message:
                                'Aquí verás cambios en tus misas y nuevos avisos.',
                          )
                        : Column(
                            children: [
                              for (final n in list) ...[
                                _Tile(
                                  key: ValueKey(n.id),
                                  notification: n,
                                  onTap: () => _open(context, ref, n),
                                  onDismissed: () => _run(
                                    context,
                                    () => ref
                                        .read(notificationRepositoryProvider)
                                        .delete(n.id),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ),
          ),
        ],
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AppNotification n,
  ) async {
    if (n.isUnread) {
      await _run(context, () => ref.read(notificationRepositoryProvider).markRead(n.id));
    }
    if (!context.mounted) return;
    if (n.massId != null) {
      context.push('/misa/${n.massId}');
    } else if (n.type == NotificationType.announcement) {
      context.go('/inicio');
    }
  }

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) AppToast.show(context, mapError(e).message);
    }
  }
}

(IconData, Color, Color) _style(NotificationType t) => switch (t) {
      NotificationType.assigned =>
        (LucideIcons.calendarPlus, AppColors.okBg, AppColors.okFg),
      NotificationType.massUpdated =>
        (LucideIcons.pencil, AppColors.pendingBg, AppColors.pendingFg),
      NotificationType.massCancelled =>
        (LucideIcons.calendarX, AppColors.noBg, AppColors.noFg),
      NotificationType.announcement =>
        (LucideIcons.megaphone, AppColors.personalBg, AppColors.personalFg),
    };

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDismissed,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final (icon, bg, fg) = _style(n.type);
    return Dismissible(
      key: ValueKey('dismiss-${n.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.noBg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(LucideIcons.trash2, color: AppColors.noFg),
      ),
      child: Material(
        color: n.isUnread ? AppColors.cream3 : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 19, color: fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight:
                                    n.isUnread ? FontWeight.w800 : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (n.isUnread)
                            Container(
                              key: const ValueKey('unread-dot'),
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(left: 8),
                              decoration: const BoxDecoration(
                                color: AppColors.badge,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      if (n.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          n.body,
                          style: const TextStyle(
                            color: AppColors.textSoft,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        timeAgo(n.createdAt),
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
