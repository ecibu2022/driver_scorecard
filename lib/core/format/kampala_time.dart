import 'package:intl/intl.dart';

/// The API's times of day are on Kampala's clock: UTC+3, no daylight saving.
/// Show them that way whatever timezone the phone is set to.
class KampalaTime {
  const KampalaTime._();

  static const offset = Duration(hours: 3);

  /// A wall-clock DateTime in Kampala, for formatting only.
  static DateTime toKampala(DateTime instant) => instant.toUtc().add(offset);

  static String dateTime(DateTime instant) =>
      DateFormat('d MMM y, HH:mm').format(toKampala(instant));

  static String date(DateTime instant) =>
      DateFormat('d MMM y').format(toKampala(instant));

  /// Plain calendar dates from the API (`2026-03-14`) carry no time zone.
  static String calendarDate(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    return parsed == null ? isoDate : DateFormat('d MMM y').format(parsed);
  }
}
