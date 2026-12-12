import 'package:intl/intl.dart';

import '../../features/dashboard/data/models.dart';

/// Turns an API value and unit into text a driver can read at a glance.
class MeasureFormat {
  const MeasureFormat._();

  static const missing = '—';

  static final _int = NumberFormat.decimalPattern('en');
  static final _oneDp = NumberFormat('#,##0.0', 'en');

  static String value(num? value, MeasureUnit unit) {
    if (value == null) return missing;
    switch (unit) {
      case MeasureUnit.percent:
        // Percentages are fractions: 0.86 is 86%.
        final pct = value * 100;
        return pct == pct.roundToDouble()
            ? '${pct.round()}%'
            : '${_oneDp.format(pct)}%';
      case MeasureUnit.count:
        return _int.format(value.round());
      case MeasureUnit.km:
        return '${_trim(value)} km';
      case MeasureUnit.kmPerLitre:
        return '${_oneDp.format(value)} km/L';
      case MeasureUnit.kmPerHour:
        return '${_int.format(value.round())} km/h';
      case MeasureUnit.hours:
        return '${_trim(value)} h';
      case MeasureUnit.hourOfDay:
        return hourOfDay(value);
      case MeasureUnit.points:
        final n = _trim(value);
        return value == 1 ? '$n pt' : '$n pts';
      case MeasureUnit.ugx:
        return 'UGX ${_int.format(value.round())}';
      case MeasureUnit.days:
        final n = _trim(value);
        return value == 1 ? '$n day' : '$n days';
      case MeasureUnit.unknown:
        return _trim(value);
    }
  }

  /// 7.5 → 07:30. Wraps past midnight.
  static String hourOfDay(num value) {
    final totalMinutes = (value * 60).round() % (24 * 60);
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static String _trim(num value) => value == value.roundToDouble()
      ? _int.format(value.round())
      : _oneDp.format(value);
}
