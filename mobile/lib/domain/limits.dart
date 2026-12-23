// What a newly typed number may be. Saved records are never checked: a value
// from before these limits stays until the user changes it.
import 'daily_log.dart';

typedef _Limit = ({num min, num max, String message});

/// Wide enough for every real person, so only slips and wrong units stop here.
const Map<String, _Limit> _limits = {
  // Stored as °C ×100.
  'bbt': (min: 3400, max: 4200, message: 'BBT must be from 34 to 42 °C.'),
  'weightKg': (min: 20, max: 500, message: 'Weight must be from 20 to 500 kg.'),
  'waterMl': (min: 0, max: 20000, message: 'Water can be up to 20000 ml.'),
  'sleepMinutes': (
    min: 0,
    max: 1440,
    message: 'Sleep can be up to 1440 minutes a day.',
  ),
  'steps': (min: 0, max: 200000, message: 'Steps can be up to 200000 a day.'),
  'heightCm': (min: 50, max: 250, message: 'Height must be from 50 to 250 cm.'),
  'cycleLength': (
    min: 15,
    max: 180,
    message: 'A usual cycle must be from 15 to 180 days.',
  ),
  'periodLength': (
    min: 1,
    max: 30,
    message: 'Usual bleeding must be from 1 to 30 days.',
  ),
  'renewalDays': (
    min: 1,
    max: 9999,
    message: 'A renewal interval must be at least 1 day.',
  ),
};

/// What is wrong with a typed [value], or null when it is fine or empty.
String? limitError(String field, num? value) {
  final limit = _limits[field]!;
  return value == null || value >= limit.min && value <= limit.max
      ? null
      : limit.message;
}

/// The same for text from a number field.
String? limitTextError(String field, String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  final value = num.tryParse(trimmed.replaceAll(',', '.'));
  return value == null ? _limits[field]!.message : limitError(field, value);
}

const loggedNumbers = ['bbt', 'weightKg', 'waterMl', 'sleepMinutes', 'steps'];

/// Problems with the numbers that differ between [before] and [after].
Map<String, String> newNumberErrors(DailyLog before, DailyLog after) => {
  for (final field in loggedNumbers)
    if (after.json[field] != before.json[field])
      field: ?limitError(field, after.json[field] as num?),
};
