// Edits to a day's log before it is saved. Port of the functions inside
// app/src/components/LogSheet.tsx.
import 'daily_log.dart';
import 'taxonomy.dart';

List<String> toggled(List<String>? list, String item) => [
  for (final other in list ?? const <String>[])
    if (other != item) other,
  if (!(list?.contains(item) ?? false)) item,
];

List<String>? _orNull(List<String> list) => list.isEmpty ? null : list;

DailyLog toggleSafetyAnswer(DailyLog draft, String id) {
  final current = draft.safetyCheckIn?.json ?? const <String, Object?>{};
  return draft.copyWith({
    'safetyCheckIn': {...current, id: current[id] != true},
  });
}

/// Selects a value, or clears it when it was already chosen. Fields that an
/// import can fill become the user's own.
DailyLog toggleValue(DailyLog draft, String field, String value) =>
    setValue(draft, field, draft.json[field] == value ? null : value);

DailyLog setValue(DailyLog draft, String field, Object? value) =>
    clearHealthImportProvenance(draft, [field]).copyWith({field: value});

/// Removing a symptom also removes its ratings.
DailyLog toggleSymptom(DailyLog draft, String symptom) {
  final symptoms = toggled(draft.symptoms, symptom);
  final ratings = {...?draft.symptomRatings};
  if (!symptoms.contains(symptom)) ratings.remove(symptom);
  return draft.copyWith({
    'symptoms': _orNull(symptoms),
    'symptomRatings': ratings.isEmpty ? null : ratings,
  });
}

/// [key] is `severity` or `impairment`.
DailyLog rateSymptom(DailyLog draft, String symptom, String key, String value) {
  final ratings = {...?draft.symptomRatings};
  final rating = {...?(ratings[symptom] as Map?)?.cast<String, Object?>()};
  if (rating[key] == value) {
    rating.remove(key);
  } else {
    rating[key] = value;
  }
  if (rating.isEmpty) {
    ratings.remove(symptom);
  } else {
    ratings[symptom] = rating;
  }
  return draft.copyWith({'symptomRatings': ratings.isEmpty ? null : ratings});
}

const _partnered = {
  'protected',
  'unprotected',
  'oral',
  'anal',
  'sensual-touch',
};
const _drive = {'neutral-drive', 'high-drive', 'low-drive'};
const _legacySex = {'protected', 'unprotected', 'high-drive', 'low-drive'};

/// "No sex" and partnered entries exclude each other, and only one drive level
/// can be chosen. The old single-value field follows the list.
DailyLog toggleIntimacy(DailyLog draft, String event) {
  var selected = toggled(draft.intimacyEvents, event);
  if (selected.contains(event)) {
    selected = [
      for (final item in selected)
        if (item == event ||
            !(event == 'no-sex' && _partnered.contains(item)) &&
                !(_partnered.contains(event) && item == 'no-sex') &&
                !(_drive.contains(event) && _drive.contains(item)))
          item,
    ];
  }
  return draft.copyWith({
    'intimacyEvents': selected,
    'sex': selected.where(_legacySex.contains).firstOrNull,
  });
}

/// The chosen ids of a structured tracker. Old logs kept only the labels, in
/// `events`.
List<String> structuredSelection(
  DailyLog draft,
  String field,
  List<TaxonomyOption> options,
) {
  final stored = stringList(draft.json[field]);
  if (stored != null) return stored;
  final events = draft.events ?? const [];
  return [
    for (final option in options)
      if (events.contains(option.label)) option.id,
  ];
}

/// Toggles an id in `digestion`, `activities` or `lifestyle` and keeps the
/// matching labels in `events`.
DailyLog toggleStructured(
  DailyLog draft,
  String field,
  List<TaxonomyOption> options,
  String id,
) {
  var selected = toggled(structuredSelection(draft, field, options), id);
  if (field == 'activities' && selected.contains(id)) {
    selected = id == 'no-exercise'
        ? [id]
        : [
            for (final item in selected)
              if (item != 'no-exercise') item,
          ];
  }
  final labels = {for (final option in options) option.id: option.label};
  return draft.copyWith({
    field: selected,
    'events': _orNull([
      for (final event in draft.events ?? const <String>[])
        if (!labels.containsValue(event)) event,
      for (final id in selected) ?labels[id],
    ]),
  });
}

/// Items whose name matches the search, or all of them when the section does.
List<T> matchingOptions<T>(
  String query,
  String section,
  List<T> options,
  String Function(T option) label,
) {
  if (sectionMatches(query, [section])) return options;
  final wanted = query.trim().toLowerCase();
  return [
    for (final option in options)
      if (label(option).toLowerCase().contains(wanted)) option,
  ];
}

bool sectionMatches(String query, List<String> terms) {
  final wanted = query.trim().toLowerCase();
  return wanted.isEmpty ||
      terms.any((term) => term.toLowerCase().contains(wanted));
}

/// Adds medium flow to a day, or takes its flow away. Returns null when
/// nothing else is left and the day should be deleted.
DailyLog? togglePeriodDay(DailyLog? existing, String date) {
  final log = clearHealthImportProvenance(existing ?? DailyLog.empty(date), [
    'flow',
  ]);
  if (existing?.flow == null) return log.copyWith({'flow': 'medium'});
  final next = log.copyWith({'flow': null});
  // A date of change alone is not an entry.
  return next.json.keys.every(const {'date', 'updatedAt'}.contains)
      ? null
      : next;
}
