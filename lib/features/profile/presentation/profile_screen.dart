import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../../core/widgets/stats.dart';
import '../../../core/widgets/status_pill.dart';
import '../../attendance/domain/attendance_history.dart';
import '../../attendance/domain/attendance_stats.dart';
import '../../attendance/presentation/attendance_providers.dart';
import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../masses/domain/mass.dart';
import '../../masses/presentation/attendance_ui.dart';
import '../../masses/presentation/mass_providers.dart';
import '../domain/profile_details.dart';
import 'edit_contact_sheet.dart';
import 'profile_providers.dart';

/// Perfil: identidad, foto, datos personales, estadísticas e historial reciente.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final details =
        ref.watch(profileDetailsProvider).value ?? ProfileDetails.empty;
    final isAdmin = profile?.isAdmin ?? false;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        NavyHeader(
          bottomPadding: 30,
          child: Column(
            children: [
              _Avatar(profile: profile),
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
                  if (isAdmin)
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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isAdmin) ...[
                const _StatsRow(),
                const SizedBox(height: 12),
              ],
              if (profile != null) _InfoCard(profile: profile, details: details),
              const SizedBox(height: 12),
              PrimaryButton(
                'Editar datos de contacto',
                icon: LucideIcons.pencil,
                onPressed: () => showEditContactSheet(context, current: details),
              ),
              const SizedBox(height: 8),
              OutlineButton(
                'Mi disponibilidad',
                icon: LucideIcons.calendarCheck,
                onPressed: () => context.push('/disponibilidad'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Nombre, fechas y grupo los modifica el administrador.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (!isAdmin) ...[
                const SizedBox(height: 18),
                const _RecentHistory(),
              ],
              const SizedBox(height: 18),
              OutlineButton(
                'Cerrar sesión',
                color: AppColors.textSoft,
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Avatar extends ConsumerStatefulWidget {
  const _Avatar({required this.profile});

  final Profile? profile;

  @override
  ConsumerState<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends ConsumerState<_Avatar> {
  bool _busy = false;

  Future<void> _change() async {
    if (_busy) return;
    final picked = await ref.read(imagePickerProvider)();
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(picked.bytes, extension: picked.extension);
      ref.invalidate(currentProfileProvider);
      ref.invalidate(avatarUrlProvider);
      if (mounted) AppToast.show(context, 'Foto de perfil actualizada.');
    } catch (e) {
      if (mounted) AppToast.show(context, mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final url = ref.watch(avatarUrlProvider(p?.avatarPath)).value;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InitialsAvatar(
          p?.initials ?? '',
          size: 104,
          image: url == null ? null : CachedNetworkImageProvider(url),
        ),
        if (_busy)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0x8812214A),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Semantics(
            button: true,
            label: 'Cambiar foto',
            child: Material(
              color: AppColors.gold,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.navy, width: 3),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _change,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(LucideIcons.camera, size: 16, color: AppColors.navy),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsRow extends ConsumerWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(myStatsProvider).value ?? AttendanceStats.empty;
    return Row(
      children: [
        Expanded(
          child: StatTile(
            value: '${s.pct}%',
            label: 'Asistencia',
            bg: AppColors.cream,
            labelColor: const Color(0xFF5A4812),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: StatTile(value: '${s.attended}', label: 'Misas servidas')),
        const SizedBox(width: 10),
        Expanded(child: StatTile(value: '${s.missed}', label: 'Inasistencias')),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.profile, required this.details});

  final Profile profile;
  final ProfileDetails details;

  @override
  Widget build(BuildContext context) {
    final birth = details.birthDate;
    final years = completedYears(profile.joinedOn);
    final rows = <(String, String)>[
      if (birth != null) ('Edad', '${completedYears(birth)} años'),
      ('Fecha de nacimiento', birth == null ? '—' : dateLongOf(birth)),
      (
        'Fecha de ingreso',
        '${dateLongOf(profile.joinedOn)} · ${years == 1 ? '1 año' : '$years años'}',
      ),
      ('Categoría', profile.category.label),
      ('Teléfono', _orDash(details.phone)),
      ('Correo', _orDash(profile.email)),
      ('Dirección', _orDash(details.address)),
    ];
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      radius: 22,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : const Border(
                        bottom: BorderSide(color: AppColors.divider, width: 1.5),
                      ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    rows[i].$1,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Flexible(
                    child: Text(
                      rows[i].$2,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _orDash(String? v) => (v == null || v.trim().isEmpty) ? '—' : v;
}

class _RecentHistory extends ConsumerWidget {
  const _RecentHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(massEntriesProvider).value ?? const <MassEntry>[];
    final recent = attendanceHistory(entries).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Historial reciente',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            TextButton(
              onPressed: () => context.go('/asistencias'),
              child: const Text(
                'Ver todo',
                style: TextStyle(
                  color: AppColors.goldText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (recent.isEmpty)
          const Text(
            'Aún no tienes misas en tu historial.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          )
        else
          for (final e in recent) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.mass.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dayShort(e.mass.startsAt)} · ${timeHm(e.mass.startsAt)} h',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(stateOf(e.status)),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
