import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/date_fmt.dart';
import '../../../core/utils/lima_time.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/admin_models.dart';
import 'admin_providers.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Valida el formulario; lanza [AppFailure] con el primer problema.
void validateAcolyteDraft(AcolyteDraft d, {required bool inviting}) {
  if (inviting && !_emailPattern.hasMatch(d.email.trim())) {
    throw const AppFailure('Ingresa un correo válido.');
  }
  if (d.firstNames.trim().isEmpty || d.lastNames.trim().isEmpty) {
    throw const AppFailure('Nombres y apellidos son obligatorios.');
  }
  final today = limaDate(DateTime.now());
  if (d.joinedOn.isAfter(today)) {
    throw const AppFailure('La fecha de ingreso no puede ser futura.');
  }
  final b = d.birthDate;
  if (b != null && (b.isAfter(today) || !b.isBefore(d.joinedOn))) {
    throw const AppFailure('La fecha de nacimiento debe ser anterior al ingreso.');
  }
}

/// Abre "Invitar acólito" (`existing == null`) o "Editar acólito".
Future<void> showAcolyteSheet(
  BuildContext context, {
  AcolyteRecord? existing,
}) async {
  final saved = await showSheetRoute<bool>(
    context,
    (_) => AcolyteSheet(existing: existing),
  );
  if (saved == true && context.mounted) {
    AppToast.show(
      context,
      existing == null
          ? 'Invitación enviada. El acólito recibirá un código por correo.'
          : 'Datos del acólito actualizados.',
    );
  }
}

class AcolyteSheet extends ConsumerStatefulWidget {
  const AcolyteSheet({super.key, this.existing});

  final AcolyteRecord? existing;

  @override
  ConsumerState<AcolyteSheet> createState() => _AcolyteSheetState();
}

class _AcolyteSheetState extends ConsumerState<AcolyteSheet> {
  late final TextEditingController _email;
  late final TextEditingController _first;
  late final TextEditingController _last;
  late AcolyteCategory _category;
  late DateTime _joined;
  DateTime? _birth;
  late bool _active;

  bool get _inviting => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _email = TextEditingController();
    _first = TextEditingController(text: e?.firstNames ?? '');
    _last = TextEditingController(text: e?.lastNames ?? '');
    _category = e?.category ?? AcolyteCategory.menores;
    _joined = e?.joinedOn ?? limaDate(DateTime.now());
    _active = e?.isActive ?? true;
    if (e != null) _loadBirth(e.id);
  }

  Future<void> _loadBirth(String id) async {
    try {
      final b = await ref.read(adminRepositoryProvider).birthDate(id);
      if (mounted) setState(() => _birth = b);
    } catch (_) {
      // Se deja vacío: el admin puede completarlo.
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick({
    required DateTime initial,
    required DateTime first,
    required DateTime last,
    required String help,
  }) async {
    final p = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: help,
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    return p == null ? null : DateTime.utc(p.year, p.month, p.day);
  }

  Future<bool> _save() async {
    final draft = AcolyteDraft(
      email: _email.text,
      firstNames: _first.text,
      lastNames: _last.text,
      category: _category,
      joinedOn: _joined,
      birthDate: _birth,
      isActive: _active,
    );
    validateAcolyteDraft(draft, inviting: _inviting);
    final repo = ref.read(adminRepositoryProvider);
    final existing = widget.existing;
    if (existing == null) {
      await repo.invite(draft);
    } else {
      await repo.update(existing, draft);
    }
    ref.invalidate(adminAcolytesProvider);
    ref.invalidate(adminKpisProvider);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final byLabel = {for (final c in AcolyteCategory.values) c.label: c};
    final labels = byLabel.keys.toList();
    final me = ref.watch(currentProfileProvider).value?.id;
    final canToggle = !_inviting && widget.existing!.id != me;
    final today = limaDate(DateTime.now());

    return AppBottomSheet(
      saveLabel: _inviting ? 'Enviar invitación' : 'Guardar',
      onSave: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _inviting ? 'Invitar acólito' : 'Editar acólito',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (_inviting) ...[
            AppTextField(
              label: 'Correo',
              controller: _email,
              hint: 'acolito@correo.pe',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
          ],
          AppTextField(label: 'Nombres', controller: _first),
          const SizedBox(height: 12),
          AppTextField(label: 'Apellidos', controller: _last),
          const SizedBox(height: 12),
          const Text(
            'Categoría',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          OptionChips(
            options: labels.sublist(0, 2),
            selected: _category.label,
            onChanged: (l) => setState(() => _category = byLabel[l]!),
          ),
          const SizedBox(height: 8),
          OptionChips(
            options: labels.sublist(2),
            selected: _category.label,
            onChanged: (l) => setState(() => _category = byLabel[l]!),
          ),
          const SizedBox(height: 12),
          PickerField(
            label: 'Fecha de ingreso',
            value: dateLongOf(_joined),
            icon: LucideIcons.calendar,
            onTap: () async {
              final d = await _pick(
                initial: _joined,
                first: DateTime.utc(2000),
                last: today,
                help: 'Fecha de ingreso',
              );
              if (d != null) setState(() => _joined = d);
            },
          ),
          const SizedBox(height: 12),
          PickerField(
            label: 'Fecha de nacimiento (opcional)',
            value: _birth == null ? null : dateLongOf(_birth!),
            icon: LucideIcons.cake,
            onTap: () async {
              final d = await _pick(
                initial: _birth ?? DateTime.utc(today.year - 12),
                first: DateTime.utc(1940),
                last: today,
                help: 'Fecha de nacimiento',
              );
              if (d != null) setState(() => _birth = d);
            },
          ),
          if (!_inviting) ...[
            const SizedBox(height: 12),
            OutlineButton(
              'Disponibilidad',
              icon: LucideIcons.calendarCheck,
              onPressed: () {
                final a = widget.existing!;
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                router.push(
                  '/admin/acolitos/${a.id}/disponibilidad',
                  extra: a.fullName,
                );
              },
            ),
          ],
          if (canToggle) ...[
            const SizedBox(height: 12),
            PinSwitch(
              label: 'Cuenta activa',
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ],
      ),
    );
  }
}
