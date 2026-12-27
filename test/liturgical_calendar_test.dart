import 'package:acolitos_app/features/liturgy/liturgical_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

LiturgicalDay _l(int y, int m, int d) => liturgicalDay(DateTime.utc(y, m, d));

void main() {
  test('Pascua y Adviento', () {
    expect(easterSunday(2026), DateTime.utc(2026, 4, 5));
    expect(easterSunday(2027), DateTime.utc(2027, 3, 28));
    expect(easterSunday(2028), DateTime.utc(2028, 4, 16));
    expect(adventStart(2026), DateTime.utc(2026, 11, 29));
    expect(adventStart(2028), DateTime.utc(2028, 12, 3)); // Navidad en lunes
    expect(adventStart(2022), DateTime.utc(2022, 11, 27)); // Navidad en domingo
  });

  group('semana del 29 nov 2026', () {
    test('domingos de Adviento con su color', () {
      expect(_l(2026, 11, 29).name, 'I Domingo de Adviento');
      expect(_l(2026, 11, 29).color, LiturgicalColor.morado);
      expect(_l(2026, 12, 6).name, 'II Domingo de Adviento');
      expect(_l(2026, 12, 13).color, LiturgicalColor.rosa); // Gaudete
    });

    test('ferias y fiestas entre semana', () {
      expect(_l(2026, 11, 30).name, 'San Andrés, apóstol');
      expect(_l(2026, 11, 30).rank, LiturgicalRank.fiesta);
      expect(_l(2026, 12, 1).name, 'Martes de la I semana de Adviento');
      expect(_l(2026, 12, 1).isCelebration, isFalse);
      expect(_l(2026, 12, 8).name, 'La Inmaculada Concepción de la Virgen María');
    });
  });

  test('fin del año litúrgico', () {
    expect(_l(2026, 11, 22).name, 'Nuestro Señor Jesucristo, Rey del Universo');
    expect(_l(2026, 11, 23).name, 'Lunes de la XXXIV semana del Tiempo Ordinario');
    expect(_l(2026, 11, 15).name, 'XXXIII Domingo del Tiempo Ordinario');
  });

  test('Navidad, Epifanía (en domingo, Perú) y Bautismo', () {
    expect(_l(2026, 12, 25).name, 'La Natividad del Señor');
    expect(_l(2026, 12, 27).name, 'La Sagrada Familia de Jesús, María y José');
    expect(_l(2026, 12, 28).name, 'Los Santos Inocentes, mártires');
    expect(_l(2026, 12, 30).name, 'Día VI de la Octava de Navidad');
    expect(_l(2026, 1, 1).name, 'Santa María, Madre de Dios');
    expect(_l(2026, 1, 4).name, 'La Epifanía del Señor');
    expect(_l(2026, 1, 11).name, 'El Bautismo del Señor');
    expect(_l(2026, 1, 12).name, 'Lunes de la I semana del Tiempo Ordinario');
    expect(_l(2026, 1, 18).name, 'II Domingo del Tiempo Ordinario');
  });

  test('Cuaresma, Semana Santa y Pascua 2026', () {
    expect(_l(2026, 2, 18).name, 'Miércoles de Ceniza');
    expect(_l(2026, 2, 19).name, 'Jueves después de Ceniza');
    expect(_l(2026, 2, 22).name, 'I Domingo de Cuaresma');
    expect(_l(2026, 3, 15).color, LiturgicalColor.rosa); // Laetare
    expect(_l(2026, 3, 19).name, 'San José, esposo de la Virgen María');
    expect(_l(2026, 3, 29).name, 'Domingo de Ramos de la Pasión del Señor');
    expect(_l(2026, 3, 31).name, 'Martes Santo');
    expect(_l(2026, 4, 2).name, 'Jueves Santo · Misa de la Cena del Señor');
    expect(_l(2026, 4, 3).color, LiturgicalColor.rojo);
    expect(_l(2026, 4, 5).name, 'Domingo de Pascua de la Resurrección del Señor');
    expect(_l(2026, 4, 6).name, 'Lunes de la Octava de Pascua');
    expect(_l(2026, 4, 12).name, 'II Domingo de Pascua o de la Divina Misericordia');
    expect(_l(2026, 4, 19).name, 'III Domingo de Pascua');
    expect(_l(2026, 5, 17).name, 'La Ascensión del Señor');
    expect(_l(2026, 5, 24).name, 'Domingo de Pentecostés');
    expect(_l(2026, 5, 25).name, 'Lunes de la VIII semana del Tiempo Ordinario');
    expect(_l(2026, 5, 31).name, 'La Santísima Trinidad');
    expect(_l(2026, 6, 7).name, 'El Santísimo Cuerpo y Sangre de Cristo');
    expect(_l(2026, 6, 12).name, 'El Sagrado Corazón de Jesús');
  });

  test('celebraciones de Perú y de la parroquia', () {
    expect(_l(2026, 8, 30).name, 'Santa Rosa de Lima, patrona del Perú'); // desplaza al domingo
    expect(_l(2026, 9, 18).name, 'San Juan Macías, patrono de la parroquia');
    expect(_l(2026, 11, 3).name, 'San Martín de Porres, religioso');
    expect(_l(2026, 11, 2).name, 'Conmemoración de todos los fieles difuntos');
  });

  test('una fiesta no desplaza al domingo, salvo las del Señor', () {
    // 25 jul 2027 es domingo: se celebra el domingo, no Santiago.
    expect(_l(2027, 7, 25).name, 'XVII Domingo del Tiempo Ordinario');
    // 6 ago 2028 es domingo: la Transfiguración sí lo desplaza.
    expect(_l(2028, 8, 6).name, 'La Transfiguración del Señor');
  });

  test('traslados de solemnidades', () {
    // 8 dic 2030 es II Domingo de Adviento: la Inmaculada pasa al lunes.
    expect(_l(2030, 12, 8).name, 'II Domingo de Adviento');
    expect(_l(2030, 12, 9).name, 'La Inmaculada Concepción de la Virgen María');
    // 25 mar 2027 es Jueves Santo: la Anunciación pasa al lunes tras la octava.
    expect(_l(2027, 3, 25).name, 'Jueves Santo · Misa de la Cena del Señor');
    expect(_l(2027, 4, 5).name, 'La Anunciación del Señor');
  });

  test('todos los días de varios años tienen nombre y no fallan', () {
    for (var d = DateTime.utc(2025, 1, 1); d.year < 2032; d = d.add(const Duration(days: 1))) {
      final l = liturgicalDay(d);
      expect(l.name, isNotEmpty, reason: '$d');
      expect(l.name, isNot(contains('null')), reason: '$d');
    }
  });

  test('números romanos', () {
    expect([1, 4, 9, 14, 19, 33, 34].map(roman), ['I', 'IV', 'IX', 'XIV', 'XIX', 'XXXIII', 'XXXIV']);
  });
}
