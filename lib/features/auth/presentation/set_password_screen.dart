import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/form_widgets.dart';
import 'auth_providers.dart';
import 'auth_scaffold.dart';
import 'validators.dart';

/// Se muestra tras abrir el enlace de invitación o de recuperación.
class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _passwordError;
  String? _confirmError;
  String? _formError;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _passwordError = validateNewPassword(_password.text);
      _confirmError = validatePasswordMatch(_password.text, _confirm.text);
      _formError = null;
    });
    if (_passwordError != null || _confirmError != null) return;

    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).setPassword(_password.text);
    } catch (e) {
      if (mounted) setState(() => _formError = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Crea tu contraseña',
      subtitle: 'La usarás para ingresar a la app.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Nueva contraseña',
            controller: _password,
            obscureText: true,
            errorText: _passwordError,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Repite la contraseña',
            controller: _confirm,
            obscureText: true,
            errorText: _confirmError,
          ),
          const SizedBox(height: 8),
          const Text(
            'Mínimo 8 caracteres.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          if (_formError != null) ...[
            const SizedBox(height: 14),
            FormBanner(_formError!),
          ],
          const SizedBox(height: 18),
          PrimaryButton(_busy ? 'Guardando…' : 'Guardar y entrar',
              onPressed: _busy ? null : _submit),
        ],
      ),
    );
  }
}
