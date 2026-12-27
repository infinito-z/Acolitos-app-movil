import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../domain/announcement.dart';
import 'announcement_form_sheet.dart';
import 'announcement_providers.dart';
import 'announcement_style.dart';

/// Gestión de noticias y avisos (solo administrador).
class ManageAnnouncementsScreen extends ConsumerWidget {
  const ManageAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(announcementsProvider);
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
                  'Noticias y avisos',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Visibles para todos los acólitos',
                  style: TextStyle(color: AppColors.onNavy, fontSize: 14),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GoldButton(
                  'Publicar aviso',
                  icon: LucideIcons.plus,
                  onPressed: () => showAnnouncementSheet(context),
                ),
                const SizedBox(height: 10),
                items.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => const EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudieron cargar los avisos',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  ),
                  data: (list) => list.isEmpty
                      ? const EmptyState(
                          icon: LucideIcons.megaphone,
                          title: 'Aún no hay avisos',
                          message: 'Publica el primero para los acólitos.',
                        )
                      : Column(
                          children: [
                            for (final a in list) ...[
                              _AnnouncementTile(a),
                              const SizedBox(height: 10),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementTile extends ConsumerWidget {
  const _AnnouncementTile(this.a);

  final Announcement a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnnouncementPill(a.category),
              if (a.isPinned) ...[
                const SizedBox(width: 8),
                const TagPill('Fijado',
                    bg: AppColors.cream, fg: AppColors.goldText),
              ],
              Expanded(
                child: Text(
                  dayShort(a.publishedAt),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            a.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SmallAction(
                  label: 'Editar',
                  icon: LucideIcons.pencil,
                  bg: AppColors.chip,
                  fg: AppColors.navy,
                  onTap: () => showAnnouncementSheet(context, existing: a),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SmallAction(
                  label: 'Eliminar',
                  icon: LucideIcons.trash2,
                  bg: AppColors.noBg,
                  fg: AppColors.noFg,
                  onTap: () async {
                    final done = await showConfirmDelete(
                      context: context,
                      title: '¿Eliminar este aviso?',
                      warning: '«${a.title}» dejará de mostrarse a los acólitos.',
                      onConfirm: () =>
                          ref.read(announcementRepositoryProvider).delete(a.id),
                    );
                    if (done == true && context.mounted) {
                      AppToast.show(context, 'Aviso eliminado.');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
