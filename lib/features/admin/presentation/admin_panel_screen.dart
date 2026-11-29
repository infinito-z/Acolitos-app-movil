import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../../core/widgets/stats.dart';
import '../../announcements/presentation/announcement_form_sheet.dart';
import '../domain/admin_models.dart';
import 'admin_providers.dart';

/// Panel de gestión del administrador.
/// KPIs del grupo y gestión de misas, avisos, acólitos y asistencias.
class AdminPanelScreen extends ConsumerWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kpis = ref.watch(adminKpisProvider).value ?? AdminKpis.empty;
    final monthly = ref.watch(groupMonthlyProvider).value ?? const [];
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
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      value: '${kpis.activeAcolytes}',
                      label: 'Acólitos activos',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiTile(
                      value: '${kpis.avgAttendance}%',
                      label: 'Asistencia promedio',
                      bg: AppColors.cream,
                      subColor: const Color(0xFF5A4812),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      value: '${kpis.massesThisMonth}',
                      label: 'Misas este mes',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiTile(
                      value: '${kpis.announcements}',
                      label: 'Avisos publicados',
                    ),
                  ),
                ],
              ),
              if (monthly.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  radius: 22,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Participación del grupo',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      BarChartMini(
                        data: [
                          for (var i = 0; i < monthly.length; i++)
                            BarDatum(
                              monthShortOf(monthly[i].monthStart.month),
                              monthly[i].pct,
                              highlight: i == monthly.length - 1,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              const Text(
                'Gestionar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _ManageTile(
                icon: LucideIcons.calendarRange,
                title: 'Horario semanal',
                subtitle: 'Armar la semana según la disponibilidad',
                onTap: () => context.push('/admin/semana'),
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
                icon: LucideIcons.userPlus,
                title: 'Acólitos',
                subtitle: 'Consultar, invitar y editar',
                onTap: () => context.push('/admin/acolitos'),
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
