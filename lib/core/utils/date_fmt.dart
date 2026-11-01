import 'lima_time.dart';

const _weekdays = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo',
];
const _months = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
  'septiembre', 'octubre', 'noviembre', 'diciembre',
];

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// "sáb 31 oct" (instante UTC mostrado en hora de Lima).
String dayShort(DateTime instant) {
  final l = toLima(instant);
  return '${_weekdays[l.weekday - 1].substring(0, 3)} ${l.day} '
      '${_months[l.month - 1].substring(0, 3)}';
}

/// "Sábado 31 de octubre".
String dayLong(DateTime instant) {
  final l = toLima(instant);
  return '${_cap(_weekdays[l.weekday - 1])} ${l.day} de ${_months[l.month - 1]}';
}

/// "OCT" (mes abreviado en mayúsculas).
String monthAbbr(DateTime instant) =>
    _months[toLima(instant).month - 1].substring(0, 3).toUpperCase();

int dayOfMonth(DateTime instant) => toLima(instant).day;

/// "19:00" en hora de Lima.
String timeHm(DateTime instant) {
  final l = toLima(instant);
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// "Hoy · 19:00", "Mañana · 09:00" o "sáb 7 nov · 09:00".
String relativeWhen(DateTime instant, {DateTime? now}) {
  final days = limaDaysBetween(now ?? DateTime.now(), instant);
  final day = switch (days) {
    0 => 'Hoy',
    1 => 'Mañana',
    _ => dayShort(instant),
  };
  return '$day · ${timeHm(instant)}';
}

/// "Nov" para un mes (1-12) ya expresado como fecha de pared (sin conversión de zona).
String monthShortOf(int month) {
  final m = _months[month - 1].substring(0, 3);
  return m[0].toUpperCase() + m.substring(1);
}

/// "Noviembre 2026" para una fecha de pared.
String monthYearOf(DateTime wall) =>
    '${_cap(_months[wall.month - 1])} ${wall.year}';

/// "20 de febrero de 2021" para una fecha de pared (sin conversión de zona).
String dateLongOf(DateTime wall) =>
    '${wall.day} de ${_months[wall.month - 1]} de ${wall.year}';

/// "Ahora", "hace 5 min", "hace 3 h", "Ayer" o "sáb 31 oct".
String timeAgo(DateTime instant, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final diff = at.difference(instant);
  if (diff.inMinutes < 1) return 'Ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  final days = limaDaysBetween(instant, at);
  if (days == 0) return 'hace ${diff.inHours} h';
  if (days == 1) return 'Ayer';
  return dayShort(instant);
}
