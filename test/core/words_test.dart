import 'package:driver_scorecard/core/format/words.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/records/data/record_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('API codes read as words', () {
    expect(apiWords('tank_balance'), 'Tank balance');
    expect(apiWords('truck_small'), 'Truck small');
    expect(apiWords('Already fine'), 'Already fine');
    expect(apiWords('  '), isNull);
    expect(apiWords(null), isNull);
    expect(apiWords(3), isNull);
  });

  test('fuel and safety record titles are readable', () {
    final fuel = RecordItem.fromJson(Area.fuel, {
      'id': 1,
      'check': 'telemetry_gap',
    });
    expect(fuel.title, 'Telemetry gap');
    final safety = RecordItem.fromJson(Area.safety, {
      'id': 2,
      'type': 'harsh_braking',
    });
    expect(safety.title, 'Harsh braking');
  });
}
