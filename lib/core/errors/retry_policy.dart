import 'dart:math';

/// Política de reintentos automáticos de Riverpod para toda la app.
///
/// Riverpod 3 reintenta los providers que fallan durante bastante tiempo y,
/// mientras tanto, la pantalla sigue en "cargando": el usuario nunca ve el
/// mensaje de error ni la opción de reintentar. Aquí se limita a
/// [maxRetries] intentos rápidos y después se muestra el error.
const maxRetries = 2;

Duration? appRetry(int retryCount, Object error) {
  // Errores de programación (Error) no se arreglan reintentando.
  if (error is Error) return null;
  if (retryCount >= maxRetries) return null;
  return Duration(milliseconds: 300 * pow(2, retryCount).toInt());
}
