import 'package:driver_scorecard/features/dashboard/data/dashboard_repository.dart';
import 'package:driver_scorecard/features/dashboard/data/models.dart';
import 'package:driver_scorecard/features/records/data/record_item.dart';

/// Shared sample data for widget tests and screenshots. Names, vehicles and
/// values are made up, like the API's own anonymised data.

Measure sampleMeasure(
  String label,
  num? value,
  num? target, {
  String unit = 'percent',
  String direction = 'higher_is_better',
  String? band,
  String? notice,
}) => Measure.fromJson({
  'key': label,
  'label': label,
  'value': value,
  'unit': unit,
  'target': target,
  'direction': direction,
  'band': band == null ? null : {'level': band, 'label': band},
  'bands': [
    {'level': 'Excellent', 'from': 0.9},
    {'level': 'Fair', 'from': 0.7},
    {'level': 'Poor'},
  ],
  'notice': notice,
});

final sampleSnapshot = DashboardSnapshot(
  driver: const Driver(
    displayName: 'Driver Seven',
    vehicle: 'UBQ 413S',
    vehicleClass: 'Heavy truck',
    contract: 'Permanent',
    period: Period(from: '2026-01-01', to: '2026-03-31'),
    areas: [Area.deliveries, Area.fuel, Area.safety, Area.attendance],
  ),
  performance: Performance(
    period: const Period(from: '2026-01-01', to: '2026-03-31'),
    overall: sampleMeasure('Overall score', 0.82, 0.85, band: 'Fair'),
    areas: [
      AreaPerformance(
        area: Area.deliveries,
        measures: [
          sampleMeasure('On-time deliveries', 0.93, 0.9, band: 'Excellent'),
          sampleMeasure('Proof of delivery uploaded', 0.71, 0.95, band: 'Poor'),
        ],
      ),
      AreaPerformance(
        area: Area.fuel,
        measures: [
          sampleMeasure(
            'Fuel efficiency',
            3.4,
            3.8,
            unit: 'km_per_litre',
            notice: 'Banding not set for this vehicle class.',
          ),
        ],
      ),
      AreaPerformance(
        area: Area.safety,
        measures: [
          sampleMeasure(
            'Penalty points',
            4,
            6,
            unit: 'points',
            direction: 'lower_is_better',
          ),
        ],
      ),
      AreaPerformance(
        area: Area.attendance,
        measures: [
          sampleMeasure('Average clock-in', 7.75, 7.5, unit: 'hour_of_day'),
          sampleMeasure(
            'Days worked',
            52,
            null,
            unit: 'days',
            notice: 'No target set.',
          ),
        ],
      ),
    ],
  ),
  dataAsOf: DateTime.utc(2026, 12, 10, 11, 29),
  syncedAt: DateTime.now().subtract(const Duration(minutes: 5)),
);

/// The same data with a long name, to stress the layout.
final longNameSnapshot = DashboardSnapshot(
  driver: Driver(
    displayName: 'Driver Seven With A Rather Long Name',
    vehicle: sampleSnapshot.driver.vehicle,
    vehicleClass: sampleSnapshot.driver.vehicleClass,
    contract: sampleSnapshot.driver.contract,
    period: sampleSnapshot.driver.period,
    areas: sampleSnapshot.driver.areas,
  ),
  performance: sampleSnapshot.performance,
  dataAsOf: sampleSnapshot.dataAsOf,
  syncedAt: sampleSnapshot.syncedAt,
);

const sampleDeliveries = [
  RecordItem(
    id: '1',
    title: 'Client C',
    when: '31 Mar 2026, 09:30',
    value: 'Score 1',
    status: RecordStatus(RecordTone.good, 'On time'),
    details: [
      RecordDetail('Facility', 'Facility 12'),
      RecordDetail('Due', '31 Mar 2026'),
      RecordDetail('Proof of delivery', 'Yes'),
      RecordDetail('Last mile', 'No'),
    ],
  ),
  RecordItem(
    id: '2',
    title: 'Client A',
    when: '30 Mar 2026, 15:10',
    value: 'Score 0.5',
    status: RecordStatus(RecordTone.middle, 'Acceptable'),
    details: [RecordDetail('Proof of delivery', 'Yes')],
  ),
  RecordItem(
    id: '3',
    title: 'Facility 4',
    when: '29 Mar 2026, 18:45',
    value: 'Score 0',
    status: RecordStatus(RecordTone.poor, 'Late'),
    details: [RecordDetail('Proof of delivery', 'No')],
  ),
  RecordItem(
    id: '4',
    title: 'Client C',
    when: '28 Mar 2026, 08:05',
    value: 'Score 1',
    status: RecordStatus(RecordTone.good, 'On time'),
    details: [RecordDetail('Proof of delivery', 'Yes')],
  ),
  RecordItem(
    id: '5',
    title: 'Client B',
    when: '27 Mar 2026, 11:20',
    value: 'Score 1',
    status: RecordStatus(RecordTone.good, 'On time'),
    details: [RecordDetail('Proof of delivery', 'Yes')],
  ),
  RecordItem(
    id: '6',
    title: 'Facility 9',
    when: '26 Mar 2026, 13:00',
    value: 'Score 0.5',
    status: RecordStatus(RecordTone.middle, 'Acceptable'),
    details: [RecordDetail('Proof of delivery', 'Yes')],
  ),
];
