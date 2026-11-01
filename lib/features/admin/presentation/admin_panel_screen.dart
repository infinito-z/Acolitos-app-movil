import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../announcements/presentation/announcement_form_sheet.dart';

/// Panel de gestión del administrador.
/// Misas, avisos y asistencias. Los KPIs se suman en la fase 8.
class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        NavyHeader(
          bottomPadding: 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TagPill('ADMINISTRADOR',
                  bg: AppColors.gold, fg: AppColors.navy),
              const SizedBox(height: 10),
              const Text(
                'Panel de gestión',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Grupo de acólitos · ${dayLong(DateTime.now())}',
                style: const TextStyle(color: AppColors.onNavy, fontSize: 14),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Gestionar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _ManageTile(
                icon: LucideIcons.calendar,
                title: 'Gestión de misas',
                subtitle: 'Programar, editar y asignar acólitos',
                onTap: () => context.push('/admin/misas'),
              ),
              const SizedBox(height: 10),
              _ManageTile(
                icon: LucideIcons.megaphone,
                title: 'Noticias y avisos',
                subtitle: 'Publicar, editar y fijar comunicados',
                onTap: () => context.push('/admin/avisos'),
              ),
              const SizedBox(height: 10),
              _ManageTile(
                icon: LucideIcons.users,
                title: 'Asistencias de acólitos',
                subtitle: 'Registros y correcciones por misa',
                onTap: () => context.go('/asistencias'),
              ),
              const SizedBox(height: 10),
              _ManageTile(
                icon: LucideIcons.plus,
                title: 'Nuevo aviso',
                subtitle: 'Publicar un comunicado ahora',
                onTap: () => showAnnouncementSheet(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ManageTile extends StatelessWidget {
  const _ManageTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 21, color: AppColors.goldLight),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight,
                    size: 18, color: AppColors.textFaint),
              ],
            ),
          ),
        ),
      );
}
