import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../masses/domain/mass.dart';
import '../domain/schedule.dart';
import 'schedule_providers.dart';

/// Horario base: los horarios fijos con los que se genera cada semana.
Future<void> showBaseScheduleSheet(BuildContext context) =>
    showSheetRoute<bool>(context, (_) => const BaseScheduleSheet());

class BaseScheduleSheet extends ConsumerStatefulWidget {
  const BaseScheduleSheet({super.key});

  @override
  ConsumerState<BaseScheduleSheet> createState() => _BaseScheduleSheetState();
}

class _BaseScheduleSheetState extends ConsumerState<BaseScheduleSheet> {
  int _weekday = 7;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  bool _busy = false;
  String? _error;

  Future<void> _do(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(massSlotsProvider);
    } catch (e) {
      if (mounted) setState(() => _error = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = ref.watch(massSlotsProvider).value ?? const <MassSlot>[];
    final repo = ref.read(scheduleRepositoryProvider);
    final time =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

    return AppBottomSheet(
      saveLabel: 'Listo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Horario base', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Con estos horarios se genera cada semana. Quitar uno borra también '
            'la disponibilidad que los acólitos marcaron para él.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.35),
          ),
          const SizedBox(height: 12),
          for (final s in slots)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(weekdayNames[s.weekday - 1],
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Text(s.timeLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(s.kind.label,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                  ),
                  IconButton(
                    tooltip: 'Quitar ${s.label}',
                    icon: const Icon(LucideIcons.trash2, size: 18, color: AppColors.noFg),
                    onPressed: _busy ? null : () => _do(() => repo.deleteSlot(s.id)),
                  ),
                ],
              ),
            ),
          const Divider(height: 24),
          const Text('Agregar horario',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _weekday,
                  isExpanded: true,
                  items: [
                    for (var d = 1; d <= 7; d++)
                      DropdownMenuItem(value: d, child: Text(weekdayNames[d - 1])),
                  ],
                  onChanged: (d) => setState(() => _weekday = d ?? _weekday),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerField(
                  label: 'Hora',
                  value: time,
                  icon: LucideIcons.clock,
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: _time,
                      helpText: 'Hora de la misa',
                      cancelText: 'Cancelar',
                      confirmText: 'Aceptar',
                    );
                    if (t != null) setState(() => _time = t);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => _do(() => repo.addSlot(
                        weekday: _weekday,
                        hour: _time.hour,
                        minute: _time.minute,
                        kind: _weekday == 7 ? MassKind.dominical : MassKind.semana,
                      )),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text('Agregar ${weekdayNames[_weekday - 1].toLowerCase()} $time'),
            ),
          ),
          if (_error != null)
            Text(_error!,
                style: const TextStyle(color: AppColors.noFg, fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
