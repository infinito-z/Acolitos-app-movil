import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/badges.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../masses/domain/mass.dart';
import '../../masses/presentation/attendance_ui.dart';
import '../../masses/presentation/mass_providers.dart';
import '../domain/attendance_history.dart';
import 'attendance_providers.dart';

/// "Asistencias" (administrador): roster por misa y corrección de registros.
class AdminRosterScreen extends ConsumerStatefulWidget {
  const AdminRosterScreen({super.key});

  @override
  ConsumerState<AdminRosterScreen> createState() => _AdminRosterScreenState();
}

class _AdminRosterScreenState extends ConsumerState<AdminRosterScreen> {
  String? _massId;

  @override
  Widget build(BuildContext context) {
    final masses = ref.watch(massesStreamProvider);
    final past = rosterMasses(masses.value ?? const []);
    final selected = past.where((m) => m.id == _massId).firstOrNull ??
        past.firstOrNull;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        NavyHeader(
          bottomPadding: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Asistencias',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Registro de los acólitos por misa',
                style: TextStyle(color: AppColors.onNavy, fontSize: 14),
              ),
              if (past.isNotEmpty) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: past.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => _MassChip(
                      mass: past[i],
                      selected: past[i].id == selected?.id,
                      onTap: () => setState(() => _massId = past[i].id),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: masses.hasError && !masses.hasValue
              ? const EmptyState(
                  icon: LucideIcons.wifiOff,
                  title: 'No se pudieron cargar las misas',
                  message: 'Revisa tu conexión e inténtalo de nuevo.',
                )
              : masses.isLoading && !masses.hasValue
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : selected == null
                      ? const EmptyState(
                          icon: LucideIcons.squareCheck,
                          title: 'Aún no hay misas realizadas',
                          message:
                              'Cuando pase la primera misa podrás ver y corregir sus asistencias.',
                        )
                      : _Roster(mass: selected),
        ),
      ],
    );
  }
}

class _MassChip extends StatelessWidget {
  const _MassChip({
    required this.mass,
    required this.selected,
    required this.onTap,
  });

  final Mass mass;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.navy : Colors.white;
    final title =
        mass.title.length > 16 ? '${mass.title.substring(0, 15)}…' : mass.title;
    return Material(
      color: selected ? AppColors.gold : const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      color: fg, fontSize: 13, fontWeight: FontWeight.w700)),
              Text(dayShort(mass.startsAt),
                  style: TextStyle(
                      color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Roster extends ConsumerWidget {
  const _Roster({required this.mass});

  final Mass mass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(rosterProvider(mass.id));
    final rows = roster.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Summary(mass: mass, rows: rows),
        const SizedBox(height: 12),
        if (roster.hasError && rows == null)
          const EmptyState(
            icon: LucideIcons.wifiOff,
            title: 'No se pudo cargar el registro',
            message: 'Revisa tu conexión e inténtalo de nuevo.',
          )
        else if (rows == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (rows.isEmpty)
          const EmptyState(
            icon: LucideIcons.users,
            title: 'Sin acólitos asignados',
            message: 'Esta misa no tiene acólitos asignados.',
          )
        else
          for (final r in rows) ...[
            _RosterTile(
              row: r,
              onTap: () => _correct(context, ref, r),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Future<void> _correct(BuildContext context, WidgetRef ref, RosterRow row) async {
    final done = await showSheetRoute<bool>(
      context,
      (_) => _CorrectionSheet(mass: mass, row: row),
    );
    if (done == true && context.mounted) {
      AppToast.show(context, 'Asistencia de ${row.firstNames.split(' ').first} corregida.');
    }
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.mass, required this.rows});

  final Mass mass;
  final List<RosterRow>? rows;

  @override
  Widget build(BuildContext context) {
    final s = RosterSummary.of(rows ?? const []);
    return AppCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mass.title,
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, height: 1.2),
          ),
          const SizedBox(height: 2),
          Text(
            '${dayLong(mass.startsAt)} · ${timeHm(mass.startsAt)} h',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  _Seg(s.attended, AppColors.okBar),
                  _Seg(s.missed, AppColors.noBar),
                  _Seg(s.pending, AppColors.gold),
                  if (s.total == 0) const Expanded(child: ColoredBox(color: AppColors.chip2)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Count('${s.attended} asistieron', AppColors.okFg),
              _Count('${s.missed} faltaron', AppColors.noFg),
              _Count('${s.pending} pend.', AppColors.pendingFg),
            ],
          ),
        ],
      ),
    );
  }
}

class _Seg extends StatelessWidget {
  const _Seg(this.flex, this.color);

  final int flex;
  final Color color;

  @override
  Widget build(BuildContext context) => flex == 0
      ? const SizedBox.shrink()
      : Expanded(flex: flex, child: ColoredBox(color: color));
}

class _Count extends StatelessWidget {
  const _Count(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700),
      );
}

class _RosterTile extends StatelessWidget {
  const _RosterTile({required this.row, required this.onTap});

  final RosterRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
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
                  row.initials,
                  size: 38,
                  bg: AppColors.navy,
                  fg: AppColors.goldLight,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.fullName,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${row.category.label} · ${row.yearlyPct}% anual',
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(stateOf(row.status)),
              ],
            ),
          ),
        ),
      );
}

/// Hoja de corrección: el admin fija Asistió / No asistió / Pendiente.
class _CorrectionSheet extends ConsumerStatefulWidget {
  const _CorrectionSheet({required this.mass, required this.row});

  final Mass mass;
  final RosterRow row;

  @override
  ConsumerState<_CorrectionSheet> createState() => _CorrectionSheetState();
}

class _CorrectionSheetState extends ConsumerState<_CorrectionSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _apply(AttendanceStatus? status) async {
    if (_busy) return;
    if (status == widget.row.status) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(attendanceRepositoryProvider)
          .setForAcolyte(widget.mass.id, widget.row.acolyteId, status);
      ref.invalidate(rosterProvider(widget.mass.id));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = mapError(e).message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.row.status;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            const Text(
              'Corregir asistencia',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.row.fullName} · ${widget.mass.title}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 16),
            _Option('Asistió', LucideIcons.check, current == AttendanceStatus.asistio,
                _busy ? null : () => _apply(AttendanceStatus.asistio)),
            const SizedBox(height: 8),
            _Option('No asistió', LucideIcons.x, current == AttendanceStatus.noAsistio,
                _busy ? null : () => _apply(AttendanceStatus.noAsistio)),
            const SizedBox(height: 8),
            _Option('Pendiente (quitar registro)', LucideIcons.clock, current == null,
                _busy ? null : () => _apply(null)),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.noBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.noFg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: const Text(
                'Cancelar',
                style: TextStyle(
                  color: AppColors.textSoft,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.label, this.icon, this.selected, this.onTap);

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Material(
          color: selected ? AppColors.cream : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
            side: BorderSide(
              color: selected ? AppColors.navy : AppColors.border,
              width: 2,
            ),
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.navy),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (selected)
                    const Icon(LucideIcons.check, size: 18, color: AppColors.goldText),
                ],
              ),
            ),
          ),
        ),
      );
}
