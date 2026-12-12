import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/records/data/record_item.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records are shown as the API sends them: values only formatted, status
/// only where the API sends one, "—" for nulls, nothing inferred.
void main() {
  String? detail(RecordItem r, String label) =>
      r.details.where((d) => d.label == label).firstOrNull?.value;

  test('delivery: API values as sent, timing as the status', () {
    final r = RecordItem.fromJson(Area.deliveries, {
      'id': 'd1',
      'client': 'Client C',
      'facility': 'Facility 12',
      'delivered_at': '2026-03-14T06:30:00Z',
      'timing': 'late',
      'pod_available': true,
      'last_mile': false,
      'due_day': '2026-03-13',
      'score': 0.5,
    });
    expect(r.title, 'Client C');
    expect(r.when, '14 Mar 2026, 09:30'); // UTC+3, as the API documents
    expect(r.status, const RecordStatus(RecordTone.poor, 'Late'));
    expect(detail(r, 'Facility'), 'Facility 12');
    expect(detail(r, 'Due day'), '13 Mar 2026');
    expect(detail(r, 'Proof of delivery'), 'Yes');
    expect(detail(r, 'Last mile'), 'No');
    expect(detail(r, 'Score'), '0.5');
  });

  test('an unknown timing value is shown, not dropped or guessed', () {
    final r = RecordItem.fromJson(Area.deliveries, {'timing': 'very_early'});
    expect(r.status, const RecordStatus(RecordTone.neutral, 'Very early'));
  });

  test('completion: every flag shown, no status made up from them', () {
    final r = RecordItem.fromJson(Area.completion, {
      'id': 'c1',
      'client': null,
      'cancelled': true,
      'delivered': false,
      'closed': false,
      'last_mile': true,
      'facilities_loaded': 4,
      'facilities_delivered': 3,
    });
    expect(r.status, isNull);
    expect(r.title, RecordItem.missing);
    expect(r.value, '3 / 4 facilities');
    expect(detail(r, 'Cancelled'), 'Yes');
    expect(detail(r, 'Delivered'), 'No');
    expect(detail(r, 'Closed'), 'No');
  });

  test('fuel: the API status word, coloured by the API severity', () {
    Map<String, dynamic> fuel(String sev) => {
      'id': 'f',
      'kind': 'exception',
      'check': 'Odometer mismatch',
      'severity': sev,
      'status': 'open',
      'litres_dropped': 12.5,
      'reading_valid': null,
    };
    final red = RecordItem.fromJson(Area.fuel, fuel('red'));
    expect(red.status, const RecordStatus(RecordTone.poor, 'Open'));
    expect(red.title, 'Odometer mismatch');
    expect(red.value, '12.5 L');
    expect(detail(red, 'Severity'), 'Red');
    expect(detail(red, 'Reading valid'), RecordItem.missing);
    expect(
      RecordItem.fromJson(Area.fuel, fuel('amber')).status?.tone,
      RecordTone.middle,
    );
  });

  test('safety: status words exactly as the API sends them', () {
    final v = RecordItem.fromJson(Area.safety, {
      'id': 's1',
      'kind': 'violation',
      'type': 'Overspeed',
      'day': '2026-02-01',
      'time': '14:05',
      'max_speed_kmh': 92,
      'penalty_points': 3,
      'action_status': 'pending',
    });
    expect(v.title, 'Overspeed');
    expect(v.when, '1 Feb 2026, 14:05');
    expect(v.value, '92 km/h');
    expect(v.status?.label, 'Pending');
    expect(detail(v, 'Penalty points'), '3');

    final i = RecordItem.fromJson(Area.safety, {
      'id': 's2',
      'kind': 'incident',
      'incident_status': 'under_investigation',
      'incident_severity': 'moderate',
    });
    expect(i.title, 'Incident');
    expect(i.status?.label, 'Under investigation');
    expect(detail(i, 'Incident severity'), 'Moderate');
  });

  test('attendance: a missing clock-out is shown as missing, not flagged', () {
    final r = RecordItem.fromJson(Area.attendance, {
      'id': 'a1',
      'day': '2026-01-05',
      'clock_in': '07:58',
      'clock_out': null,
      'hours': null,
    });
    expect(r.title, '5 Jan 2026');
    expect(r.when, '07:58 – —');
    expect(r.status, isNull);
    expect(detail(r, 'Clock out'), RecordItem.missing);
  });

  test('driving: clocked_in is a detail, not a verdict', () {
    final d = RecordItem.fromJson(Area.driving, {
      'id': 'y',
      'day': '2026-01-05',
      'km': 182.4,
      'hours': 7.5,
      'trips': 3,
      'clocked_in': false,
    });
    expect(d.value, '182.4 km');
    expect(d.status, isNull);
    expect(detail(d, 'Clocked in'), 'No');
    expect(detail(d, 'Hours'), '7.5 h');
  });

  test('allowance: qualifies is the API verdict; units formatted', () {
    final a = RecordItem.fromJson(Area.allowance, {
      'id': 'x',
      'day': '2026-01-05',
      'vehicle': 'UBQ 413S',
      'vehicle_class': 'Truck',
      'km': 210,
      'distance_needed_km': 150,
      'qualifies': true,
      'earned_ugx': 12500,
    });
    expect(a.value, 'UGX 12,500');
    expect(a.status?.label, 'Qualifies');
    expect(detail(a, 'Vehicle'), 'UBQ 413S');
    expect(detail(a, 'Distance needed'), '150 km');
  });

  test('every area survives an empty or odd record', () {
    for (final area in Area.values) {
      final r = RecordItem.fromJson(area, {
        'id': 7,
        'day': 42,
        'km': 'far',
        'timing': 'teleported',
      });
      expect(r.id, '7');
      expect(r.title, isNotEmpty);
    }
  });
}
