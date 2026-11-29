import 'package:acolitos_app/core/errors/failure.dart';
import 'package:acolitos_app/core/errors/retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('appRetry', () {
    test('reintenta pocas veces con espera creciente', () {
      const e = AppFailure('Sin conexión.');
      expect(appRetry(0, e), const Duration(milliseconds: 300));
      expect(appRetry(1, e), const Duration(milliseconds: 600));
    });

    test('se detiene tras maxRetries para que la UI muestre el error', () {
      const e = AppFailure('x');
      expect(appRetry(maxRetries, e), isNull);
      expect(appRetry(maxRetries + 5, e), isNull);
    });

    test('no reintenta errores de programación', () {
      expect(appRetry(0, StateError('bug')), isNull);
    });
  });
}
