import 'package:flutter/material.dart';

import '../../core/utils/lima_time.dart';
import 'liturgical_calendar.dart';

Color liturgicalSwatch(LiturgicalColor c) => switch (c) {
      LiturgicalColor.morado => const Color(0xFF6B3FA0),
      LiturgicalColor.rosa => const Color(0xFFE08AAE),
      LiturgicalColor.blanco => const Color(0xFFE6C46B), // blanco/dorado: visible sobre fondo claro
      LiturgicalColor.rojo => const Color(0xFFC0392B),
      LiturgicalColor.verde => const Color(0xFF2E8B57),
    };

/// "● II Domingo de Adviento" para el día (en Lima) del instante [instant].
class LiturgicalLine extends StatelessWidget {
  const LiturgicalLine({
    super.key,
    required this.instant,
    this.color,
    this.fontSize = 13,
  });

  final DateTime instant;

  /// Color del texto (por defecto, el del tema).
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final day = liturgicalDay(limaDate(instant));
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: liturgicalSwatch(day.color),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33000000), width: 0.5),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            day.name,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: day.isCelebration ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
