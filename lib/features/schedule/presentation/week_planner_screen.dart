import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../liturgy/liturgical_ui.dart';
import '../../masses/domain/mass.dart';
import '../../masses/presentation/mass_providers.dart';
import '../domain/schedule.dart';
import 'base_schedule_sheet.dart';
import 'schedule_providers.dart';

/// Horario semanal (admin): generar el borrador de lunes a domingo según la
/// disponibilidad, revisarlo y publicarlo.
class WeekPlannerScreen extends ConsumerStatefulWidget {
  const WeekPlannerScreen({super.key});

  @override
  ConsumerState<WeekPlannerScreen> createState() => _WeekPlannerScreenState();
}

class _WeekPlannerScreenState extends ConsumerState<WeekPlannerScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await action();
      if (msg != null && mounted) AppToast.show(context, msg);
    } catch (e) {
      if (mounted) setState(() => _error = mapError(e).message);
    } finally {
      ref.invalidate(weekMassesProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _generate(DateTime monday, WeekMasses week) async {
    final repo = ref.read(scheduleRepositoryProvider);
    final slots = await ref.read(massSlotsProvider.future);
    final availability = await repo.availabilityBySlot();
    final active = await ref.read(massRepositoryProvider).activeAcolytes();
    final plan = planWeek(
      monday: monday,
      slots: slots,
      availability: availability,
      activeIds: {for (final a in active) a.id},
      existing: {for (final m in week.masses) m.startsAt},
    );
    if (plan.isEmpty) return 'Esta semana ya tiene todas las misas del horario base.';
    final n = await repo.createDrafts(plan);
    return 'Borrador listo: $n ${n == 1 ? 'misa' : 'misas'}. Revísalo y publícalo.';
  }

  Future<String?> _publish(DateTime monday) async {
    final r = weekRange(monday);
    final n = await ref.read(scheduleRepositoryProvider).publishDrafts(r.from, r.to);
    return 'Semana publicada ($n ${n == 1 ? 'misa' : 'misas'}). Se avisó a los acólitos.';
  }

  Future<void> _discard(DateTime monday, int drafts) async {
    final r = weekRange(monday);
    final done = await showConfirmDelete(
      context: context,
      title: '¿Descartar el borrador?',
      warning: 'Se borrarán $drafts ${drafts == 1 ? 'misa' : 'misas'} en borrador de esta semana. '
          'Las misas ya publicadas no se tocan.',
      confirmLabel: 'Descartar',
      onConfirm: () async {
        await ref.read(scheduleRepositoryProvider).discardDrafts(r.from, r.to);
      },
    );
    ref.invalidate(weekMassesProvider);
    if (done == true && mounted) AppToast.show(context, 'Borrador descartado.');
  }

  @override
  Widget build(BuildContext context) {
    final monday = ref.watch(plannerWeekProvider);
    final week = ref.watch(weekMassesProvider);
    final slots = ref.watch(massSlotsProvider).value ?? const <MassSlot>[];
    final data = week.value;
    final sunday = DateTime.utc(monday.year, monday.month, monday.day + 6);

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.navy,
        onRefresh: () async {
          ref.invalidate(massSlotsProvider);
          ref.invalidate(weekMassesProvider);
          await ref.read(weekMassesProvider.future);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            NavyHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BackPill(label: 'Panel', onPressed: () => context.pop()),
                  const SizedBox(height: 16),
                  const Text(
                    'Horario semanal',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _WeekArrow(
                        icon: LucideIcons.chevronLeft,
                        label: 'Semana anterior',
                        onTap: _busy ? null : () => ref.read(plannerWeekProvider.notifier).shift(-1),
                      ),
                      Expanded(
                        child: Text(
                          _rangeLabel(monday, sunday),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      _WeekArrow(
                        icon: LucideIcons.chevronRight,
                        label: 'Semana siguiente',
                        onTap: _busy ? null : () => ref.read(plannerWeekProvider.notifier).shift(1),
                      ),
                    ],
                  ),
                  if (data != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _summary(data),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.onNavy, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (week.hasError && data == null)
                    const EmptyState(
                      icon: LucideIcons.wifiOff,
                      title: 'No se pudo cargar la semana',
                      message: 'Desliza hacia abajo para reintentar.',
                    )
                  else if (data == null)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    ..._actions(monday, data, slots),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      _ErrorBox(_error!),
                    ],
                    const SizedBox(height: 18),
                    for (var i = 0; i < 7; i++)
                      _DayBlock(
                        date: DateTime.utc(monday.year, monday.month, monday.day + i),
                        masses: [
                          for (final m in data.masses)
                            if (limaDate(m.startsAt) ==
                                DateTime.utc(monday.year, monday.month, monday.day + i))
                              m,
                        ],
                        crews: data.crews,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(DateTime monday, WeekMasses data, List<MassSlot> slots) {
    final existing = {for (final m in data.masses) m.startsAt};
    final missing = planWeek(
      monday: monday,
      slots: slots,
      availability: const {},
      activeIds: const {},
      existing: existing,
    ).length;
    final drafts = data.drafts.length;
    return [
      if (missing > 0)
        GoldButton(
          _busy ? 'Generando…' : 'Generar borrador ($missing ${missing == 1 ? 'misa' : 'misas'})',
          icon: LucideIcons.sparkles,
          onPressed: _busy ? null : () => _run(() => _generate(monday, data)),
        ),
      if (drafts > 0) ...[
        if (missing > 0) const SizedBox(height: 10),
        PrimaryButton(
          _busy ? 'Publicando…' : 'Publicar semana ($drafts en borrador)',
          icon: LucideIcons.send,
          onPressed: _busy ? null : () => _run(() => _publish(monday)),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : () => _discard(monday, drafts),
          child: const Text(
            'Descartar borrador',
            style: TextStyle(color: AppColors.noFg, fontWeight: FontWeight.w800),
          ),
        ),
      ],
      if (missing == 0 && drafts == 0)
        const Text(
          'Semana publicada. Toca una misa para cambiar sus acólitos.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      const SizedBox(height: 8),
      OutlineButton(
        'Horario base',
        icon: LucideIcons.settings2,
        onPressed: () => showBaseScheduleSheet(context),
      ),
      const SizedBox(height: 6),
      const Text(
        'Al generar, cada acólito va a una de las misas que marcó en su disponibilidad '
        '(a más de una solo si no alcanza para cubrirlas todas). '
        'Puedes cambiar los asignados de cada misa antes de publicar; '
        'se publica solo si todas tienen al menos un acólito.',
        style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
      ),
    ];
  }

  static String _summary(WeekMasses w) {
    if (w.masses.isEmpty) return 'Sin misas esta semana';
    final parts = [
      '${w.masses.length} ${w.masses.length == 1 ? 'misa' : 'misas'}',
      if (w.drafts.isNotEmpty) '${w.drafts.length} en borrador',
      if (w.empty.isNotEmpty) '${w.empty.length} sin acólitos',
    ];
    return parts.join(' · ');
  }

  static String _rangeLabel(DateTime a, DateTime b) {
    final from = dateLongOf(a).split(' de ');
    final to = dateLongOf(b).split(' de ');
    // "30 de noviembre de 2026" -> "30 nov – 6 dic 2026"
    String short(List<String> p) => '${p[0]} ${p[1].substring(0, 3)}';
    return '${short(from)} – ${short(to)} ${to.last}';
  }
}

class _WeekArrow extends StatelessWidget {
  const _WeekArrow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: const Color(0x1FFFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 20, color: Colors.white),
            ),
          ),
        ),
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.noBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          message,
          style: const TextStyle(color: AppColors.noFg, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      );
}

class _DayBlock extends StatelessWidget {
  const _DayBlock({required this.date, required this.masses, required this.crews});

  /// Fecha de Lima (UTC a medianoche).
  final DateTime date;
  final List<Mass> masses;
  final Map<String, List<AcolyteSummary>> crews;

  @override
  Widget build(BuildContext context) {
    final noon = fromLima(DateTime.utc(date.year, date.month, date.day, 12));
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            dayLong(noon),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          LiturgicalLine(instant: noon, color: AppColors.textSoft),
          const SizedBox(height: 8),
          if (masses.isEmpty)
            const Text(
              'Sin misas',
              style: TextStyle(color: AppColors.textFaint, fontSize: 13),
            )
          else
            for (final m in masses) ...[
              _MassTile(mass: m, crew: crews[m.id] ?? const []),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _MassTile extends StatelessWidget {
  const _MassTile({required this.mass, required this.crew});

  final Mass mass;
  final List<AcolyteSummary> crew;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.push('/misa/${mass.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TimeBadge(timeHm(mass.startsAt)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              mass.title,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 6),
                          mass.isDraft
                              ? const TagPill('Borrador', bg: AppColors.pendingBg, fg: AppColors.pendingFg)
                              : const TagPill('Publicada', bg: AppColors.okBg, fg: AppColors.okFg),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (crew.isEmpty)
                        const Row(
                          children: [
                            Icon(LucideIcons.triangleAlert, size: 14, color: AppColors.noFg),
                            SizedBox(width: 4),
                            Text(
                              'Sin acólitos: asigna al menos uno',
                              style: TextStyle(color: AppColors.noFg, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ],
                        )
                      else
                        Text(
                          crew.map((a) => a.shortName).join(' · '),
                          style: const TextStyle(color: AppColors.textSoft, fontSize: 13),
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
