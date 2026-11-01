import 'package:flutter/material.dart';

import '../theme/app_radii.dart';

/// Etiqueta de categoría en mayúsculas con tracking (Urgente / Aviso / Noticia).
class CategoryPill extends StatelessWidget {
  const CategoryPill(this.label, {super.key, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => _Pill(
        label: label.toUpperCase(),
        bg: bg,
        fg: fg,
        letterSpacing: 0.6,
        weight: FontWeight.w800,
        size: 11,
      );
}

/// Etiqueta genérica redondeada (ej. "Misa", "Personal", "Fijado").
class TagPill extends StatelessWidget {
  const TagPill(this.label, {super.key, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) =>
      _Pill(label: label, bg: bg, fg: fg, size: 11);
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.bg,
    required this.fg,
    required this.size,
    this.letterSpacing = 0,
    this.weight = FontWeight.w700,
  });

  final String label;
  final Color bg;
  final Color fg;
  final double size;
  final double letterSpacing;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fg,
            fontSize: size,
            fontWeight: weight,
            letterSpacing: letterSpacing,
          ),
        ),
      );
}
