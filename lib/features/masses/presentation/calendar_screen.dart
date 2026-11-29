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
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../../core/widgets/segmented_pill.dart';
import '../../../core/widgets/status_pill.dart';
import '../../liturgy/liturgical_ui.dart';
import '../../personal_events/domain/personal_event.dart';
import '../../personal_events/presentation/event_form_sheet.dart';
import '../../personal_events/presentation/personal_event_providers.dart';
import '../domain/calendar_grid.dart';
import '../domain/mass.dart';
import 'attendance_ui.dart';
import 'calendar_controller.dart';
import 'mass_providers.dart';

/// Calendario: misas oficiales y, en "Mi calendario", eventos privados.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cal = ref.watch(calendarControllerProvider);
    final entries = ref.watch(massEntriesProvider);
    final events = ref.watch(personalEventsProvider);
    final byDay = groupByDay(entries.value ?? const []);
    // Los eventos privados solo se cargan/mezclan en "Mi calendario".
    final eventsByDay = cal.personal
        ? groupEventsByDay(events.value ?? const [])
        : const <DateTime, List<PersonalEvent>>{};
    final dayMasses = byDay[cal.selected] ?? const <MassEntry>[];
    final dayEvents = eventsByDay[cal.selected] ?? const <PersonalEvent>[];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        NavyHeader(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Calendario',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              SegmentedPill(
                labels: const ['Misas oficiales', 'Mi calendario'],
                selected: cal.personal ? 1 : 0,
                onChanged: (i) => ref
                    .read(calendarControllerProvider.notifier)
                    .setPersonal(i == 1),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            radius: 24,
            child: Column(
              children: [
                _MonthBar(cal: cal),
                const SizedBox(height: 10),
                const _WeekdayRow(),
                const SizedBox(height: 4),
                _MonthGrid(cal: cal, byDay: byDay, eventsByDay: eventsByDay),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      const _LegendDot('Misa oficial', AppColors.gold),
                      if (cal.personal)
                        const _LegendDot('Evento personal (privado)', AppColors.personal),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dayLong(fromLimaDate(cal.selected)),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        LiturgicalLine(
                          instant: fromLimaDate(cal.selected),
                          color: AppColors.textSoft,
                        ),
                      ],
                    ),
                  ),
                  if (cal.personal)
                    _AddEventButton(
                      onTap: () => showEventSheet(context, day: cal.selected),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ..._dayContent(context, ref, cal, entries, events, dayMasses, dayEvents),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _dayContent(
    BuildContext context,
    WidgetRef ref,
    CalendarState cal,
    AsyncValue<List<MassEntry>> entries,
    AsyncValue<List<PersonalEvent>> events,
    List<MassEntry> dayMasses,
    List<PersonalEvent> dayEvents,
  ) {
    if (entries.hasError && !entries.hasValue) {
      return const [
        EmptyState(
          icon: LucideIcons.wifiOff,
          title: 'No se pudo cargar el calendario',
          message: 'Revisa tu conexión e inténtalo de nuevo.',
        ),
      ];
    }
    final loading = (entries.isLoading && !entries.hasValue) ||
        (cal.personal && events.isLoading && !events.hasValue);
    if (loading) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }
    final out = <Widget>[
      for (final e in dayMasses) ...[_MassTile(e), const SizedBox(height: 10)],
      for (final ev in dayEvents) ...[_EventTile(ev), const SizedBox(height: 10)],
    ];
    if (cal.personal && events.hasError && !events.hasValue) {
      out.add(const Text(
        'No se pudieron cargar tus eventos personales.',
        style: TextStyle(color: AppColors.noFg, fontSize: 13, fontWeight: FontWeight.w700),
      ));
    }
    if (out.isEmpty) {
      out.add(
        EmptyState(
          icon: LucideIcons.calendar,
          title: cal.personal ? 'Día libre' : 'Sin misas este día',
          message: cal.personal
              ? 'No tienes eventos ni misas. Toca «Evento» para añadir un recordatorio privado.'
              : 'El administrador no ha programado misas en esta fecha.',
        ),
      );
    }
    return out;
  }
}

/// Mediodía de Lima de una fecha sin hora, como instante UTC (para formatear).
DateTime fromLimaDate(DateTime day) =>
    fromLima(DateTime.utc(day.year, day.month, day.day, 12));

class _AddEventButton extends StatelessWidget {
  const _AddEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.personal,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(10, 9, 14, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.plus, size: 18, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  'Evento',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _MonthBar extends ConsumerWidget {
  const _MonthBar({required this.cal});

  final CalendarState cal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(calendarControllerProvider.notifier);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _RoundIcon(
          icon: LucideIcons.chevronLeft,
          label: 'Mes anterior',
          onTap: () => ctrl.shiftMonth(-1),
        ),
        Text(
          '${monthNames[cal.month - 1]} ${cal.year}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        _RoundIcon(
          icon: LucideIcons.chevronRight,
          label: 'Mes siguiente',
          onTap: () => ctrl.shiftMonth(1),
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Material(
          color: AppColors.chip,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(icon, size: 18, color: AppColors.navy),
            ),
          ),
        ),
      );
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final d in const ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'])
            Expanded(
              child: Center(
                child: Text(
                  d,
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
        ],
      );
}

class _MonthGrid extends ConsumerWidget {
  const _MonthGrid({
    required this.cal,
    required this.byDay,
    required this.eventsByDay,
  });

  final CalendarState cal;
  final Map<DateTime, List<MassEntry>> byDay;
  final Map<DateTime, List<PersonalEvent>> eventsByDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cells = buildMonthGrid(cal.year, cal.month);
    final today = limaDate(DateTime.now());
    final rows = cells.length ~/ 7;
    return Column(
      children: [
        for (var r = 0; r < rows; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: _DayCell(
                      cell: cells[r * 7 + c],
                      selected: cells[r * 7 + c].date == cal.selected,
                      isToday: cells[r * 7 + c].date == today,
                      hasMass: byDay.containsKey(cells[r * 7 + c].date),
                      hasEvent: eventsByDay.containsKey(cells[r * 7 + c].date),
                      onTap: () => ref
                          .read(calendarControllerProvider.notifier)
                          .select(cells[r * 7 + c].date),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.cell,
    required this.selected,
    required this.isToday,
    required this.hasMass,
    required this.hasEvent,
    required this.onTap,
  });

  final CalendarCell cell;
  final bool selected;
  final bool isToday;
  final bool hasMass;
  final bool hasEvent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : cell.inMonth
            ? AppColors.navy
            : const Color(0xFFB3BACB);
    return Semantics(
      button: true,
      selected: selected,
      label: '${cell.date.day}${hasMass ? ', hay misa' : ''}${hasEvent ? ', hay evento' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 46,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? AppColors.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: isToday && !selected
                ? Border.all(color: AppColors.gold, width: 2)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${cell.date.day}',
                style: TextStyle(
                  color: fg,
                  fontSize: 15,
                  height: 1,
                  fontWeight:
                      isToday || selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (hasMass)
                      _Dot(selected ? AppColors.goldLight : AppColors.gold),
                    if (hasMass && hasEvent) const SizedBox(width: 3),
                    if (hasEvent)
                      _Dot(selected ? const Color(0xFFAEB9FF) : AppColors.personal),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
}

class _MassTile extends StatelessWidget {
  const _MassTile(this.e);

  final MassEntry e;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.push('/misa/${e.mass.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                TimeBadge(timeHm(e.mass.startsAt)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.mass.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        e.mass.location,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                      if (e.mass.isDraft) ...[
                        const SizedBox(height: 7),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: TagPill('Borrador', bg: AppColors.pendingBg, fg: AppColors.pendingFg),
                        ),
                      ],
                      if (e.assigned) ...[
                        const SizedBox(height: 7),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: StatusPill(stateOf(e.status)),
                        ),
                      ],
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

/// Evento privado: tarjeta índigo; tocar edita, la papelera elimina (con confirmación).
class _EventTile extends ConsumerWidget {
  const _EventTile(this.event);

  final PersonalEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = (event.location?.trim().isNotEmpty ?? false)
        ? event.location!.trim()
        : 'Sin lugar';
    return Material(
      color: AppColors.personalBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showEventSheet(
          context,
          day: limaDate(event.startsAt),
          existing: event,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              TimeBadge(
                timeHm(event.startsAt),
                bg: AppColors.personal,
                fg: Colors.white,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        color: Color(0xFF1F2A66),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      place,
                      style: const TextStyle(color: Color(0xFF4A55A0), fontSize: 13),
                    ),
                    const SizedBox(height: 7),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: PrivateTag(),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Eliminar evento',
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async {
                      final done = await showConfirmDelete(
                        context: context,
                        title: '¿Eliminar este evento?',
                        warning: '«${event.title}» se quitará de tu calendario privado '
                            'y se cancelará su recordatorio.',
                        onConfirm: () => deletePersonalEvent(ref, event.id),
                      );
                      if (done == true && context.mounted) {
                        AppToast.show(context, 'Evento eliminado.');
                      }
                    },
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(LucideIcons.trash2, size: 16, color: AppColors.noFg),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
