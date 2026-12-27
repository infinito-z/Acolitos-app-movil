import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/back_pill.dart';
import '../../../core/widgets/info_widgets.dart';
import '../../../core/widgets/navy_header.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/schedule.dart';
import 'schedule_providers.dart';

/// Horarios en los que un acólito puede acolitar. Sin [acolyteId] es la del
/// usuario actual (desde su perfil); con él, la edita el admin.
class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key, this.acolyteId, this.acolyteName});

  final String? acolyteId;
  final String? acolyteName;

  @override
  ConsumerState<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends ConsumerState<AvailabilityScreen> {
  /// Copia local para responder al toque al instante (se guarda en segundo plano).
  Set<String>? _selected;
  final _saving = <String>{};

  String? get _acolyteId =>
      widget.acolyteId ?? ref.read(currentProfileProvider).value?.id;

  Future<void> _toggle(MassSlot slot) async {
    final id = _acolyteId;
    final selected = _selected;
    if (id == null || selected == null || _saving.contains(slot.id)) return;
    final on = !selected.contains(slot.id);
    setState(() {
      on ? selected.add(slot.id) : selected.remove(slot.id);
      _saving.add(slot.id);
    });
    try {
      await ref.read(scheduleRepositoryProvider).setAvailable(id, slot.id, on);
      ref.invalidate(availabilityProvider(id));
    } catch (e) {
      if (!mounted) return;
      setState(() => on ? selected.remove(slot.id) : selected.add(slot.id));
      AppToast.show(context, mapError(e).message);
    } finally {
      if (mounted) setState(() => _saving.remove(slot.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final self = widget.acolyteId == null;
    final id = widget.acolyteId ?? ref.watch(currentProfileProvider).value?.id;
    final slots = ref.watch(massSlotsProvider);
    final saved = id == null ? null : ref.watch(availabilityProvider(id));
    if (_selected == null && saved?.value != null) {
      _selected = {...saved!.value!};
    }
    final selected = _selected;

    final loading = slots.isLoading || selected == null;
    final failed = slots.hasError || (saved?.hasError ?? false);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          NavyHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BackPill(onPressed: () => context.pop()),
                const SizedBox(height: 16),
                Text(
                  self ? 'Mi disponibilidad' : 'Disponibilidad',
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  self
                      ? 'Marca los horarios en los que puedes acolitar. '
                          'Con esto la coordinación arma el horario de cada semana.'
                      : widget.acolyteName ?? '',
                  style: const TextStyle(color: AppColors.onNavy, fontSize: 14, height: 1.35),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: failed && (selected == null || !slots.hasValue)
                ? const EmptyState(
                    icon: LucideIcons.wifiOff,
                    title: 'No se pudo cargar',
                    message: 'Revisa tu conexión e inténtalo de nuevo.',
                  )
                : loading
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _Days(
                        slots: slots.value!,
                        selected: selected,
                        onToggle: _toggle,
                      ),
          ),
        ],
      ),
    );
  }
}

class _Days extends StatelessWidget {
  const _Days({required this.slots, required this.selected, required this.onToggle});

  final List<MassSlot> slots;
  final Set<String> selected;
  final ValueChanged<MassSlot> onToggle;

  @override
  Widget build(BuildContext context) {
    final count = slots.where((s) => selected.contains(s.id)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          count == 0
              ? 'Aún no marcaste horarios.'
              : 'Marcaste $count ${count == 1 ? 'horario' : 'horarios'}.',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (var d = 1; d <= 7; d++)
          if (slots.any((s) => s.weekday == d)) ...[
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weekdayNames[d - 1],
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in slots.where((s) => s.weekday == d))
                        SlotChip(
                          slot: s,
                          selected: selected.contains(s.id),
                          onTap: () => onToggle(s),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

/// Horario marcable (hora + check cuando está elegido).
class SlotChip extends StatelessWidget {
  const SlotChip({super.key, required this.slot, required this.selected, required this.onTap});

  final MassSlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${slot.label}${selected ? ', disponible' : ''}',
        excludeSemantics: true,
        child: Material(
          color: selected ? AppColors.navy : AppColors.chip,
          borderRadius: BorderRadius.circular(99),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? LucideIcons.check : LucideIcons.clock,
                    size: 14,
                    color: selected ? AppColors.goldLight : AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    slot.timeLabel,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.navy,
                      fontSize: 14,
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
