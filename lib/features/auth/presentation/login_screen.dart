import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/form_widgets.dart';
import 'auth_providers.dart';
import 'auth_scaffold.dart';
import 'validators.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;
  String? _formError;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _emailError = validateEmail(_email.text);
      _passwordError = validateLoginPassword(_password.text);
      _formError = null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() => _busy = true);
    try {
      // Al iniciar sesión, el router redirige solo vía authControllerProvider.
      await ref.read(authControllerProvider.notifier).signIn(
            _email.text,
            _password.text,
          );
    } catch (e) {
      if (mounted) setState(() => _formError = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Bienvenido',
      subtitle: 'Ingresa con la cuenta que te asignó la coordinación.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Correo',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            errorText: _emailError,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Contraseña',
            controller: _password,
            obscureText: true,
            errorText: _passwordError,
          ),
          if (_formError != null) ...[
            const SizedBox(height: 14),
            FormBanner(_formError!),
          ],
          const SizedBox(height: 18),
          PrimaryButton(_busy ? 'Ingresando…' : 'Ingresar',
              onPressed: _busy ? null : _submit),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _busy ? null : () => context.push('/forgot-password'),
            child: const Text(
              '¿Olvidaste tu contraseña?',
              style: TextStyle(
                color: AppColors.goldText,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TextButton(
            onPressed:
                _busy ? null : () => context.push('/verify-code?kind=invite'),
            child: const Text(
              'Tengo un código de invitación',
              style: TextStyle(
                color: AppColors.textSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
