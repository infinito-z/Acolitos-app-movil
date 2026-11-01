import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/form_widgets.dart';
import 'auth_providers.dart';
import 'auth_scaffold.dart';
import 'validators.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  String? _emailError;
  String? _formError;
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _emailError = validateEmail(_email.text);
      _formError = null;
    });
    if (_emailError != null) return;

    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _formError = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Recuperar contraseña',
      subtitle: 'Te enviaremos un enlace para crear una nueva.',
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_sent) ...[
            const FormBanner(
              'Si el correo está registrado, recibirás un enlace en unos minutos. '
              'Ábrelo desde este teléfono.',
              success: true,
            ),
            const SizedBox(height: 16),
            OutlineButton('Volver a ingresar', onPressed: () => context.pop()),
          ] else ...[
            AppTextField(
              label: 'Correo',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              errorText: _emailError,
            ),
            if (_formError != null) ...[
              const SizedBox(height: 14),
              FormBanner(_formError!),
            ],
            const SizedBox(height: 18),
            PrimaryButton(_busy ? 'Enviando…' : 'Enviar enlace',
                onPressed: _busy ? null : _submit),
          ],
        ],
      ),
    );
  }
}
