import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/form_widgets.dart';
import '../domain/announcement.dart';
import 'announcement_providers.dart';

/// Abre la hoja "Nuevo aviso" / "Editar aviso" y confirma con un toast.
Future<void> showAnnouncementSheet(
  BuildContext context, {
  Announcement? existing,
}) async {
  final saved = await showSheetRoute<bool>(
    context,
    (_) => AnnouncementSheet(existing: existing),
  );
  if (saved == true && context.mounted) {
    AppToast.show(
      context,
      existing == null
          ? 'Aviso publicado para todos los acólitos.'
          : 'Aviso actualizado.',
    );
  }
}

class AnnouncementSheet extends ConsumerStatefulWidget {
  const AnnouncementSheet({super.key, this.existing});

  final Announcement? existing;

  @override
  ConsumerState<AnnouncementSheet> createState() => _AnnouncementSheetState();
}

class _AnnouncementSheetState extends ConsumerState<AnnouncementSheet> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late AnnouncementCategory _category;
  late bool _pinned;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _body = TextEditingController(text: e?.body ?? '');
    _category = e?.category ?? AnnouncementCategory.aviso;
    _pinned = e?.isPinned ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Lanza [AppFailure] si no es válido; la hoja muestra el mensaje.
  Future<bool> _save() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      throw const AppFailure('Escribe un título y un mensaje.');
    }
    final draft = AnnouncementDraft(
      category: _category,
      title: _title.text,
      body: _body.text,
      pinned: _pinned,
    );
    final repo = ref.read(announcementRepositoryProvider);
    final existing = widget.existing;
    if (existing == null) {
      await repo.create(draft);
    } else {
      await repo.update(existing, draft);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final byLabel = {for (final c in AnnouncementCategory.values) c.label: c};
    return AppBottomSheet(
      saveLabel: widget.existing == null ? 'Publicar' : 'Guardar',
      onSave: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null ? 'Nuevo aviso' : 'Editar aviso',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          const Text(
            'Categoría',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          OptionChips(
            options: byLabel.keys.toList(),
            selected: _category.label,
            onChanged: (l) => setState(() => _category = byLabel[l]!),
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Título',
            controller: _title,
            hint: 'Ej. Retiro de acólitos',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Mensaje',
            controller: _body,
            hint: 'Escribe el comunicado…',
            maxLines: 4,
          ),
          const SizedBox(height: 12),
          PinSwitch(
            label: 'Fijar en Inicio',
            value: _pinned,
            onChanged: (v) => setState(() => _pinned = v),
          ),
        ],
      ),
    );
  }
}
