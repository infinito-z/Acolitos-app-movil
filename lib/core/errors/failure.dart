import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Error mostrable al usuario (mensaje ya en español).
class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Traduce excepciones de Supabase/red a mensajes para el usuario.
AppFailure mapError(Object error) {
  if (error is AppFailure) return error;

  if (error is AuthException) {
    final code = error.code ?? '';
    final msg = error.message.toLowerCase();
    if (code == 'invalid_credentials' || msg.contains('invalid login credentials')) {
      return const AppFailure('Correo o contraseña incorrectos.');
    }
    if (code == 'email_not_confirmed') {
      return const AppFailure('Debes aceptar la invitación enviada a tu correo.');
    }
    if (code == 'over_request_rate_limit' ||
        code == 'over_email_send_rate_limit' ||
        error.statusCode == '429') {
      return const AppFailure('Demasiados intentos. Espera unos minutos.');
    }
    if (code == 'same_password') {
      return const AppFailure('La nueva contraseña debe ser distinta a la actual.');
    }
    if (code == 'otp_expired' || msg.contains('token has expired') || msg.contains('otp')) {
      return const AppFailure('El código es incorrecto o ya venció. Pide uno nuevo.');
    }
    if (code == 'weak_password') {
      return const AppFailure('La contraseña es muy débil. Usa 8 caracteres o más.');
    }
    if (error is AuthRetryableFetchException) {
      return const AppFailure('Sin conexión. Revisa tu internet e inténtalo de nuevo.');
    }
    return const AppFailure('No se pudo completar la acción. Inténtalo de nuevo.');
  }

  if (error is PostgrestException) {
    if (error.code == '42501') {
      return const AppFailure('No tienes permiso para realizar esta acción.');
    }
    if (error.code == '23505') {
      return const AppFailure('Ese registro ya existe.');
    }
    // RAISE EXCEPTION de nuestras funciones SQL: el mensaje ya es para el usuario.
    if (error.code == 'P0001' && error.message.trim().isNotEmpty) {
      return AppFailure(error.message);
    }
    // Puede ser una lectura o una escritura: mensaje neutro.
    return const AppFailure('No se pudo completar la acción. Inténtalo de nuevo.');
  }

  if (error is SocketException || error is TimeoutException) {
    return const AppFailure('Sin conexión. Revisa tu internet e inténtalo de nuevo.');
  }

  return const AppFailure('Ocurrió un error inesperado.');
}
