import 'package:equatable/equatable.dart';

import '../../../core/format/kampala_time.dart';
import '../../../core/format/measure_format.dart';
import '../../../core/format/words.dart';
import '../../dashboard/data/models.dart';

enum RecordTone { good, middle, poor, neutral }

class RecordStatus extends Equatable {
  const RecordStatus(this.tone, this.label);

  final RecordTone tone;
  final String label;

  @override
  List<Object?> get props => [tone, label];
}

class RecordDetail extends Equatable {
  const RecordDetail(this.label, this.value);

  final String label;
  final String value;

  @override
  List<Object?> get props => [label, value];
}

/// One record from `/me/{area}/records`, in a shape every area can share.
///
/// Shown as the API sends it: every value is the API's own, only formatted
/// (dates, units, `snake_case` words). A status chip appears only where the
/// API sends a status value, in the API's word. Nothing is inferred, and a
/// null shows as "—".
class RecordItem extends Equatable {
  const RecordItem({
    required this.id,
    required this.title,
    this.when,
    this.value,
    this.status,
    this.details = const [],
  });

  static const missing = '—';

  final String id;
  final String title;

  /// When it happened, ready to show.
  final String? when;

  /// The headline number (km, litres, UGX…), ready to show.
  final String? value;
  final RecordStatus? status;
  final List<RecordDetail> details;

  static RecordItem fromJson(Area area, Map<String, dynamic> j) {
    final id = '${j['id'] ?? ''}';
    return switch (area) {
      Area.deliveries => _delivery(id, j),
      Area.completion => _completion(id, j),
      Area.fuel => _fuel(id, j),
      Area.safety => _safety(id, j),
      Area.driving => _driving(id, j),
      Area.attendance => _attendance(id, j),
      Area.allowance => _allowance(id, j),
      Area.unknown => RecordItem(id: id, title: missing),
    };
  }

  static RecordItem _delivery(String id, Map<String, dynamic> j) => RecordItem(
    id: id,
    title: _str(j['client']) ?? missing,
    when: _instant(j['delivered_at']),
    value: j['score'] is num ? 'Score ${_num(j['score'])}' : null,
    // The API's timing scale: on time, acceptable, late.
    status: switch (j['timing']) {
      'on_time' => const RecordStatus(RecordTone.good, 'On time'),
      'acceptable' => const RecordStatus(RecordTone.middle, 'Acceptable'),
      'late' => const RecordStatus(RecordTone.poor, 'Late'),
      final String other => RecordStatus(
        RecordTone.neutral,
        _words(other) ?? other,
      ),
      _ => null,
    },
    details: [
      RecordDetail('Facility', _str(j['facility']) ?? missing),
      RecordDetail('Due day', _day(j['due_day']) ?? missing),
      RecordDetail('Proof of delivery', _yesNo(j['pod_available'])),
      RecordDetail('Last mile', _yesNo(j['last_mile'])),
      RecordDetail('Score', j['score'] is num ? _num(j['score']) : missing),
    ],
  );

  static RecordItem _completion(String id, Map<String, dynamic> j) {
    final loaded = j['facilities_loaded'];
    final delivered = j['facilities_delivered'];
    return RecordItem(
      id: id,
      title: _str(j['client']) ?? missing,
      when: _instant(j['started_at']),
      value: delivered is num && loaded is num
          ? '$delivered / $loaded facilities'
          : null,
      details: [
        RecordDetail('Delivered', _yesNo(j['delivered'])),
        RecordDetail('Cancelled', _yesNo(j['cancelled'])),
        RecordDetail('Closed', _yesNo(j['closed'])),
        RecordDetail('Last mile', _yesNo(j['last_mile'])),
        RecordDetail('Facilities loaded', loaded is num ? '$loaded' : missing),
        RecordDetail(
          'Facilities delivered',
          delivered is num ? '$delivered' : missing,
        ),
      ],
    );
  }

  static RecordItem _fuel(String id, Map<String, dynamic> j) {
    final litres = j['litres_dropped'];
    final severity = j['severity'];
    return RecordItem(
      id: id,
      title: _words(j['check']) ?? _words(j['kind']) ?? missing,
      when: _day(j['day']),
      value: litres is num ? '${_num(litres)} L' : null,
      // The API's own status word, coloured by the API's own severity.
      status: j['status'] is String
          ? RecordStatus(switch (severity) {
              'red' => RecordTone.poor,
              'amber' => RecordTone.middle,
              _ => RecordTone.neutral,
            }, _words(j['status'])!)
          : null,
      details: [
        RecordDetail('Kind', _words(j['kind']) ?? missing),
        RecordDetail('Check', _words(j['check']) ?? missing),
        RecordDetail('Severity', _words(severity) ?? missing),
        RecordDetail(
          'Litres dropped',
          litres is num ? '${_num(litres)} L' : missing,
        ),
        RecordDetail('Reading valid', _yesNo(j['reading_valid'])),
      ],
    );
  }

  static RecordItem _safety(String id, Map<String, dynamic> j) {
    final incident = j['kind'] == 'incident';
    final speed = j['max_speed_kmh'];
    final points = j['penalty_points'];
    final status = incident ? j['incident_status'] : j['action_status'];
    return RecordItem(
      id: id,
      title: _words(j['type']) ?? _words(j['kind']) ?? missing,
      when: [
        _day(j['day']),
        _str(j['time']),
      ].whereType<String>().join(', ').nullIfEmpty,
      value: speed is num ? '${_num(speed)} km/h' : null,
      status: status is String
          ? RecordStatus(RecordTone.neutral, _words(status)!)
          : null,
      details: [
        RecordDetail('Kind', _words(j['kind']) ?? missing),
        RecordDetail(
          'Max speed',
          speed is num ? '${_num(speed)} km/h' : missing,
        ),
        RecordDetail('Penalty points', points is num ? '$points' : missing),
        RecordDetail('Action taken', _words(j['action_taken']) ?? missing),
        RecordDetail('Action status', _words(j['action_status']) ?? missing),
        RecordDetail(
          'Incident status',
          _words(j['incident_status']) ?? missing,
        ),
        RecordDetail(
          'Incident severity',
          _words(j['incident_severity']) ?? missing,
        ),
      ],
    );
  }

  static RecordItem _driving(String id, Map<String, dynamic> j) {
    final km = j['km'], hours = j['hours'], trips = j['trips'];
    return RecordItem(
      id: id,
      title: _day(j['day']) ?? missing,
      value: km is num ? MeasureFormat.value(km, MeasureUnit.km) : null,
      details: [
        RecordDetail(
          'Distance',
          km is num ? MeasureFormat.value(km, MeasureUnit.km) : missing,
        ),
        RecordDetail(
          'Hours',
          hours is num
              ? MeasureFormat.value(hours, MeasureUnit.hours)
              : missing,
        ),
        RecordDetail('Trips', trips is num ? '$trips' : missing),
        RecordDetail('Clocked in', _yesNo(j['clocked_in'])),
      ],
    );
  }

  static RecordItem _attendance(String id, Map<String, dynamic> j) {
    final clockIn = _str(j['clock_in']);
    final clockOut = _str(j['clock_out']);
    final hours = j['hours'];
    return RecordItem(
      id: id,
      title: _day(j['day']) ?? missing,
      when: '${clockIn ?? missing} – ${clockOut ?? missing}',
      value: hours is num
          ? MeasureFormat.value(hours, MeasureUnit.hours)
          : null,
      details: [
        RecordDetail('Clock in', clockIn ?? missing),
        RecordDetail('Clock out', clockOut ?? missing),
        RecordDetail(
          'Hours',
          hours is num
              ? MeasureFormat.value(hours, MeasureUnit.hours)
              : missing,
        ),
      ],
    );
  }

  static RecordItem _allowance(String id, Map<String, dynamic> j) {
    final earned = j['earned_ugx'];
    final km = j['km'], needed = j['distance_needed_km'];
    return RecordItem(
      id: id,
      title: _day(j['day']) ?? missing,
      value: earned is num
          ? MeasureFormat.value(earned, MeasureUnit.ugx)
          : null,
      // `qualifies` is the API's own verdict.
      status: switch (j['qualifies']) {
        true => const RecordStatus(RecordTone.good, 'Qualifies'),
        false => const RecordStatus(RecordTone.poor, 'Does not qualify'),
        _ => null,
      },
      details: [
        RecordDetail('Vehicle', _str(j['vehicle']) ?? missing),
        RecordDetail('Vehicle class', _words(j['vehicle_class']) ?? missing),
        RecordDetail(
          'Distance',
          km is num ? MeasureFormat.value(km, MeasureUnit.km) : missing,
        ),
        RecordDetail(
          'Distance needed',
          needed is num ? MeasureFormat.value(needed, MeasureUnit.km) : missing,
        ),
        RecordDetail(
          'Earned',
          earned is num
              ? MeasureFormat.value(earned, MeasureUnit.ugx)
              : missing,
        ),
      ],
    );
  }

  static String? _str(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;

  static String _num(num v) => MeasureFormat.value(v, MeasureUnit.unknown);

  static String _yesNo(Object? v) => switch (v) {
    true => 'Yes',
    false => 'No',
    _ => missing,
  };

  static String? _day(Object? v) =>
      v is String ? KampalaTime.calendarDate(v) : null;

  static String? _instant(Object? v) {
    final parsed = v is String ? DateTime.tryParse(v) : null;
    return parsed == null ? null : KampalaTime.dateTime(parsed);
  }

  /// `under_investigation` → "Under investigation": formatting only.
  static String? _words(Object? v) => apiWords(v);

  @override
  List<Object?> get props => [id, title, when, value, status, details];
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
