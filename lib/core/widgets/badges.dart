import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Día + mes (48×54), usado en listas de actividades e historial.
class DateBadge extends StatelessWidget {
  const DateBadge({
    super.key,
    required this.day,
    required this.month,
    this.bg = AppColors.chip2,
    this.fg = AppColors.navy,
  });

  final int day;
  final String month;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 54,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$day',
              style: TextStyle(
                color: fg,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              month.toUpperCase(),
              style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
}

/// Hora en cuadro 58×58 (calendario). Navy/dorado para misas, índigo para personales.
class TimeBadge extends StatelessWidget {
  const TimeBadge(
    this.time, {
    super.key,
    this.bg = AppColors.navy,
    this.fg = AppColors.goldLight,
  });

  final String time;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        width: 58,
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          time,
          style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w800),
        ),
      );
}

/// Avatar circular con iniciales (o foto si se provee).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(
    this.initials, {
    super.key,
    this.size = 44,
    this.bg = AppColors.gold,
    this.fg = AppColors.navy,
    this.image,
  });

  final String initials;
  final double size;
  final Color bg;
  final Color fg;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          image: image == null
              ? null
              : DecorationImage(image: image!, fit: BoxFit.cover),
        ),
        child: image != null
            ? null
            : Text(
                initials,
                style: TextStyle(
                  color: fg,
                  fontSize: size * 0.36,
                  fontWeight: FontWeight.w800,
                ),
              ),
      );
}

/// Chip de acólito asignado: avatar pequeño + nombre.
class CrewChip extends StatelessWidget {
  const CrewChip({super.key, required this.name, required this.initials});

  final String name;
  final String initials;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InitialsAvatar(
              initials,
              size: 26,
              bg: AppColors.navy,
              fg: AppColors.goldLight,
            ),
            const SizedBox(width: 8),
            Text(
              name,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}
