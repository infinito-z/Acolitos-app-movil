import '../../../core/utils/lima_time.dart';
import 'mass.dart';

class CalendarCell {
  const CalendarCell(this.date, {required this.inMonth});

  /// Fecha sin hora (marcada UTC).
  final DateTime date;
  final bool inMonth;
}

/// Cuadrícula mensual con la semana empezando en lunes.
/// Siempre filas completas de 7: 28 a 42 celdas según el mes.
List<CalendarCell> buildMonthGrid(int year, int month) {
  final first = DateTime.utc(year, month, 1);
  final offset = first.weekday - 1; // lunes = 0
  final daysInMonth = DateTime.utc(year, month + 1, 0).day;
  final rows = ((offset + daysInMonth) / 7).ceil();
  return [
    for (var i = 0; i < rows * 7; i++)
      CalendarCell(
        DateTime.utc(year, month, 1 - offset + i),
        inMonth: i >= offset && i < offset + daysInMonth,
      ),
  ];
}

/// Agrupa misas por día calendario de Lima.
Map<DateTime, List<MassEntry>> groupByDay(List<MassEntry> entries) {
  final map = <DateTime, List<MassEntry>>{};
  for (final e in entries) {
    map.putIfAbsent(limaDate(e.mass.startsAt), () => []).add(e);
  }
  for (final list in map.values) {
    list.sort((a, b) => a.mass.startsAt.compareTo(b.mass.startsAt));
  }
  return map;
}

const monthNames = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto',
  'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];
