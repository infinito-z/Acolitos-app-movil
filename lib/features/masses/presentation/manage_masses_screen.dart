import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/segmented_pill.dart';
import '../domain/mass.dart';
import 'mass_form_sheet.dart';
import 'mass_providers.dart';

/// Gestión de misas (administrador): próximas / pasadas, crear, editar, eliminar.
class ManageMassesScreen extends ConsumerStatefulWidget {
  const ManageMassesScreen({super.key});

  @override
  ConsumerState<ManageMassesScreen> createState() => _ManageMassesScreenState();
}

class _ManageMassesScreenState extends ConsumerState<ManageMassesScreen> {
  int _tab = 0; // 0 próximas, 1 pasadas

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(massEntriesProvider);
    final from = startOfTodayLimaUtc();
    final all = entries.value ?? const <MassEntry>[];
    final list = _tab == 0
        ? all.where((e) => !e.mass.startsAt.isBefore(from)).toList()
        : all.where((e) => e.mass.startsAt.isBefore(from)).toList().reversed.toList();

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          NavyHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BackPill(label: 'Panel', onPressed: () => context.pop()),
                const SizedBox(height: 16),
                const Text(
                  'Gestión de misas',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                SegmentedPill(
                  labels: const ['Próximas', 'Pasadas'],
                  selected: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashedAddButton(
                  'Programar nueva misa',
                  onPressed: () => showMassSheet(context),
                ),
                const SizedBox(height: 10),
                if (entries.hasError && !entries.hasValue)
                  const EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudieron cargar las misas',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  )
                else if (entries.isLoading && !entries.hasValue)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (list.isEmpty)
                  EmptyState(
                    icon: LucideIcons.calendar,
                    title: 'No hay misas ${_tab == 0 ? 'próximas' : 'pasadas'}',
                    message: 'Programa una con el botón superior.',
                  )
                else
                  for (final e in list) ...[
                    _MassRow(e.mass),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MassRow extends ConsumerWidget {
  const _MassRow(this.mass);

  final Mass mass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.push('/misa/${mass.id}'),
                child: Row(
                  children: [
                    DateBadge(
                      day: dayOfMonth(mass.startsAt),
                      month: monthAbbr(mass.startsAt),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mass.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${dayShort(mass.startsAt)} · ${timeHm(mass.startsAt)} h',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _CircleAction(
              icon: LucideIcons.pencil,
              label: 'Editar',
              bg: AppColors.chip,
              fg: AppColors.navy,
              onTap: () async {
                final detail = await ref.read(massDetailProvider(mass.id).future);
                if (detail != null && context.mounted) {
                  await showMassSheet(context, existing: detail);
                }
              },
            ),
            const SizedBox(width: 8),
            _CircleAction(
              icon: LucideIcons.trash2,
              label: 'Eliminar',
              bg: AppColors.noBg,
              fg: AppColors.noFg,
              onTap: () async {
                final done = await showConfirmDelete(
                  context: context,
                  title: '¿Eliminar esta misa?',
                  warning: '${mass.title} · ${dayShort(mass.startsAt)}. '
                      'Desaparecerá del calendario de todos los acólitos y se '
                      'perderán sus registros de asistencia.',
                  onConfirm: () => ref.read(massRepositoryProvider).delete(mass.id),
                );
                if (done == true && context.mounted) {
                  AppToast.show(context, 'Misa eliminada del calendario general.');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, size: 16, color: fg),
            ),
          ),
        ),
      );
}
