import 'package:flutter/material.dart';

import 'brand_colors.dart';

/// Status colours that follow the light or dark theme. Every pair passes
/// WCAG AA for text on its background.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.good,
    required this.goodBg,
    required this.middle,
    required this.middleBg,
    required this.poor,
    required this.poorBg,
    required this.neutral,
    required this.neutralBg,
  });

  final Color good;
  final Color goodBg;
  final Color middle;
  final Color middleBg;
  final Color poor;
  final Color poorBg;
  final Color neutral;
  final Color neutralBg;

  static const light = StatusColors(
    good: BrandColors.success,
    goodBg: BrandColors.successBg,
    middle: BrandColors.warning,
    middleBg: BrandColors.warningBg,
    poor: BrandColors.danger,
    poorBg: BrandColors.dangerBg,
    neutral: BrandColors.neutral,
    neutralBg: BrandColors.neutralBg,
  );

  static const dark = StatusColors(
    good: Color(0xFF8BDBA4),
    goodBg: Color(0xFF123A21),
    middle: Color(0xFFFFB68A),
    middleBg: Color(0xFF4A260C),
    poor: Color(0xFFFFB4AB),
    poorBg: Color(0xFF5C1414),
    neutral: Color(0xFFD3C8D9),
    neutralBg: Color(0xFF332C38),
  );

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>() ?? light;

  @override
  StatusColors copyWith({
    Color? good,
    Color? goodBg,
    Color? middle,
    Color? middleBg,
    Color? poor,
    Color? poorBg,
    Color? neutral,
    Color? neutralBg,
  }) => StatusColors(
    good: good ?? this.good,
    goodBg: goodBg ?? this.goodBg,
    middle: middle ?? this.middle,
    middleBg: middleBg ?? this.middleBg,
    poor: poor ?? this.poor,
    poorBg: poorBg ?? this.poorBg,
    neutral: neutral ?? this.neutral,
    neutralBg: neutralBg ?? this.neutralBg,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      good: Color.lerp(good, other.good, t)!,
      goodBg: Color.lerp(goodBg, other.goodBg, t)!,
      middle: Color.lerp(middle, other.middle, t)!,
      middleBg: Color.lerp(middleBg, other.middleBg, t)!,
      poor: Color.lerp(poor, other.poor, t)!,
      poorBg: Color.lerp(poorBg, other.poorBg, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralBg: Color.lerp(neutralBg, other.neutralBg, t)!,
    );
  }
}
