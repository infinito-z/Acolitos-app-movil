import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/form_widgets.dart';
import '../domain/auth_repository.dart';
import 'auth_providers.dart';
import 'auth_scaffold.dart';
import 'validators.dart';

/// Canjea el código de un solo uso enviado por correo (recuperación o invitación).
/// Si es válido, el router lleva a "Crea tu contraseña".
class VerifyCodeScreen extends ConsumerStatefulWidget {
  const VerifyCodeScreen({super.key, required this.kind, this.email = ''});

  final CodeKind kind;
  final String email;

  @override
  ConsumerState<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends ConsumerState<VerifyCodeScreen> {
  late final TextEditingController _email;
  final _code = TextEditingController();
  String? _emailError;
  String? _codeError;
  String? _formError;
  String? _info;
  bool _busy = false;

  bool get _recovery => widget.kind == CodeKind.recovery;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.email);
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _emailError = validateEmail(_email.text);
      _codeError = validateCode(_code.text);
      _formError = null;
      _info = null;
    });
    if (_emailError != null || _codeError != null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyCode(_email.text, _code.text, widget.kind);
    } catch (e) {
      if (mounted) setState(() => _formError = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_busy) return;
    final err = validateEmail(_email.text);
    setState(() {
      _emailError = err;
      _formError = null;
      _info = null;
    });
    if (err != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).sendPasswordReset(_email.text);
      if (mounted) setState(() => _info = 'Te enviamos un código nuevo.');
    } catch (e) {
      if (mounted) setState(() => _formError = mapError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: _recovery ? 'Ingresa tu código' : 'Activa tu cuenta',
      subtitle: _recovery
          ? 'Si el correo está registrado, te enviamos un código. Revisa también spam.'
          : 'Escribe el código del correo de invitación que te envió la coordinación.',
      onBack: () => context.canPop() ? context.pop() : context.go('/login'),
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
            label: 'Código',
            controller: _code,
            keyboardType: TextInputType.number,
            hint: '123456',
            errorText: _codeError,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
          if (_info != null) ...[
            const SizedBox(height: 14),
            FormBanner(_info!, success: true),
          ],
          if (_formError != null) ...[
            const SizedBox(height: 14),
            FormBanner(_formError!),
          ],
          const SizedBox(height: 18),
          PrimaryButton(_busy ? 'Verificando…' : 'Verificar código',
              onPressed: _busy ? null : _submit),
          if (_recovery) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy ? null : _resend,
              child: const Text(
                'Reenviar código',
                style: TextStyle(
                  color: AppColors.goldText,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
