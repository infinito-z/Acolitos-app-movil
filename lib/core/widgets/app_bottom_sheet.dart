import 'dart:async';

import 'package:flutter/material.dart';

import '../errors/failure.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';

/// Abre una hoja modal inferior con el estilo de la app.
Future<T?> showSheetRoute<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // Por encima de la barra de pestañas: sin esto la hoja queda dentro de la
    // rama del shell, la barra no se oscurece y se puede cambiar de pestaña.
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C000000),
    builder: builder,
  );
}

/// Atajo: hoja con contenido fijo. Devuelve `true` si se guardó, `false`/`null` si se canceló.
Future<bool?> showAppSheet({
  required BuildContext context,
  required Widget child,
  String saveLabel = 'Guardar',
  Color saveColor = AppColors.navy,
  FutureOr<bool> Function()? onSave,
}) {
  return showSheetRoute<bool>(
    context,
    (_) => AppBottomSheet(
      saveLabel: saveLabel,
      saveColor: saveColor,
      onSave: onSave,
      child: child,
    ),
  );
}

/// Hoja con asa, contenido y acciones Cancelar/Guardar.
///
/// [onSave] puede ser asíncrono: mientras corre se deshabilitan los botones.
/// Devuelve `true` para cerrar la hoja o `false` para dejarla abierta.
/// Si lanza (p. ej. [AppFailure] de validación), la hoja muestra el mensaje.
class AppBottomSheet extends StatefulWidget {
  const AppBottomSheet({
    super.key,
    required this.child,
    this.saveLabel = 'Guardar',
    this.saveColor = AppColors.navy,
    this.onSave,
  });

  final Widget child;
  final String saveLabel;
  final Color saveColor;
  final FutureOr<bool> Function()? onSave;

  @override
  State<AppBottomSheet> createState() => _AppBottomSheetState();
}

class _AppBottomSheetState extends State<AppBottomSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await (widget.onSave?.call() ?? true);
      if (ok && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      // Errores de validación o de servidor: se muestran y la hoja sigue abierta.
      if (mounted) setState(() => _error = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        ),
        child: SingleChildScrollView(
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
              widget.child,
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
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    flex: 10,
                    child: _SheetButton(
                      label: 'Cancelar',
                      fg: AppColors.textSoft,
                      border: AppColors.border,
                      onTap: _busy ? null : () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 14,
                    child: _SheetButton(
                      label: _busy ? 'Guardando…' : widget.saveLabel,
                      fg: Colors.white,
                      bg: widget.saveColor,
                      onTap: _busy ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.fg,
    required this.onTap,
    this.bg,
    this.border,
  });

  final String label;
  final Color fg;
  final Color? bg;
  final Color? border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Material(
          color: bg ?? Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
            side: border == null
                ? BorderSide.none
                : BorderSide(color: border!, width: 2),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
