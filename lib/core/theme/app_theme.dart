import 'package:flutter/material.dart';

import 'brand_colors.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: BrandColors.purple).copyWith(
      primary: BrandColors.purple,
      onPrimary: Colors.white,
      primaryContainer: BrandColors.purpleLight,
      onPrimaryContainer: BrandColors.purple,
      secondary: BrandColors.blue,
      onSecondary: Colors.white,
      tertiary: BrandColors.cyan,
      tertiaryContainer: BrandColors.cyanLight,
      onTertiaryContainer: BrandColors.navy,
      surface: BrandColors.surface,
      onSurface: BrandColors.ink,
      onSurfaceVariant: BrandColors.inkMuted,
      surfaceContainerLow: BrandColors.surfaceLow,
      surfaceContainer: BrandColors.surfaceContainer,
      outlineVariant: BrandColors.outline,
      error: BrandColors.danger,
    );

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: BrandColors.surfaceLow,
      appBarTheme: const AppBarTheme(
        backgroundColor: BrandColors.purple,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: BrandColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: BrandColors.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52), // big tap target
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BrandColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
