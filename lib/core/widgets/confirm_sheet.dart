import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import 'app_bottom_sheet.dart';

/// Confirmación destructiva (icono papelera, título, advertencia, botón rojo).
/// [onConfirm] se ejecuta dentro de la hoja; si lanza, la hoja muestra el error y sigue abierta.
Future<bool?> showConfirmDelete({
  required BuildContext context,
  required String title,
  required String warning,
  required Future<void> Function() onConfirm,
  String confirmLabel = 'Eliminar',
}) {
  return showAppSheet(
    context: context,
    saveLabel: confirmLabel,
    saveColor: AppColors.danger,
    child: _ConfirmBody(title: title, warning: warning),
    onSave: () async {
      await onConfirm();
      return true;
    },
  );
}

class _ConfirmBody extends StatelessWidget {
  const _ConfirmBody({required this.title, required this.warning});

  final String title;
  final String warning;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SizedBox(height: 6),
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.noBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.trash2, size: 26, color: AppColors.noFg),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            warning,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSoft,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      );
}
