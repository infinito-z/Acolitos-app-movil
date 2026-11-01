import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../../core/widgets/stats.dart';
import '../../../core/widgets/status_pill.dart';
import '../../announcements/domain/announcement.dart';
import '../../announcements/presentation/announcement_providers.dart';
import '../../announcements/presentation/announcement_style.dart';
import '../../attendance/domain/attendance_window.dart';
import '../../attendance/presentation/attendance_providers.dart';
import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../attendance/domain/attendance_stats.dart';
import '../../masses/domain/mass.dart';
import '../../masses/domain/mass_selectors.dart';
import '../../masses/presentation/attendance_ui.dart';
import '../../masses/presentation/calendar_controller.dart';
import '../../personal_events/presentation/personal_event_providers.dart';
import '../../masses/presentation/mass_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final isAdmin = profile?.isAdmin ?? false;
    final masses = ref.watch(upcomingMassesProvider);
    final stats = ref.watch(myStatsProvider);
    final news = ref.watch(announcementsProvider);

    return RefreshIndicator(
      color: AppColors.navy,
      onRefresh: () async {
        ref.invalidate(massesStreamProvider);
        ref.invalidate(myAssignmentsProvider);
        ref.invalidate(myStatsProvider);
        await ref.read(myAssignmentsProvider.future);
      },
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _Header(profile: profile),
          // La tarjeta de "próxima misa" se superpone 38 px a la cabecera.
          Transform.translate(
            offset: const Offset(0, -38),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NextMassCard(
                    masses: masses,
                    isAdmin: isAdmin,
                  ),
                  if (!isAdmin) ...[
                    const SizedBox(height: 20),
                    _MiniStats(stats: stats),
                  ],
                  ..._pinned(news),
                  const SizedBox(height: 24),
                  _Upcoming(masses: masses, isAdmin: isAdmin),
                  if (isAdmin) ...[
                    const SizedBox(height: 20),
                    const _AdminShortcut(),
                  ],
                  const SizedBox(height: 24),
                  _News(news: news),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _pinned(AsyncValue<List<Announcement>> news) {
    final pinned = news.value?.where((a) => a.isPinned).firstOrNull;
    if (pinned == null) return const [];
    return [
      const SizedBox(height: 20),
      _PinnedCard(pinned),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});

  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    return NavyHeader(
      bottomPadding: 58,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(profile?.initials ?? ''),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hola, ${profile?.firstName ?? ''}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      dayLong(DateTime.now()),
                      style: const TextStyle(
                        color: AppColors.onNavy,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Notificaciones',
                child: Material(
                  color: const Color(0x1FFFFFFF),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    // Las notificaciones llegan en la Fase 9.
                    onTap: () => AppToast.show(context, 'No tienes notificaciones nuevas.'),
                    child: const SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(LucideIcons.bell, size: 20, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'PARROQUIA SAN JUAN MACÍAS',
            style: TextStyle(
              color: AppColors.goldKicker,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextMassCard extends StatelessWidget {
  const _NextMassCard({required this.masses, required this.isAdmin});

  final AsyncValue<List<MassEntry>> masses;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      radius: 24,
      child: masses.when(
        loading: () => const SizedBox(
          height: 96,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, _) => const _CardMessage(
          title: 'No se pudieron cargar las misas',
          text: 'Desliza hacia abajo para reintentar.',
        ),
        data: (all) {
          final next = nextMass(visibleMasses(all, isAdmin: isAdmin));
          if (next == null) {
            return const _CardMessage(
              title: 'Sin misas próximas',
              text: 'Cuando se programe una nueva misa aparecerá aquí.',
            );
          }
          final m = next.mass;
          final canRegister = !isAdmin &&
              next.assigned &&
              isAttendanceWindowOpen(m.startsAt) &&
              next.status == null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isAdmin ? 'PRÓXIMA MISA' : 'TU PRÓXIMA MISA',
                    style: const TextStyle(
                      color: AppColors.goldText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  if (next.assigned) StatusPill(stateOf(next.status)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                m.title,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _MetaItem(LucideIcons.clock, relativeWhen(m.startsAt)),
                  _MetaItem(LucideIcons.mapPin, m.location),
                ],
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                canRegister ? 'Registrar asistencia' : 'Ver detalle',
                trailing: LucideIcons.chevronRight,
                onPressed: () => context.push('/misa/${m.id}'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.gold),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: AppColors.textSoft,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
}

class _CardMessage extends StatelessWidget {
  const _CardMessage({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ],
          ),
        ),
      );
}

class _MiniStats extends StatelessWidget {
  const _MiniStats({required this.stats});

  final AsyncValue<AttendanceStats> stats;

  @override
  Widget build(BuildContext context) {
    final s = stats.value;
    String v(int? x) => s == null ? '–' : '$x';
    return Row(
      children: [
        Expanded(
          child: StatTile(value: v(s?.attended), label: 'Misas servidas'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(value: v(s?.upcoming), label: 'Misas por venir'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(
            value: s == null ? '–' : '${s.pct}%',
            label: 'Tu asistencia',
          ),
        ),
      ],
    );
  }
}

class _PinnedCard extends StatelessWidget {
  const _PinnedCard(this.a);

  final Announcement a;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryPill(
                  a.category.label,
                  bg: AppColors.navy,
                  fg: AppColors.goldLight,
                ),
                const SizedBox(width: 8),
                Text(
                  dayShort(a.publishedAt),
                  style: const TextStyle(
                    color: Color(0xFF6B5516),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              a.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              a.body,
              style: const TextStyle(
                color: Color(0xFF3D3A2C),
                fontSize: 14,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
}

/// Una actividad próxima: misa oficial o evento personal (privado).
class _Activity {
  const _Activity({
    required this.at,
    required this.title,
    required this.isMass,
    required this.onTap,
  });

  final DateTime at;
  final String title;
  final bool isMass;
  final VoidCallback onTap;
}

class _Upcoming extends ConsumerWidget {
  const _Upcoming({required this.masses, required this.isAdmin});

  final AsyncValue<List<MassEntry>> masses;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(personalEventsProvider).value ?? const [];
    final from = startOfTodayLimaUtc();

    final all = <_Activity>[
      for (final e in visibleMasses(masses.value ?? const [], isAdmin: isAdmin))
        _Activity(
          at: e.mass.startsAt,
          title: e.mass.title,
          isMass: true,
          onTap: () => context.push('/misa/${e.mass.id}'),
        ),
      for (final ev in events)
        if (!ev.startsAt.isBefore(from))
          _Activity(
            at: ev.startsAt,
            title: ev.title,
            isMass: false,
            onTap: () {
              // Abre "Mi calendario" en el día del evento.
              ref
                  .read(calendarControllerProvider.notifier)
                  .jumpTo(limaDate(ev.startsAt), personal: true);
              context.go('/calendario');
            },
          ),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final items = all.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tus próximas actividades',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty && masses.hasValue)
          const EmptyState(
            icon: LucideIcons.calendar,
            title: 'Sin actividades próximas',
            message: 'Tus misas asignadas y tus eventos aparecerán aquí.',
          )
        else
          for (final a in items) ...[
            ActivityTile(
              leading: DateBadge(
                day: dayOfMonth(a.at),
                month: monthAbbr(a.at),
                bg: a.isMass ? AppColors.chip2 : AppColors.personalBg,
                fg: a.isMass ? AppColors.navy : AppColors.personalFg,
              ),
              title: a.title,
              subtitle: '${dayShort(a.at)} · ${timeHm(a.at)} h',
              trailing: a.isMass
                  ? const TagPill('Misa', bg: AppColors.navy, fg: AppColors.goldLight)
                  : const TagPill(
                      'Personal',
                      bg: AppColors.personalBg,
                      fg: AppColors.personalFg,
                    ),
              onTap: a.onTap,
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _AdminShortcut extends StatelessWidget {
  const _AdminShortcut();

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.go('/admin'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.shieldCheck,
                      size: 22, color: AppColors.navy),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Panel de administración',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Misas, avisos y asistencias',
                        style: TextStyle(color: AppColors.onNavy, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _News extends StatefulWidget {
  const _News({required this.news});

  final AsyncValue<List<Announcement>> news;

  @override
  State<_News> createState() => _NewsState();
}

class _NewsState extends State<_News> {
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final list = widget.news.value?.where((a) => !a.isPinned).toList() ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Noticias y avisos',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (widget.news.isLoading && list.isEmpty)
          const Center(child: Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          ))
        else if (widget.news.hasError)
          const EmptyState(
            icon: LucideIcons.wifiOff,
            title: 'No se pudieron cargar los avisos',
            message: 'Revisa tu conexión.',
          )
        else if (list.isEmpty)
          const EmptyState(
            icon: LucideIcons.megaphone,
            title: 'Sin avisos por ahora',
            message: 'Los comunicados de la coordinación aparecerán aquí.',
          )
        else
          for (final a in list) ...[
            _NewsCard(
              a,
              expanded: _open.contains(a.id),
              onToggle: () => setState(() {
                if (!_open.remove(a.id)) _open.add(a.id);
              }),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard(this.a, {required this.expanded, required this.onToggle});

  final Announcement a;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => AppCard(
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnnouncementPill(a.category),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dayShort(a.publishedAt),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: expanded ? 'Ver menos' : 'Ver más',
                  child: Material(
                    color: AppColors.chip,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onToggle,
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: Icon(
                          expanded
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 16,
                          color: AppColors.navy,
                        ),
                      ),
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
            if (expanded) ...[
              const SizedBox(height: 8),
              Text(
                a.body,
                style: const TextStyle(
                  color: Color(0xFF44506F),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      );
}
