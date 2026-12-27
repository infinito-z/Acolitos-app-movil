import 'package:flutter/material.dart';

/// Paleta blanco y negro (hábito dominico de San Juan Macías). Los nombres
/// navy/gold/cream se conservan por compatibilidad: ahora son negro/plata/gris.
abstract final class AppColors {
  // Marca
  static const navy = Color(0xFF0D0D0D);
  static const navy2 = Color(0xFF262626);
  static const navyDeep = Color(0xFF000000);
  static const gold = Color(0xFFBFBFBF);
  static const goldLight = Color(0xFFFFFFFF);
  static const goldText = Color(0xFF404040);
  static const goldKicker = Color(0xFFD4D4D4);

  // Cremas
  static const cream = Color(0xFFE8E8E8);
  static const cream2 = Color(0xFFEFEFEF);
  static const cream3 = Color(0xFFF3F3F3);
  static const cream4 = Color(0xFFF8F8F8);

  // Superficies
  static const background = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);
  static const chip = Color(0xFFF0F0F0);
  static const chip2 = Color(0xFFE8E8E8);

  // Texto
  static const text = navy;
  static const textMuted = Color(0xFF666666);
  static const textSoft = Color(0xFF4D4D4D);
  static const textFaint = Color(0xFF8C8C8C);
  static const onNavy = Color(0xFFC4C4C4);

  // Bordes
  static const border = Color(0xFFD9D9D9);
  static const divider = Color(0xFFEBEBEB);

  // Evento personal
  static const personal = Color(0xFF595959);
  static const personalBg = Color(0xFFEBEBEB);
  static const personalFg = Color(0xFF333333);

  // Estados de asistencia
  static const okBg = Color(0xFFE1F3E8);
  static const okFg = Color(0xFF1D6B41);
  static const okBar = Color(0xFF2E8B57);
  static const noBg = Color(0xFFFBE4E1);
  static const noFg = Color(0xFFA32D20);
  static const noBar = Color(0xFFD9594A);
  static const pendingBg = Color(0xFFEFEFEF);
  static const pendingFg = Color(0xFF404040);

  static const danger = Color(0xFFC0392B);
  static const badge = Color(0xFFE5533D);
}
