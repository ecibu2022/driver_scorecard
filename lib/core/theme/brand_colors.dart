import 'package:flutter/material.dart';

/// Klan Logistics brand palette, taken from the company website's theme.
class BrandColors {
  const BrandColors._();

  /// Klan purple: the primary brand colour. White text on it passes WCAG AA.
  static const purple = Color(0xFF522870);
  static const purpleLight = Color(0xFFE7D6F5);

  /// Klan cyan: an accent only. White text on it fails contrast, so it is
  /// never used behind text.
  static const cyan = Color(0xFF00BDFD);
  static const cyanLight = Color(0xFFC3E8FF);

  /// Deeper blue for text-coloured accents (links, secondary buttons).
  static const blue = Color(0xFF007FB6);
  static const navy = Color(0xFF003A59);

  static const ink = Color(0xFF1A151E);
  static const inkMuted = Color(0xFF4B4451);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFF4F2EE);
  static const surfaceContainer = Color(0xFFF0EDF3);
  static const outline = Color(0xFFCDC3D3);

  // Status colours, also from the brand theme.
  static const success = Color(0xFF1A6B35);
  static const successBg = Color(0xFFE8F5ED);
  static const warning = Color(
    0xFFB34A0F,
  ); // darkened from #F26419 for text contrast
  static const warningBg = Color(0xFFFFF3E8);
  static const danger = Color(0xFFBA1A1A);
  static const dangerBg = Color(0xFFFFDAD6);
  static const neutral = Color(0xFF4B4451);
  static const neutralBg = Color(0xFFF0EDF3);
}
