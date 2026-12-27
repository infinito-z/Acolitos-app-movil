import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/form_widgets.dart';
import '../domain/profile_details.dart';
import 'profile_providers.dart';

final _phonePattern = RegExp(r'^[+\d][\d\s\-()]{5,19}$');

/// Valida y normaliza el teléfono. Lanza [AppFailure] si es inválido.
String validatePhone(String raw) {
  final v = raw.trim();
  if (v.isEmpty) return '';
  if (!_phonePattern.hasMatch(v)) {
    throw const AppFailure('Ingresa un teléfono válido (solo números, +, espacios o guiones).');
  }
  return v;
}

Future<void> showEditContactSheet(
  BuildContext context, {
  required ProfileDetails current,
}) async {
  final saved = await showSheetRoute<bool>(
    context,
    (_) => EditContactSheet(current: current),
  );
  if (saved == true && context.mounted) {
    AppToast.show(context, 'Datos de contacto actualizados.');
  }
}

class EditContactSheet extends ConsumerStatefulWidget {
  const EditContactSheet({super.key, required this.current});

  final ProfileDetails current;

  @override
  ConsumerState<EditContactSheet> createState() => _EditContactSheetState();
}

class _EditContactSheetState extends ConsumerState<EditContactSheet> {
  late final TextEditingController _phone;
  late final TextEditingController _address;

  @override
  void initState() {
    super.initState();
    _phone = TextEditingController(text: widget.current.phone ?? '');
    _address = TextEditingController(text: widget.current.address ?? '');
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    final phone = validatePhone(_phone.text);
    final address = _address.text.trim();
    if (address.length > 160) {
      throw const AppFailure('La dirección es demasiado larga (máximo 160 caracteres).');
    }
    await ref
        .read(profileRepositoryProvider)
        .updateContact(ContactDraft(phone: phone, address: address));
    ref.invalidate(profileDetailsProvider);
    return true;
  }

  @override
  Widget build(BuildContext context) => AppBottomSheet(
        onSave: _save,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Editar datos de contacto',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Teléfono',
              controller: _phone,
              hint: '987 654 321',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Dirección',
              controller: _address,
              hint: 'Calle, número, distrito',
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            const Text(
              'Nombre, fechas y categoría los modifica el administrador.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
}
