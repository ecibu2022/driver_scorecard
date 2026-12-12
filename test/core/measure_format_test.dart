import 'package:driver_scorecard/core/format/measure_format.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String f(num? v, MeasureUnit u) => MeasureFormat.value(v, u);

  test('percent values are fractions', () {
    expect(f(0.86, MeasureUnit.percent), '86%');
    expect(f(0.875, MeasureUnit.percent), '87.5%');
    expect(f(1, MeasureUnit.percent), '100%');
  });

  test('each unit reads naturally', () {
    expect(f(12500, MeasureUnit.ugx), 'UGX 12,500');
    expect(f(1234.5, MeasureUnit.km), '1,234.5 km');
    expect(f(4.23, MeasureUnit.kmPerLitre), '4.2 km/L');
    expect(f(61.6, MeasureUnit.kmPerHour), '62 km/h');
    expect(f(7.5, MeasureUnit.hours), '7.5 h');
    expect(f(1, MeasureUnit.days), '1 day');
    expect(f(3, MeasureUnit.days), '3 days');
    expect(f(1, MeasureUnit.points), '1 pt');
    expect(f(1500, MeasureUnit.count), '1,500');
  });

  test('hour of day becomes a clock time', () {
    expect(f(7.5, MeasureUnit.hourOfDay), '07:30');
    expect(f(18.25, MeasureUnit.hourOfDay), '18:15');
    expect(f(24.5, MeasureUnit.hourOfDay), '00:30');
  });

  test('missing values show a dash', () {
    expect(f(null, MeasureUnit.percent), MeasureFormat.missing);
  });
}
