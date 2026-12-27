import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radii.dart';

abstract final class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      primary: AppColors.navy,
      secondary: AppColors.gold,
      surface: AppColors.surface,
      error: AppColors.danger,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Archivo',
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: InkRipple.splashFactory,
      textTheme: ThemeData.light().textTheme.apply(
            fontFamily: 'Archivo',
            bodyColor: AppColors.text,
            displayColor: AppColors.text,
          ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.all(12),
        border: _border(AppColors.border),
        enabledBorder: _border(AppColors.border),
        focusedBorder: _border(AppColors.navy),
      ),
    );
  }

  static OutlineInputBorder _border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        borderSide: BorderSide(color: c, width: 1.5),
      );
}
