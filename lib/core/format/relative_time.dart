import 'kampala_time.dart';

/// "just now", "5 min ago", "3 h ago", then a date. Only for times this phone
/// recorded itself (its own clock), never for the API's shifted dates.
class RelativeTime {
  const RelativeTime._();

  static String ago(DateTime then, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(then);
    if (diff.isNegative || diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'yesterday';
    return KampalaTime.dateTime(then);
  }
}
