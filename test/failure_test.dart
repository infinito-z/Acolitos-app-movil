import 'dart:io';

import 'package:acolitos_app/core/errors/failure.dart';
import 'package:acolitos_app/features/auth/data/supabase_auth_repository.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('mapError', () {
    test('credenciales inválidas', () {
      final e = mapError(const AuthApiException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      ));
      expect(e.message, 'Correo o contraseña incorrectos.');
    });

    test('código vencido o incorrecto', () {
      final e = mapError(const AuthApiException(
        'Token has expired or is invalid',
        statusCode: '403',
        code: 'otp_expired',
      ));
      expect(e.message, contains('incorrecto o ya venció'));
    });

    test('límite de intentos', () {
      final e = mapError(const AuthApiException(
        'rate limit',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      ));
      expect(e.message, contains('Demasiados intentos'));
    });

    test('contraseña igual a la actual', () {
      final e = mapError(const AuthApiException(
        'same',
        statusCode: '422',
        code: 'same_password',
      ));
      expect(e.message, contains('distinta'));
    });

    test('red', () {
      expect(mapError(const SocketException('x')).message, contains('Sin conexión'));
      expect(
        mapError(AuthRetryableFetchException(message: 'x')).message,
        contains('Sin conexión'),
      );
    });

    test('RLS (42501) y duplicado (23505)', () {
      expect(
        mapError(const PostgrestException(message: 'x', code: '42501')).message,
        contains('permiso'),
      );
      expect(
        mapError(const PostgrestException(message: 'x', code: '23505')).message,
        contains('ya existe'),
      );
    });

    test('otros errores de PostgREST: mensaje neutro (lectura o escritura)', () {
      final e = mapError(const PostgrestException(
        message: 'Could not embed because more than one relationship was found',
        code: 'PGRST201',
      ));
      expect(e.message, 'No se pudo completar la acción. Inténtalo de nuevo.');
      expect(e.message, isNot(contains('guardar')));
    });

    test('mensajes de nuestras funciones SQL (P0001) llegan tal cual', () {
      const msg = 'Cada misa necesita al menos un acólito. Falta en: 06/12 08:00.';
      expect(mapError(const PostgrestException(message: msg, code: 'P0001')).message, msg);
    });

    test('desconocido no filtra detalles internos', () {
      expect(mapError(StateError('secreto interno')).message,
          'Ocurrió un error inesperado.');
    });
  });

  test('profileFromJson mapea una fila de profiles', () {
    final p = profileFromJson({
      'id': 'u1',
      'first_names': 'Mateo Alonso',
      'last_names': 'Quispe Vargas',
      'category': 'mayores',
      'role': 'admin',
      'joined_on': '2021-02-20',
      'is_active': true,
      'avatar_path': null,
    }, email: 'm@c.pe');
    expect(p.role, AppRole.admin);
    expect(p.category, AcolyteCategory.mayores);
    expect(p.initials, 'MQ');
    expect(p.firstName, 'Mateo');
    expect(p.joinedOn, DateTime(2021, 2, 20));
    expect(p.email, 'm@c.pe');
  });
}
