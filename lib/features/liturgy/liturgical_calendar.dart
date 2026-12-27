/// Calendario litúrgico (rito romano, con las celebraciones propias de Perú y de
/// la parroquia San Juan Macías).
///
/// Da el nombre de cada día: domingos y tiempos (Adviento, Navidad, Cuaresma,
/// Triduo, Pascua, Tiempo Ordinario), solemnidades y fiestas. No incluye las
/// memorias del santoral: en esos días se muestra la feria.
///
/// Todas las fechas se tratan como días de calendario (sin hora). Usa
/// `DateTime.utc(año, mes, día)` o cualquier DateTime: solo se leen año, mes y día.
library;

enum LiturgicalSeason { adviento, navidad, cuaresma, triduo, pascua, ordinario }

enum LiturgicalColor {
  morado('Morado'),
  rosa('Rosa'),
  blanco('Blanco'),
  rojo('Rojo'),
  verde('Verde');

  const LiturgicalColor(this.label);
  final String label;
}

enum LiturgicalRank {
  feria('Feria'),
  fiesta('Fiesta'),
  domingo('Domingo'),
  solemnidad('Solemnidad');

  const LiturgicalRank(this.label);
  final String label;
}

class LiturgicalDay {
  const LiturgicalDay({
    required this.name,
    required this.season,
    required this.rank,
    required this.color,
  });

  final String name;
  final LiturgicalSeason season;
  final LiturgicalRank rank;
  final LiturgicalColor color;

  /// Domingo, fiesta o solemnidad: merece aparecer como título de la misa.
  bool get isCelebration => rank != LiturgicalRank.feria;

  @override
  String toString() => '$name (${rank.label}, ${color.label})';
}

// Opciones de la Conferencia Episcopal Peruana: estas solemnidades se
// trasladan al domingo. Si cambian, basta con ajustar estas constantes.
const ascensionOnSunday = true;
const corpusChristiOnSunday = true;

const _weekdays = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String roman(int n) {
  const values = [40, 10, 9, 5, 4, 1];
  const symbols = ['XL', 'X', 'IX', 'V', 'IV', 'I'];
  final sb = StringBuffer();
  var rest = n;
  for (var i = 0; i < values.length; i++) {
    while (rest >= values[i]) {
      sb.write(symbols[i]);
      rest -= values[i];
    }
  }
  return sb.toString();
}

DateTime _d(int y, int m, int d) => DateTime.utc(y, m, d);
DateTime _day(DateTime x) => DateTime.utc(x.year, x.month, x.day);
DateTime _add(DateTime x, int days) => DateTime.utc(x.year, x.month, x.day + days);
int _diff(DateTime a, DateTime b) => _day(a).difference(_day(b)).inDays;

/// Domingo de Pascua (algoritmo gregoriano anónimo).
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return _d(year, month, day);
}

/// Domingo en o antes de [x].
DateTime _sundayOnOrBefore(DateTime x) => _add(x, -(x.weekday % 7));

/// Primer domingo de Adviento: cuarto domingo antes de Navidad.
DateTime adventStart(int year) {
  final christmas = _d(year, 12, 25);
  final w = christmas.weekday % 7; // domingo -> 0
  final fourth = _add(christmas, -(w == 0 ? 7 : w));
  return _add(fourth, -21);
}

/// Epifanía (en Perú, domingo entre el 2 y el 8 de enero).
DateTime epiphany(int year) {
  final jan2 = _d(year, 1, 2);
  return _add(jan2, (7 - jan2.weekday % 7) % 7);
}

/// Bautismo del Señor: domingo después de la Epifanía, o lunes si la Epifanía
/// cae el 7 u 8 de enero.
DateTime baptismOfTheLord(int year) {
  final ep = epiphany(year);
  return ep.day >= 7 ? _add(ep, 1) : _add(ep, 7);
}

/// Sagrada Familia: domingo de la octava de Navidad, o 30 de diciembre si no hay.
DateTime holyFamily(int year) {
  for (var d = 26; d <= 31; d++) {
    if (_d(year, 12, d).weekday == DateTime.sunday) return _d(year, 12, d);
  }
  return _d(year, 12, 30);
}

class _Fixed {
  const _Fixed(this.month, this.day, this.name, this.rank, this.color, {this.ofTheLord = false});

  final int month;
  final int day;
  final String name;
  final LiturgicalRank rank;
  final LiturgicalColor color;

  /// Fiestas del Señor: también desplazan a los domingos del Tiempo Ordinario.
  final bool ofTheLord;
}

const _s = LiturgicalRank.solemnidad;
const _f = LiturgicalRank.fiesta;
const _w = LiturgicalColor.blanco;
const _r = LiturgicalColor.rojo;

const _fixed = <_Fixed>[
  _Fixed(1, 25, 'La Conversión de San Pablo, apóstol', _f, _w),
  _Fixed(2, 2, 'La Presentación del Señor', _f, _w, ofTheLord: true),
  _Fixed(2, 22, 'La Cátedra de San Pedro, apóstol', _f, _w),
  _Fixed(3, 19, 'San José, esposo de la Virgen María', _s, _w),
  _Fixed(3, 25, 'La Anunciación del Señor', _s, _w),
  _Fixed(4, 25, 'San Marcos, evangelista', _f, _r),
  _Fixed(5, 3, 'Santos Felipe y Santiago, apóstoles', _f, _r),
  _Fixed(5, 14, 'San Matías, apóstol', _f, _r),
  _Fixed(5, 31, 'La Visitación de la Virgen María', _f, _w),
  _Fixed(6, 24, 'La Natividad de San Juan Bautista', _s, _w),
  _Fixed(6, 29, 'San Pedro y San Pablo, apóstoles', _s, _r),
  _Fixed(7, 3, 'Santo Tomás, apóstol', _f, _r),
  _Fixed(7, 22, 'Santa María Magdalena', _f, _w),
  _Fixed(7, 25, 'Santiago, apóstol', _f, _r),
  _Fixed(8, 6, 'La Transfiguración del Señor', _f, _w, ofTheLord: true),
  _Fixed(8, 10, 'San Lorenzo, diácono y mártir', _f, _r),
  _Fixed(8, 15, 'La Asunción de la Virgen María', _s, _w),
  _Fixed(8, 24, 'San Bartolomé, apóstol', _f, _r),
  _Fixed(8, 30, 'Santa Rosa de Lima, patrona del Perú', _s, _w),
  _Fixed(9, 8, 'La Natividad de la Virgen María', _f, _w),
  _Fixed(9, 14, 'La Exaltación de la Santa Cruz', _f, _r, ofTheLord: true),
  _Fixed(9, 18, 'San Juan Macías, patrono de la parroquia', _s, _w),
  _Fixed(9, 21, 'San Mateo, apóstol y evangelista', _f, _r),
  _Fixed(9, 29, 'Santos Arcángeles Miguel, Gabriel y Rafael', _f, _w),
  _Fixed(10, 18, 'San Lucas, evangelista', _f, _r),
  _Fixed(10, 28, 'Santos Simón y Judas, apóstoles', _f, _r),
  _Fixed(11, 1, 'Todos los Santos', _s, _w),
  _Fixed(11, 2, 'Conmemoración de todos los fieles difuntos', _s, LiturgicalColor.morado),
  _Fixed(11, 3, 'San Martín de Porres, religioso', _f, _w),
  _Fixed(11, 9, 'La Dedicación de la Basílica de Letrán', _f, _w, ofTheLord: true),
  _Fixed(11, 30, 'San Andrés, apóstol', _f, _r),
  _Fixed(12, 8, 'La Inmaculada Concepción de la Virgen María', _s, _w),
  _Fixed(12, 12, 'Nuestra Señora de Guadalupe', _f, _w),
];

/// Calcula el día litúrgico de [date].
LiturgicalDay liturgicalDay(DateTime date) => _Year.of(date.year).dayOf(_day(date));

class _Year {
  _Year(this.year)
      : easter = easterSunday(year),
        advent1 = adventStart(year),
        baptism = baptismOfTheLord(year);

  static final _cache = <int, _Year>{};
  static _Year of(int year) => _cache.putIfAbsent(year, () => _Year(year));

  final int year;
  final DateTime easter;
  final DateTime advent1;
  final DateTime baptism;

  DateTime get ashWednesday => _add(easter, -46);
  DateTime get palmSunday => _add(easter, -7);
  DateTime get pentecost => _add(easter, 49);
  DateTime get christTheKing => _add(advent1, -7);

  /// Días en que no se celebra ninguna solemnidad (se traslada).
  bool _privileged(DateTime d) {
    if (!d.isBefore(palmSunday) && !d.isAfter(_add(easter, 7))) return true; // Semana Santa y octava
    if (d == ashWednesday) return true;
    if (d.weekday == DateTime.sunday) {
      final s = _seasonOf(d);
      return s == LiturgicalSeason.adviento ||
          s == LiturgicalSeason.cuaresma ||
          s == LiturgicalSeason.pascua;
    }
    if (d.month == 12 && d.day >= 25) return true; // Navidad y su octava
    if (d.month == 1 && d.day == 1) return true;
    return false;
  }

  late final Map<DateTime, _Fixed> _solemnities = () {
    final map = <DateTime, _Fixed>{};
    for (final f in _fixed.where((f) => f.rank == LiturgicalRank.solemnidad)) {
      var d = _d(year, f.month, f.day);
      if (_privileged(d)) {
        final inHolyWeekOrOctave = !d.isBefore(palmSunday) && !d.isAfter(_add(easter, 7));
        if (inHolyWeekOrOctave && f.month == 3 && f.day == 19) {
          d = _add(palmSunday, -1); // San José: sábado antes de Ramos
        } else if (inHolyWeekOrOctave) {
          d = _add(easter, 8); // lunes después del II domingo de Pascua
        } else {
          do {
            d = _add(d, 1);
          } while (_privileged(d) || map.containsKey(d));
        }
      }
      map[d] = f;
    }
    return map;
  }();

  LiturgicalSeason _seasonOf(DateTime d) {
    if (!d.isBefore(advent1) && d.isBefore(_d(year, 12, 25))) return LiturgicalSeason.adviento;
    if (!d.isBefore(_d(year, 12, 25))) return LiturgicalSeason.navidad;
    if (!d.isAfter(baptism)) return LiturgicalSeason.navidad;
    if (!d.isBefore(ashWednesday) && d.isBefore(_add(easter, -3))) return LiturgicalSeason.cuaresma;
    if (!d.isBefore(_add(easter, -3)) && d.isBefore(easter)) return LiturgicalSeason.triduo;
    if (!d.isBefore(easter) && !d.isAfter(pentecost)) return LiturgicalSeason.pascua;
    return LiturgicalSeason.ordinario;
  }

  LiturgicalDay dayOf(DateTime d) {
    final season = _seasonOf(d);
    final wd = _weekdays[d.weekday - 1];
    final sunday = d.weekday == DateTime.sunday;

    LiturgicalDay day(String name, LiturgicalRank rank, LiturgicalColor color) =>
        LiturgicalDay(name: name, season: season, rank: rank, color: color);

    // 1. Triduo, Pascua, Navidad y días que nada desplaza.
    if (d == easter) {
      return day('Domingo de Pascua de la Resurrección del Señor', _s, _w);
    }
    if (d == _add(easter, -3)) return day('Jueves Santo · Misa de la Cena del Señor', _s, _w);
    if (d == _add(easter, -2)) return day('Viernes Santo de la Pasión del Señor', _s, _r);
    if (d == _add(easter, -1)) return day('Sábado Santo · Vigilia Pascual', _s, _w);
    if (d == palmSunday) {
      return day('Domingo de Ramos de la Pasión del Señor', LiturgicalRank.domingo, _r);
    }
    if (d.isAfter(palmSunday) && d.isBefore(_add(easter, -3))) {
      return day('$wd Santo', LiturgicalRank.feria, LiturgicalColor.morado);
    }
    if (d.isAfter(easter) && d.isBefore(_add(easter, 7))) {
      return day('$wd de la Octava de Pascua', _s, _w);
    }
    if (d == ashWednesday) return day('Miércoles de Ceniza', LiturgicalRank.feria, LiturgicalColor.morado);
    if (d.month == 12 && d.day == 25) return day('La Natividad del Señor', _s, _w);
    if (d.month == 1 && d.day == 1) return day('Santa María, Madre de Dios', _s, _w);

    // 2. Solemnidades movibles.
    if (d == _add(easter, 7)) {
      return day('II Domingo de Pascua o de la Divina Misericordia', LiturgicalRank.domingo, _w);
    }
    if (d == _add(easter, ascensionOnSunday ? 42 : 39)) return day('La Ascensión del Señor', _s, _w);
    if (d == pentecost) return day('Domingo de Pentecostés', _s, _r);
    if (d == _add(easter, 56)) return day('La Santísima Trinidad', _s, _w);
    if (d == _add(easter, corpusChristiOnSunday ? 63 : 60)) {
      return day('El Santísimo Cuerpo y Sangre de Cristo', _s, _w);
    }
    if (d == _add(easter, 68)) return day('El Sagrado Corazón de Jesús', _s, _w);
    if (d == christTheKing) return day('Nuestro Señor Jesucristo, Rey del Universo', _s, _w);
    if (season == LiturgicalSeason.navidad) {
      if (d == holyFamily(year)) {
        return day('La Sagrada Familia de Jesús, María y José', _f, _w);
      }
      if (d == epiphany(year)) return day('La Epifanía del Señor', _s, _w);
      if (d == baptism) return day('El Bautismo del Señor', _f, _w);
    }

    // 3. Domingos de Adviento, Cuaresma y Pascua (no los desplaza nada).
    if (sunday && season == LiturgicalSeason.adviento) {
      final n = _diff(d, advent1) ~/ 7 + 1;
      return day('${roman(n)} Domingo de Adviento', LiturgicalRank.domingo,
          n == 3 ? LiturgicalColor.rosa : LiturgicalColor.morado);
    }
    if (sunday && season == LiturgicalSeason.cuaresma) {
      final n = _diff(d, _add(ashWednesday, 4)) ~/ 7 + 1;
      return day('${roman(n)} Domingo de Cuaresma', LiturgicalRank.domingo,
          n == 4 ? LiturgicalColor.rosa : LiturgicalColor.morado);
    }
    if (sunday && season == LiturgicalSeason.pascua) {
      final n = _diff(d, easter) ~/ 7 + 1;
      return day('${roman(n)} Domingo de Pascua', LiturgicalRank.domingo, _w);
    }

    // 4. Solemnidades fijas (ya trasladadas) y fiestas.
    final sol = _solemnities[d];
    if (sol != null) return day(sol.name, sol.rank, sol.color);

    final fixed = _fixed
        .where((f) => f.rank == LiturgicalRank.fiesta && f.month == d.month && f.day == d.day)
        .firstOrNull;
    final octave = d.month == 12 && d.day >= 26;
    if (octave && !sunday) {
      if (d.day == 26) return day('San Esteban, protomártir', _f, _r);
      if (d.day == 27) return day('San Juan, apóstol y evangelista', _f, _w);
      if (d.day == 28) return day('Los Santos Inocentes, mártires', _f, _r);
      return day('Día ${roman(d.day - 24)} de la Octava de Navidad', LiturgicalRank.feria, _w);
    }
    if (fixed != null) {
      final inOrdinarySunday = sunday && season == LiturgicalSeason.ordinario;
      if (!sunday || (inOrdinarySunday && fixed.ofTheLord)) {
        return day(fixed.name, fixed.rank, fixed.color);
      }
    }

    // 5. Domingos y ferias según el tiempo.
    switch (season) {
      case LiturgicalSeason.adviento:
        final n = _diff(d, advent1) ~/ 7 + 1;
        return day('$wd de la ${roman(n)} semana de Adviento', LiturgicalRank.feria,
            LiturgicalColor.morado);
      case LiturgicalSeason.navidad:
        final ep = epiphany(year);
        if (d.month == 1 && d.isAfter(ep)) {
          return day('$wd después de la Epifanía', LiturgicalRank.feria, _w);
        }
        if (sunday) {
          return day('II Domingo después de Navidad', LiturgicalRank.domingo, _w);
        }
        return day('$wd del tiempo de Navidad', LiturgicalRank.feria, _w);
      case LiturgicalSeason.cuaresma:
        final lent1 = _add(ashWednesday, 4);
        if (d.isBefore(lent1)) {
          return day('$wd después de Ceniza', LiturgicalRank.feria, LiturgicalColor.morado);
        }
        final n = _diff(d, lent1) ~/ 7 + 1;
        return day('$wd de la ${roman(n)} semana de Cuaresma', LiturgicalRank.feria,
            LiturgicalColor.morado);
      case LiturgicalSeason.pascua:
        final n = _diff(d, easter) ~/ 7 + 1;
        return day('$wd de la ${roman(n)} semana de Pascua', LiturgicalRank.feria, _w);
      case LiturgicalSeason.triduo:
        return day(wd, LiturgicalRank.feria, LiturgicalColor.morado); // no ocurre
      case LiturgicalSeason.ordinario:
        final n = _ordinaryWeek(d);
        if (sunday) {
          return day('${roman(n)} Domingo del Tiempo Ordinario', LiturgicalRank.domingo,
              LiturgicalColor.verde);
        }
        return day('$wd de la ${roman(n)} semana del Tiempo Ordinario', LiturgicalRank.feria,
            LiturgicalColor.verde);
    }
  }

  int _ordinaryWeek(DateTime d) {
    final weekSunday = _sundayOnOrBefore(d);
    if (d.isBefore(ashWednesday)) {
      return _diff(weekSunday, _sundayOnOrBefore(baptism)) ~/ 7 + 1;
    }
    return 34 - _diff(christTheKing, weekSunday) ~/ 7;
  }
}
