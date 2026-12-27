import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/form_widgets.dart';
import '../domain/mass.dart';
import 'calendar_controller.dart';
import 'mass_providers.dart';

/// Abre "Programar misa" / "Editar misa". Al guardar salta el calendario a esa fecha.
Future<void> showMassSheet(
  BuildContext context, {
  MassDetail? existing,
}) async {
  final container = ProviderScope.containerOf(context);
  // La hoja devuelve la fecha guardada (DateTime) o `false` si se canceló.
  final saved = await showSheetRoute<Object?>(
    context,
    (_) => MassSheet(existing: existing),
  );
  if (saved is DateTime) {
    container.read(calendarControllerProvider.notifier).jumpTo(saved);
    if (context.mounted) {
      AppToast.show(
        context,
        existing == null
            ? 'Misa publicada. Ya aparece en el calendario de todos los acólitos.'
            : 'Cambios guardados. Se actualizaron en el calendario de todos.',
      );
    }
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatPickedDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

String formatPickedTime(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}';

class MassSheet extends ConsumerStatefulWidget {
  const MassSheet({super.key, this.existing});

  final MassDetail? existing;

  @override
  ConsumerState<MassSheet> createState() => _MassSheetState();
}

class _MassSheetState extends ConsumerState<MassSheet> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  DateTime? _date; // fecha sin hora (UTC marcada)
  TimeOfDay? _time;
  MassKind? _kind;
  late Set<String> _assigned;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing?.entry.mass;
    _title = TextEditingController(text: m == null || m.title == m.kind.label ? '' : m.title);
    _location = TextEditingController(text: m?.location ?? 'Templo parroquial');
    _notes = TextEditingController(text: m?.notes ?? '');
    _kind = m?.kind;
    _assigned = {for (final a in widget.existing?.crew ?? const []) a.id};
    if (m != null) {
      final l = toLima(m.startsAt);
      _date = DateTime.utc(l.year, l.month, l.day);
      _time = TimeOfDay(hour: l.hour, minute: l.minute);
    } else {
      _time = const TimeOfDay(hour: 9, minute: 0);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = limaDate(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
      helpText: 'Fecha de la misa',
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
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Hora de la misa',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _time = picked);
  }

  /// Lanza [AppFailure] si falta algo; la hoja muestra el mensaje.
  Future<bool> _save() async {
    if (_date == null || _time == null || _kind == null) {
      throw const AppFailure('Completa fecha, hora y tipo de celebración.');
    }
    final startsAt = fromLima(
      DateTime.utc(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute),
    );
    final title = _title.text.trim().isEmpty ? _kind!.label : _title.text.trim();
    await ref.read(massRepositoryProvider).save(
          MassDraft(
            id: widget.existing?.entry.mass.id,
            startsAt: startsAt,
            kind: _kind!,
            title: title,
            location: _location.text,
            notes: _notes.text,
            acolyteIds: _assigned,
          ),
        );
    if (mounted) Navigator.of(context).pop(_date);
    // Devuelve false: la hoja ya se cerró con la fecha como resultado.
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final acolytes = ref.watch(activeAcolytesProvider);
    return AppBottomSheet(
      saveLabel: _editing ? 'Guardar cambios' : 'Publicar misa',
      onSave: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editing ? 'Editar misa' : 'Programar misa',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PickerField(
                  label: 'Fecha',
                  value: _date == null ? null : formatPickedDate(_date!),
                  icon: LucideIcons.calendar,
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerField(
                  label: 'Hora',
                  value: _time == null ? null : formatPickedTime(_time!),
                  icon: LucideIcons.clock,
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Tipo de celebración',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          DropdownButtonFormField<MassKind>(
            initialValue: _kind,
            isExpanded: true,
            hint: const Text('Selecciona…'),
            items: [
              for (final k in MassKind.values)
                DropdownMenuItem(value: k, child: Text(k.label)),
            ],
            onChanged: (k) => setState(() => _kind = k),
            style: const TextStyle(fontSize: 14, color: AppColors.navy, fontFamily: 'Archivo'),
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Título (opcional)',
            controller: _title,
            hint: 'Ej. Vigilia de Todos los Santos',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Lugar',
            controller: _location,
            hint: 'Templo parroquial',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Observaciones',
            controller: _notes,
            hint: 'Ej. Llegar 30 min antes con alba.',
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          _AssigneesField(
            acolytes: acolytes,
            selected: _assigned,
            editing: _editing,
            onToggle: (id) => setState(() {
              if (!_assigned.remove(id)) _assigned.add(id);
            }),
            onSetAll: (all) => setState(() => _assigned = all),
          ),
        ],
      ),
    );
  }
}

class _AssigneesField extends StatelessWidget {
  const _AssigneesField({
    required this.acolytes,
    required this.selected,
    required this.editing,
    required this.onToggle,
    required this.onSetAll,
  });

  final AsyncValue<List<AcolyteSummary>> acolytes;
  final Set<String> selected;
  final bool editing;
  final ValueChanged<String> onToggle;
  final ValueChanged<Set<String>> onSetAll;

  @override
  Widget build(BuildContext context) {
    final list = acolytes.value ?? const <AcolyteSummary>[];
    final allSelected = list.isNotEmpty && selected.length == list.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Acólitos asignados (${selected.length})',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (list.isNotEmpty)
              TextButton(
                onPressed: () => onSetAll(
                  allSelected ? <String>{} : {for (final a in list) a.id},
                ),
                child: Text(
                  allSelected ? 'Quitar todos' : 'Seleccionar todos',
                  style: const TextStyle(
                    color: AppColors.goldText,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (acolytes.isLoading && list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (acolytes.hasError)
          const Text(
            'No se pudo cargar la lista de acólitos.',
            style: TextStyle(color: AppColors.noFg, fontSize: 13),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in list)
                _SelectableChip(
                  label: a.shortName,
                  selected: selected.contains(a.id),
                  onTap: () => onToggle(a.id),
                ),
            ],
          ),
        if (editing) ...[
          const SizedBox(height: 8),
          const Text(
            'Quitar a un acólito borra su registro de asistencia en esta misa.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
          ),
        ],
      ],
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.navy : AppColors.chip,
          borderRadius: BorderRadius.circular(99),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    const Icon(LucideIcons.check, size: 14, color: AppColors.goldLight),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.navy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
