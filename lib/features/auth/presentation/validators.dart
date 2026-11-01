final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Escribe tu correo.';
  if (!_emailRe.hasMatch(v)) return 'El correo no es válido.';
  return null;
}

String? validateLoginPassword(String value) =>
    value.isEmpty ? 'Escribe tu contraseña.' : null;

const minPasswordLength = 8;

String? validateNewPassword(String value) {
  if (value.length < minPasswordLength) {
    return 'Usa al menos $minPasswordLength caracteres.';
  }
  return null;
}

String? validatePasswordMatch(String password, String confirm) =>
    password == confirm ? null : 'Las contraseñas no coinciden.';

final _codeRe = RegExp(r'^\d{6,10}$');

/// Código numérico de un solo uso (Supabase envía 6 dígitos por defecto).
String? validateCode(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Escribe el código del correo.';
  if (!_codeRe.hasMatch(v)) return 'El código son entre 6 y 10 dígitos.';
  return null;
}
