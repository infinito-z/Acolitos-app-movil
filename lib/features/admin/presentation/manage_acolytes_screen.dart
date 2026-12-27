import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../domain/admin_models.dart';
import 'acolyte_form_sheet.dart';
import 'admin_providers.dart';

/// Consulta, alta (invitación) y edición de acólitos.
class ManageAcolytesScreen extends ConsumerStatefulWidget {
  const ManageAcolytesScreen({super.key});

  @override
  ConsumerState<ManageAcolytesScreen> createState() =>
      _ManageAcolytesScreenState();
}

class _ManageAcolytesScreenState extends ConsumerState<ManageAcolytesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminAcolytesProvider);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final a in list.value ?? const <AcolyteRecord>[])
        if (q.isEmpty || a.fullName.toLowerCase().contains(q)) a,
    ];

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
                  'Acólitos',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${list.value?.where((a) => a.isActive).length ?? 0} activos',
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
                DashedAddButton(
                  'Invitar nuevo acólito',
                  onPressed: () => showAcolyteSheet(context),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Buscar por nombre',
                    prefixIcon: Icon(LucideIcons.search, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                if (list.hasError && !list.hasValue)
                  const EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudo cargar la lista',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  )
                else if (list.isLoading && !list.hasValue)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (shown.isEmpty)
                  const EmptyState(
                    icon: LucideIcons.users,
                    title: 'Sin resultados',
                    message: 'No hay acólitos que coincidan con la búsqueda.',
                  )
                else
                  for (final a in shown) ...[
                    _AcolyteTile(
                      record: a,
                      onTap: () => showAcolyteSheet(context, existing: a),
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
}

class _AcolyteTile extends StatelessWidget {
  const _AcolyteTile({required this.record, required this.onTap});

  final AcolyteRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: record.isActive ? 1 : 0.6,
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  InitialsAvatar(
                    record.initials,
                    size: 40,
                    bg: AppColors.navy,
                    fg: AppColors.goldLight,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.fullName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          record.category.label,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!record.isActive)
                    const TagPill('Inactivo',
                        bg: AppColors.noBg, fg: AppColors.noFg)
                  else if (record.role.name == 'admin')
                    const TagPill('Admin',
                        bg: AppColors.cream, fg: AppColors.goldText),
                ],
              ),
            ),
          ),
        ),
      );
}
