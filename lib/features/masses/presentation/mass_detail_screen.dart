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
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../../core/widgets/pills.dart';
import '../../../core/widgets/status_pill.dart';
import '../../attendance/domain/attendance_window.dart';
import '../../attendance/presentation/attendance_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../liturgy/liturgical_ui.dart';
import '../domain/mass.dart';
import 'attendance_ui.dart';
import 'mass_form_sheet.dart';
import 'mass_providers.dart';

class MassDetailScreen extends ConsumerWidget {
  const MassDetailScreen({super.key, required this.massId});

  final String massId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(massDetailProvider(massId));
    final isAdmin = ref.watch(currentProfileProvider).value?.isAdmin ?? false;

    return Scaffold(
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Message(
          icon: LucideIcons.wifiOff,
          title: 'No se pudo cargar la misa',
          text: 'Revisa tu conexión e inténtalo de nuevo.',
          onBack: () => _back(context),
        ),
        data: (d) => d == null
            ? _Message(
                icon: LucideIcons.calendarX,
                title: 'Esta misa ya no existe',
                text: 'Pudo ser eliminada por la coordinación.',
                onBack: () => _back(context),
              )
            : _Body(detail: d, isAdmin: isAdmin, onBack: () => _back(context)),
      ),
    );
  }

  void _back(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/inicio');
}

class _Body extends ConsumerWidget {
  const _Body({required this.detail, required this.isAdmin, required this.onBack});

  final MassDetail detail;
  final bool isAdmin;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = detail.entry.mass;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        NavyHeader(
          bottomPadding: 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BackPill(onPressed: onBack),
              const SizedBox(height: 18),
              Row(
                children: [
                  const TagPill('MISA OFICIAL', bg: AppColors.gold, fg: AppColors.navy),
                  if (m.isDraft) ...[
                    const SizedBox(width: 6),
                    const TagPill('BORRADOR', bg: AppColors.pendingBg, fg: AppColors.pendingFg),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                m.title,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${dayLong(m.startsAt)} de ${toLima(m.startsAt).year}',
                style: const TextStyle(color: AppColors.onNavy, fontSize: 14),
              ),
              const SizedBox(height: 4),
              LiturgicalLine(instant: m.startsAt, color: AppColors.goldKicker),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                child: Column(
                  children: [
                    InfoRow(
                      icon: LucideIcons.clock,
                      label: 'Hora',
                      value: '${timeHm(m.startsAt)} h',
                    ),
                    InfoRow(
                      icon: LucideIcons.mapPin,
                      label: 'Lugar',
                      value: m.location,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Section(
                title: 'Observaciones',
                child: Text(
                  (m.notes?.isNotEmpty ?? false) ? m.notes! : 'Sin observaciones.',
                  style: const TextStyle(
                    color: Color(0xFF2B365A),
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Section(
                title: 'Acólitos asignados',
                child: detail.crew.isEmpty
                    ? const Text(
                        'Aún no hay acólitos asignados.',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final a in detail.crew)
                            CrewChip(name: a.shortName, initials: a.initials),
                        ],
                      ),
              ),
              if (detail.entry.assigned) ...[
                const SizedBox(height: 12),
                _MyAttendance(entry: detail.entry),
              ],
              if (isAdmin) ...[
                const SizedBox(height: 12),
                OutlineButton(
                  'Editar misa',
                  icon: LucideIcons.pencil,
                  onPressed: () => showMassSheet(context, existing: detail),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: AppColors.goldText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );
}

/// Tarjeta "Mi asistencia": registrar, corregir o deshacer según la ventana.
class _MyAttendance extends ConsumerStatefulWidget {
  const _MyAttendance({required this.entry});

  final MassEntry entry;

  @override
  ConsumerState<_MyAttendance> createState() => _MyAttendanceState();
}

class _MyAttendanceState extends ConsumerState<_MyAttendance> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action, String okMessage) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(myAssignmentsProvider);
      ref.invalidate(myStatsProvider);
      if (mounted) AppToast.show(context, okMessage);
    } catch (e) {
      if (mounted) setState(() => _error = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final repo = ref.read(attendanceRepositoryProvider);
    final status = entry.status;
    final open = isAttendanceWindowOpen(entry.mass.startsAt);
    final notYet = isAttendanceNotYetOpen(entry.mass.startsAt);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mi asistencia',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              StatusPill(stateOf(status)),
            ],
          ),
          if (open) ...[
            const SizedBox(height: 6),
            Text(
              status == null
                  ? 'Confirma si participaste en esta misa.'
                  : 'Registro guardado. Puedes cambiarlo si fue un error.',
              style: const TextStyle(
                color: AppColors.onNavy,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ChoiceButton(
                    label: 'Asistí',
                    icon: LucideIcons.check,
                    filled: true,
                    highlighted: status == AttendanceStatus.asistio,
                    onTap: _busy
                        ? null
                        : () => _run(
                              () => repo.record(entry.mass.id, AttendanceStatus.asistio),
                              'Asistencia registrada. ¡Gracias por servir!',
                            ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ChoiceButton(
                    label: 'No asistí',
                    icon: LucideIcons.x,
                    filled: false,
                    highlighted: status == AttendanceStatus.noAsistio,
                    onTap: _busy
                        ? null
                        : () => _run(
                              () => repo.record(entry.mass.id, AttendanceStatus.noAsistio),
                              'Registrado como no asistió.',
                            ),
                  ),
                ),
              ],
            ),
            if (status != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => repo.clear(entry.mass.id),
                            'Registro deshecho.',
                          ),
                  child: const Text(
                    'Deshacer registro',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.goldLight,
                    ),
                  ),
                ),
              ),
          ] else
            _LockNote(
              notYet
                  ? 'El registro se habilita el día de la misa.'
                  : 'El plazo para registrar esta misa terminó. Consulta con la coordinación.',
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(
                color: Color(0xFFFFB4A8),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.highlighted,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = filled
        ? (highlighted ? AppColors.goldLight : AppColors.gold)
        : Colors.transparent;
    final fg = filled ? AppColors.navy : Colors.white;
    final border = filled
        ? Colors.transparent
        : (highlighted ? AppColors.goldLight : const Color(0x59FFFFFF));
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: 2),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LockNote extends StatelessWidget {
  const _LockNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.lock, size: 20, color: AppColors.goldLight),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Color(0xFFD5DBEE),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.onBack,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => ListView(
        padding: EdgeInsets.zero,
        children: [
          NavyHeader(child: BackPill(onPressed: onBack)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: EmptyState(icon: icon, title: title, message: text),
          ),
        ],
      );
}
