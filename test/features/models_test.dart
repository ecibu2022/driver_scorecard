import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> measure({
  Object? value = 0.8,
  Object? target = 0.9,
  String direction = 'higher_is_better',
  Object? band = const {'level': 'B', 'label': 'Fair'},
  String unit = 'percent',
  String? notice,
}) => {
  'key': 'completion.success_rate',
  'label': 'Success rate',
  'value': value,
  'unit': unit,
  'target': target,
  'direction': direction,
  'band': band,
  'bands': [
    {'level': 'A', 'from': 0.9},
    {'level': 'B', 'from': 0.75},
    {'level': 'C', 'from': null},
  ],
  'notice': notice,
};

void main() {
  test('band tone comes from the band order, not app thresholds', () {
    expect(Measure.fromJson(measure(band: {'level': 'A'})).tone, BandTone.good);
    expect(
      Measure.fromJson(measure(band: {'level': 'B'})).tone,
      BandTone.middle,
    );
    expect(Measure.fromJson(measure(band: {'level': 'C'})).tone, BandTone.poor);
    expect(Measure.fromJson(measure(band: null)).tone, BandTone.none);
  });

  test('band label falls back to level', () {
    expect(Band.fromJson({'level': 'B', 'label': 'Fair'})!.displayName, 'Fair');
    expect(Band.fromJson({'level': 'B', 'label': null})!.displayName, 'B');
  });

  test('lower is better flips the target check', () {
    expect(
      Measure.fromJson(
        measure(value: 3, target: 5, direction: 'lower_is_better'),
      ).meetsTarget,
      isTrue,
    );
    expect(
      Measure.fromJson(
        measure(value: 7, target: 5, direction: 'lower_is_better'),
      ).meetsTarget,
      isFalse,
    );
    expect(Measure.fromJson(measure(target: null)).meetsTarget, isNull);
  });

  test('nulls and unknown enum values do not crash parsing', () {
    final m = Measure.fromJson({
      'key': 'x',
      'label': null,
      'value': null,
      'unit': 'furlongs',
      'target': null,
      'direction': 'sideways',
      'band': null,
      'bands': null,
      'notice': 'No target is set for this measure.',
    });
    expect(m.unit, MeasureUnit.unknown);
    expect(m.direction, Direction.unknown);
    expect(m.bands, isEmpty);
    expect(m.notice, isNotNull);
  });

  test('performance and driver parse, skipping unknown areas', () {
    final perf = Performance.fromJson({
      'period': {'from': '2026-01-01', 'to': '2026-03-31'},
      'overall': measure(unit: 'points'),
      'areas': [
        {
          'area': 'fuel',
          'measures': [measure()],
        },
        {'area': 'teleport', 'measures': []},
      ],
    });
    expect(perf.areas.first.area, Area.fuel);
    expect(perf.areas.last.area, Area.unknown);
    expect(perf.overall!.unit, MeasureUnit.points);

    final driver = Driver.fromJson({
      'display_name': 'Driver 7',
      'vehicle': null,
      'areas': ['fuel', 'teleport', 'safety'],
    });
    expect(driver.areas, [Area.fuel, Area.safety]);
  });
}
