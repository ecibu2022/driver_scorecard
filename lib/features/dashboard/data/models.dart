import 'package:equatable/equatable.dart';

import '../../../core/format/words.dart';

/// Models for `/me` and `/me/performance`.
///
/// Parsing is deliberately tolerant: almost every field can be null, and an
/// enum value this build does not know maps to `unknown` instead of crashing.
/// A field app cannot be patched the moment the backend adds a value.

enum Area {
  deliveries,
  completion,
  fuel,
  safety,
  driving,
  attendance,
  allowance,
  unknown;

  static Area parse(Object? raw) =>
      Area.values.firstWhere((a) => a.name == raw, orElse: () => Area.unknown);

  String get title => switch (this) {
    Area.deliveries => 'Deliveries',
    Area.completion => 'Trip completion',
    Area.fuel => 'Fuel',
    Area.safety => 'Safety',
    Area.driving => 'Driving',
    Area.attendance => 'Attendance',
    Area.allowance => 'Allowance',
    Area.unknown => 'Other',
  };
}

enum MeasureUnit {
  percent,
  count,
  km,
  kmPerLitre,
  kmPerHour,
  hours,
  hourOfDay,
  points,
  ugx,
  days,
  unknown;

  static MeasureUnit parse(Object? raw) => switch (raw) {
    'percent' => percent,
    'count' => count,
    'km' => km,
    'km_per_litre' => kmPerLitre,
    'km_per_hour' => kmPerHour,
    'hours' => hours,
    'hour_of_day' => hourOfDay,
    'points' => points,
    'ugx' => ugx,
    'days' => days,
    _ => unknown,
  };
}

enum Direction {
  higherIsBetter,
  lowerIsBetter,
  unknown;

  static Direction parse(Object? raw) => switch (raw) {
    'higher_is_better' => higherIsBetter,
    'lower_is_better' => lowerIsBetter,
    _ => unknown,
  };
}

class Band extends Equatable {
  const Band({required this.level, this.label});

  final String level;

  /// The business's word for the level, where it set one.
  final String? label;

  String get displayName =>
      (label == null || label!.trim().isEmpty) ? level : label!;

  static Band? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final level = json['level'];
    if (level is! String) return null;
    return Band(level: level, label: json['label'] as String?);
  }

  @override
  List<Object?> get props => [level, label];
}

class BandStep extends Equatable {
  const BandStep({required this.level, this.from});

  final String level;

  /// Where the level starts. Null for the lowest level.
  final num? from;

  static BandStep? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final level = json['level'];
    if (level is! String) return null;
    return BandStep(level: level, from: json['from'] as num?);
  }

  @override
  List<Object?> get props => [level, from];
}

/// How good a band is, from its position in [Measure.bands]. The API orders
/// bands highest first, so the app needs no thresholds of its own.
enum BandTone { good, middle, poor, none }

class Measure extends Equatable {
  const Measure({
    required this.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.target,
    required this.direction,
    required this.band,
    required this.bands,
    required this.notice,
  });

  final String key;
  final String label;
  final num? value;
  final MeasureUnit unit;
  final num? target;
  final Direction direction;
  final Band? band;
  final List<BandStep> bands;

  /// Why the target, band or value is missing, when it is.
  final String? notice;

  factory Measure.fromJson(Map<String, dynamic> json) => Measure(
    key: json['key'] as String? ?? '',
    label: json['label'] as String? ?? 'Unnamed measure',
    value: json['value'] as num?,
    unit: MeasureUnit.parse(json['unit']),
    target: json['target'] as num?,
    direction: Direction.parse(json['direction']),
    band: Band.fromJson(json['band']),
    bands: [
      for (final b in (json['bands'] as List? ?? const []))
        ?BandStep.fromJson(b),
    ],
    notice: json['notice'] as String?,
  );

  /// Whether the value meets the target, or null when either is missing.
  bool? get meetsTarget {
    final v = value, t = target;
    if (v == null || t == null) return null;
    return switch (direction) {
      Direction.higherIsBetter => v >= t,
      Direction.lowerIsBetter => v <= t,
      Direction.unknown => null,
    };
  }

  BandTone get tone {
    final current = band;
    if (current == null || bands.isEmpty) return BandTone.none;
    final index = bands.indexWhere((b) => b.level == current.level);
    if (index < 0) return BandTone.none;
    if (index == 0) return BandTone.good;
    if (index == bands.length - 1) return BandTone.poor;
    return BandTone.middle;
  }

  @override
  List<Object?> get props => [
    key,
    label,
    value,
    unit,
    target,
    direction,
    band,
    bands,
    notice,
  ];
}

class Period extends Equatable {
  const Period({this.from, this.to});

  /// Calendar dates (`YYYY-MM-DD`). Dates are shifted per driver, so never
  /// compare them with today's date.
  final String? from;
  final String? to;

  static Period fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const Period();
    return Period(from: json['from'] as String?, to: json['to'] as String?);
  }

  @override
  List<Object?> get props => [from, to];
}

class Driver extends Equatable {
  const Driver({
    required this.displayName,
    this.vehicle,
    this.vehicleClass,
    this.contract,
    required this.period,
    required this.areas,
  });

  final String displayName;
  final String? vehicle;
  final String? vehicleClass;
  final String? contract;
  final Period period;

  /// The areas this driver has data for. Show these, not a hardcoded list.
  final List<Area> areas;

  factory Driver.fromJson(Map<String, dynamic> json) => Driver(
    displayName: json['display_name'] as String? ?? 'Driver',
    vehicle: json['vehicle'] as String?,
    // `truck_small` → "Truck small".
    vehicleClass: apiWords(json['vehicle_class']),
    contract: json['contract'] as String?,
    period: Period.fromJson(json['period']),
    areas: [
      for (final a in (json['areas'] as List? ?? const []))
        if (Area.parse(a) != Area.unknown) Area.parse(a),
    ],
  );

  @override
  List<Object?> get props => [
    displayName,
    vehicle,
    vehicleClass,
    contract,
    period,
    areas,
  ];
}

class AreaPerformance extends Equatable {
  const AreaPerformance({required this.area, required this.measures});

  final Area area;
  final List<Measure> measures;

  @override
  List<Object?> get props => [area, measures];
}

class Performance extends Equatable {
  const Performance({
    required this.period,
    required this.overall,
    required this.areas,
  });

  final Period period;
  final Measure? overall;
  final List<AreaPerformance> areas;

  factory Performance.fromJson(Map<String, dynamic> json) {
    final overall = json['overall'];
    return Performance(
      period: Period.fromJson(json['period']),
      overall: overall is Map<String, dynamic>
          ? Measure.fromJson(overall)
          : null,
      areas: [
        for (final a in (json['areas'] as List? ?? const []))
          if (a is Map<String, dynamic>)
            AreaPerformance(
              area: Area.parse(a['area']),
              measures: [
                for (final m in (a['measures'] as List? ?? const []))
                  if (m is Map<String, dynamic>) Measure.fromJson(m),
              ],
            ),
      ],
    );
  }

  @override
  List<Object?> get props => [period, overall, areas];
}

/// Reads `meta.data_as_of` from any response envelope.
DateTime? dataAsOf(Map<String, dynamic> envelope) {
  final meta = envelope['meta'];
  if (meta is! Map<String, dynamic>) return null;
  final raw = meta['data_as_of'];
  return raw is String ? DateTime.tryParse(raw) : null;
}
