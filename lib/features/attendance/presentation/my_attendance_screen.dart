import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/stats.dart';
import '../../../core/widgets/status_pill.dart';
import '../../masses/domain/mass.dart';
import '../../masses/presentation/attendance_ui.dart';
import '../../masses/presentation/mass_providers.dart';
import '../domain/attendance_history.dart';
import '../domain/attendance_stats.dart';
import 'attendance_providers.dart';

/// "Mis asistencias": resumen, participación mensual e historial filtrable.
class MyAttendanceScreen extends ConsumerStatefulWidget {
  const MyAttendanceScreen({super.key});

  @override
  ConsumerState<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends ConsumerState<MyAttendanceScreen> {
  HistoryFilter _filter = HistoryFilter.todas;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(myStatsProvider);
    final monthly = ref.watch(myMonthlyProvider);
    final entries = ref.watch(massEntriesProvider);
    final history = attendanceHistory(
      entries.value ?? const [],
      filter: _filter,
    );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Header(stats: stats.value ?? AttendanceStats.empty),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stats.hasError && !stats.hasValue)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudieron cargar tus estadísticas',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  ),
                ),
              _MonthlyCard(monthly: monthly),
              const SizedBox(height: 22),
              const Text(
                'Historial',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _FilterRow(
                selected: _filter,
                onChanged: (f) => setState(() => _filter = f),
              ),
              const SizedBox(height: 12),
              if (entries.hasError && !entries.hasValue)
                const EmptyState(
                  icon: LucideIcons.wifiOff,
                  title: 'No se pudo cargar el historial',
                  message: 'Revisa tu conexión e inténtalo de nuevo.',
                )
              else if (entries.isLoading && !entries.hasValue)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (history.isEmpty)
                const EmptyState(
                  icon: LucideIcons.squareCheck,
                  title: 'Sin registros',
                  message: 'No hay misas con este estado todavía.',
                )
              else
                for (final e in history) ...[
                  _HistoryRow(entry: e),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.stats});

  final AttendanceStats stats;

  @override
  Widget build(BuildContext context) {
    return NavyHeader(
      bottomPadding: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Mis asistencias',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            monthYearOf(limaNow()),
            style: const TextStyle(color: AppColors.onNavy, fontSize: 14),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              ProgressRing(percent: stats.pct),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    _StatLine('Asistí', stats.attended),
                    const SizedBox(height: 8),
                    _StatLine('No asistí', stats.missed),
                    const SizedBox(height: 8),
                    _StatLine('Pendientes', stats.pending),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: AppColors.onNavy, fontSize: 14)),
          Text('$value',
              style: const TextStyle(
                  color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
        ],
      );
}

class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard({required this.monthly});

  final AsyncValue<List<MonthlyPoint>> monthly;

  @override
  Widget build(BuildContext context) {
    final points = monthly.value ?? const <MonthlyPoint>[];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Participación mensual',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (points.isEmpty)
            Text(
              monthly.hasError
                  ? 'No se pudo cargar la participación.'
                  : monthly.isLoading
                      ? 'Cargando…'
                      : 'Aún no hay registros.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            )
          else
            BarChartMini(
              data: [
                for (var i = 0; i < points.length; i++)
                  BarDatum(
                    monthShortOf(points[i].monthStart.month),
                    points[i].pct,
                    highlight: i == points.length - 1,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.selected, required this.onChanged});

  final HistoryFilter selected;
  final ValueChanged<HistoryFilter> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in HistoryFilter.values)
            Material(
              color: f == selected ? AppColors.navy : AppColors.surface,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onChanged(f),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    f.label,
                    style: TextStyle(
                      color: f == selected ? Colors.white : AppColors.navy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final MassEntry entry;

  @override
  Widget build(BuildContext context) {
    final m = entry.mass;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/misa/${m.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              DateBadge(day: dayOfMonth(m.startsAt), month: monthAbbr(m.startsAt)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${dayShort(m.startsAt)} · ${timeHm(m.startsAt)} h',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(stateOf(entry.status)),
            ],
          ),
        ),
      ),
    );
  }
}
