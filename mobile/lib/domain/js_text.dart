/// JavaScript text semantics that end up in user-visible or stored strings.
library;

/// `String(number)`: a whole double prints without the trailing `.0`.
String jsNumberText(num value) {
  if (value is int) return '$value';
  if (value.isFinite &&
      value == value.truncateToDouble() &&
      value.abs() < 1e21) {
    return value.toStringAsFixed(0);
  }
  return '$value';
}

/// `Date.prototype.toISOString()`: UTC with exactly three fraction digits.
String jsIsoString(DateTime value) => DateTime.fromMillisecondsSinceEpoch(
  value.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

// CLDR root order for the ASCII and dash characters that appear in tracker
// names and generated titles. Everything here sorts before digits.
const String _punctuation = '_-–—,;:!?.\'"()[]{}@*/\\&#%`^+<=>|~\$';
const Map<String, String> _baseLetters = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y',
};

int _primaryWeight(String char) {
  if (char.trim().isEmpty) return 1;
  final punctuation = _punctuation.indexOf(char);
  if (punctuation >= 0) return 10 + punctuation;
  final lower = char.toLowerCase();
  final base = _baseLetters[lower] ?? lower;
  return 1000 + base.runes.first;
}

/// `a.localeCompare(b)` for the default (root) collation: letters first, then
/// accents, then lower case before upper case.
int jsLocaleCompare(String a, String b) {
  final left = [for (final rune in a.runes) String.fromCharCode(rune)];
  final right = [for (final rune in b.runes) String.fromCharCode(rune)];
  final shared = left.length < right.length ? left.length : right.length;
  for (var i = 0; i < shared; i++) {
    final order = _primaryWeight(left[i]).compareTo(_primaryWeight(right[i]));
    if (order != 0) return order;
  }
  if (left.length != right.length) return left.length.compareTo(right.length);
  bool accented(String char) => _baseLetters.containsKey(char.toLowerCase());
  for (var i = 0; i < shared; i++) {
    final x = accented(left[i]), y = accented(right[i]);
    if (x != y) return x ? 1 : -1;
    if (x) {
      final order = left[i].toLowerCase().compareTo(right[i].toLowerCase());
      if (order != 0) return order;
    }
  }
  bool upper(String char) => char != char.toLowerCase();
  for (var i = 0; i < shared; i++) {
    final x = upper(left[i]), y = upper(right[i]);
    if (x != y) return x ? 1 : -1;
  }
  return 0;
}
