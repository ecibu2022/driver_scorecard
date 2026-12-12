/// An API code made readable: `under_investigation` → "Under investigation".
///
/// Formatting only: the words are the API's own. Null or blank stays null.
String? apiWords(Object? v) {
  if (v is! String) return null;
  final s = v.trim();
  if (s.isEmpty) return null;
  final words = s.replaceAll('_', ' ');
  return words[0].toUpperCase() + words.substring(1);
}
