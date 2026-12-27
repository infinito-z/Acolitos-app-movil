import '../../../core/utils/lima_time.dart';

/// Días después de la misa en que el acólito aún puede registrar/cambiar su asistencia.
const attendanceGraceDays = 7;

/// Ventana de registro: desde el día de la misa hasta [attendanceGraceDays] días
/// después, contando días calendario en Lima. Debe coincidir con la función SQL
/// `attendance_window_open` (la base es la autoridad; esto solo adapta la UI).
bool isAttendanceWindowOpen(DateTime massStart, {DateTime? now}) {
  final days = limaDaysBetween(massStart, now ?? DateTime.now());
  return days >= 0 && days <= attendanceGraceDays;
}

/// Antes del día de la misa: el registro todavía está bloqueado.
bool isAttendanceNotYetOpen(DateTime massStart, {DateTime? now}) =>
    limaDaysBetween(massStart, now ?? DateTime.now()) < 0;
