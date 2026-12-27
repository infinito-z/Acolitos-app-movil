import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../masses/presentation/mass_form_sheet.dart' show formatPickedDate, formatPickedTime;
import '../domain/personal_event.dart';
import 'personal_event_providers.dart';

/// Abre "Nuevo evento" / "Editar evento" para el día [day] y confirma con un toast.
Future<void> showEventSheet(
  BuildContext context, {
  required DateTime day,
  PersonalEvent? existing,
}) async {
  final saved = await showSheetRoute<Object?>(
    context,
    (_) => EventSheet(day: day, existing: existing),
  );
  if (saved is SaveOutcome && context.mounted) {
    AppToast.show(
      context,
      saved.needsNotificationPermission
          ? 'Evento guardado. Activa las notificaciones para recibir el recordatorio.'
          : existing == null
              ? 'Evento guardado en tu calendario privado.'
              : 'Evento actualizado.',
    );
  }
}

class EventSheet extends ConsumerStatefulWidget {
  const EventSheet({super.key, required this.day, this.existing});

  final DateTime day;
  final PersonalEvent? existing;

  @override
  ConsumerState<EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends ConsumerState<EventSheet> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late DateTime _date;
  late TimeOfDay _time;
  late ReminderOption _reminder;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _location = TextEditingController(text: e?.location ?? '');
    if (e != null) {
      final l = toLima(e.startsAt);
      _date = DateTime.utc(l.year, l.month, l.day);
      _time = TimeOfDay(hour: l.hour, minute: l.minute);
      _reminder = e.reminder;
    } else {
      _date = widget.day;
      _time = const TimeOfDay(hour: 9, minute: 0);
      _reminder = ReminderOption.min15; // igual que el prototipo
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = limaDate(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
      helpText: 'Fecha del evento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) {
      setState(() => _date = DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Hora del evento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _time = picked);
  }

  /// Lanza [AppFailure] si falta el título; la hoja muestra el mensaje.
  Future<bool> _save() async {
    if (_title.text.trim().isEmpty) {
      throw const AppFailure('Escribe un título para el evento.');
    }
    final startsAt = fromLima(
      DateTime.utc(_date.year, _date.month, _date.day, _time.hour, _time.minute),
    );
    final outcome = await savePersonalEvent(
      ref,
      PersonalEventDraft(
        id: widget.existing?.id,
        title: _title.text,
        startsAt: startsAt,
        location: _location.text,
        reminder: _reminder,
      ),
    );
    if (mounted) Navigator.of(context).pop(outcome);
    // La hoja ya se cerró con el resultado; `false` evita un segundo pop.
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final byLabel = {for (final r in ReminderOption.values) r.label: r};
    return AppBottomSheet(
      saveLabel: _editing ? 'Guardar cambios' : 'Guardar evento',
      saveColor: AppColors.personal,
      onSave: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                _editing ? 'Editar evento' : 'Nuevo evento',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              const PrivateTag(),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Título',
            controller: _title,
            hint: 'Ej. Examen de Comunicación',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PickerField(
                  label: 'Fecha',
                  value: formatPickedDate(_date),
                  icon: LucideIcons.calendar,
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerField(
                  label: 'Hora',
                  value: formatPickedTime(_time),
                  icon: LucideIcons.clock,
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(label: 'Lugar (opcional)', controller: _location),
          const SizedBox(height: 12),
          const Text(
            'Recordatorio',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          OptionChips(
            options: byLabel.keys.toList(),
            selected: _reminder.label,
            onChanged: (l) => setState(() => _reminder = byLabel[l]!),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta "Privado" con candado.
class PrivateTag extends StatelessWidget {
  const PrivateTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.personalBg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.lock, size: 12, color: AppColors.personalFg),
            SizedBox(width: 5),
            Text(
              'Privado',
              style: TextStyle(
                color: AppColors.personalFg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}
