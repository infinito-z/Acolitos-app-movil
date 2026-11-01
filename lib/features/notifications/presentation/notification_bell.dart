import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/app_notification.dart';
import 'notification_providers.dart';

/// Campana de la cabecera con contador de no leídas.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider);
    return Semantics(
      button: true,
      label: count == 0 ? 'Notificaciones' : 'Notificaciones, $count sin leer',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: const Color(0x1FFFFFFF),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.push('/notificaciones'),
              child: const SizedBox(
                width: 42,
                height: 42,
                child: Icon(LucideIcons.bell, size: 20, color: Colors.white),
              ),
            ),
          ),
          if (count > 0)
            Positioned(
              top: -3,
              right: -3,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('bell-badge'),
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.badge,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: AppColors.navy, width: 2),
                  ),
                  child: Text(
                    count > 9 ? '9+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Avisa con un toast cuando llega una notificación nueva mientras la app está abierta.
/// No hace nada en la primera carga ni al volver de un cambio de sesión.
class NotificationToastListener extends ConsumerWidget {
  const NotificationToastListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(notificationsProvider, (prev, next) {
      final arrived = newlyArrived(prev?.value, next.value ?? const []);
      if (arrived.isEmpty) return;
      AppToast.show(
        context,
        arrived.length == 1
            ? arrived.first.title
            : '${arrived.length} notificaciones nuevas',
      );
    });
    return child;
  }
}
