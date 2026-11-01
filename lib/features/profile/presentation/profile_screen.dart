import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../auth/presentation/auth_providers.dart';

/// Versión mínima (Fase 3): identidad + cerrar sesión.
/// La pantalla completa (estadísticas, edición, foto) llega en la Fase 8.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NavyHeader(
          bottomPadding: 30,
          child: Column(
            children: [
              InitialsAvatar(profile?.initials ?? '', size: 104),
              const SizedBox(height: 14),
              Text(
                profile?.fullName ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  if (profile != null)
                    TagPill(
                      profile.category.label,
                      bg: const Color(0x1FFFFFFF),
                      fg: Colors.white,
                    ),
                  if (profile?.isAdmin ?? false)
                    const TagPill(
                      'Administrador',
                      bg: AppColors.gold,
                      fg: AppColors.navy,
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: OutlineButton(
            'Cerrar sesión',
            color: AppColors.textSoft,
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ),
      ],
    );
  }
}
