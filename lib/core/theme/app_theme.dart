import 'package:flutter/material.dart';

import 'brand_colors.dart';
import 'status_colors.dart';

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
      surfaceContainerLowest: BrandColors.surface,
      surfaceContainerLow: BrandColors.surfaceLow,
      surfaceContainer: BrandColors.surfaceContainer,
      surfaceContainerHighest: const Color(0xFFE6E0EA),
      outlineVariant: BrandColors.outline,
      error: BrandColors.danger,
    );
    return _build(scheme, StatusColors.light, BrandColors.purple);
  }

  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: BrandColors.purple,
          brightness: Brightness.dark,
        ).copyWith(
          primary: const Color(0xFFDDB8F6),
          onPrimary: const Color(0xFF3D1557),
          primaryContainer: const Color(0xFF55306F),
          onPrimaryContainer: const Color(0xFFF2DAFF),
          tertiary: BrandColors.cyan,
          surface: const Color(0xFF16121A),
          // Cards (lowest) sit lighter than the page (low), as on LinkedIn.
          surfaceContainerLowest: const Color(0xFF1D1921),
          surfaceContainerLow: const Color(0xFF0F0C11),
          surfaceContainer: const Color(0xFF231E27),
          surfaceContainerHighest: const Color(0xFF38323D),
        );
    // The brand purple stays the header colour in the dark theme too.
    return _build(scheme, StatusColors.dark, const Color(0xFF3A1B50));
  }

  static ThemeData _build(ColorScheme scheme, StatusColors status, Color bar) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme;
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surfaceContainerLow,
      extensions: [status],
      textTheme: text.copyWith(
        displaySmall: text.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.6),
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52), // big tap target
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: text.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
