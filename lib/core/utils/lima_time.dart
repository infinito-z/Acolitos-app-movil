/// Hora de negocio: America/Lima (UTC-5 fijo, Perú no tiene horario de verano).
///
/// Los instantes del servidor llegan como UTC. Para mostrar o comparar "días"
/// se convierten a un [DateTime] "de pared" de Lima (marcado como UTC para no
/// depender de la zona del dispositivo).
const _limaOffset = Duration(hours: 5);

/// Instante UTC -> hora de pared en Lima.
DateTime toLima(DateTime instant) => instant.toUtc().subtract(_limaOffset);

/// Hora de pared en Lima -> instante UTC.
DateTime fromLima(DateTime wall) =>
    DateTime.utc(wall.year, wall.month, wall.day, wall.hour, wall.minute)
        .add(_limaOffset);

/// "Ahora" en hora de pared de Lima.
DateTime limaNow([DateTime? now]) => toLima(now ?? DateTime.now());

/// Solo la fecha (sin hora) en Lima.
DateTime limaDate(DateTime instant) {
  final l = toLima(instant);
  return DateTime.utc(l.year, l.month, l.day);
}

/// Instante UTC en que empieza el día de hoy en Lima.
DateTime startOfTodayLimaUtc([DateTime? now]) {
  final l = limaNow(now);
  return DateTime.utc(l.year, l.month, l.day).add(_limaOffset);
}

/// Días calendario entre dos instantes, medidos en Lima (b - a).
int limaDaysBetween(DateTime a, DateTime b) =>
    limaDate(b).difference(limaDate(a)).inDays;
