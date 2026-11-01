import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/lima_time.dart';

/// Mes visible, día seleccionado y vista (misas oficiales / mi calendario).
class CalendarState {
  const CalendarState({
    required this.year,
    required this.month,
    required this.selected,
    this.personal = false,
  });

  final int year;
  final int month;

  /// Día seleccionado (fecha sin hora, marcada UTC).
  final DateTime selected;

  /// `true` = "Mi calendario" (suma los eventos privados).
  final bool personal;

  CalendarState copyWith({int? year, int? month, DateTime? selected, bool? personal}) =>
      CalendarState(
        year: year ?? this.year,
        month: month ?? this.month,
        selected: selected ?? this.selected,
        personal: personal ?? this.personal,
      );

  factory CalendarState.today([DateTime? now]) {
    final d = limaDate(now ?? DateTime.now());
    return CalendarState(year: d.year, month: d.month, selected: d);
  }
}

class CalendarController extends Notifier<CalendarState> {
  @override
  CalendarState build() => CalendarState.today();

  void select(DateTime day) => state = state.copyWith(
        selected: DateTime.utc(day.year, day.month, day.day),
      );

  void shiftMonth(int delta) {
    final d = DateTime.utc(state.year, state.month + delta, 1);
    state = state.copyWith(year: d.year, month: d.month);
  }

  /// Salta a un día (mes incluido), p. ej. tras publicar una misa.
  void jumpTo(DateTime day, {bool? personal}) {
    final d = DateTime.utc(day.year, day.month, day.day);
    state = state.copyWith(
      year: d.year,
      month: d.month,
      selected: d,
      personal: personal,
    );
  }

  void setPersonal(bool value) => state = state.copyWith(personal: value);
}

final calendarControllerProvider =
    NotifierProvider<CalendarController, CalendarState>(CalendarController.new);
