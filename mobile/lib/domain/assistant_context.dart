// Consent boundary for the AI assistant. Port of the pure part of
// app/src/lib/assistantContext.ts.
import 'dart:convert';

import 'package:collection/collection.dart';

import 'daily_log.dart';
import 'engine/cycle.dart';
import 'taxonomy.dart';
import 'js_math.dart';

class AssistantConsent {
  const AssistantConsent({
    this.cycle = false,
    this.symptoms = false,
    this.fertility = false,
    this.notes = false,
  });
  AssistantConsent.fromJson(Map<Object?, Object?> json)
    : cycle = json['cycle'] == true,
      symptoms = json['symptoms'] == true,
      fertility = json['fertility'] == true,
      notes = json['notes'] == true;

  static const none = AssistantConsent();

  final bool cycle;
  final bool symptoms;
  final bool fertility;
  final bool notes;

  bool get any => cycle || symptoms || fertility || notes;

  Map<String, bool> toJson() => {
    'cycle': cycle,
    'symptoms': symptoms,
    'fertility': fertility,
    'notes': notes,
  };
}

/// Malformed stored consent is no consent.
AssistantConsent parseAssistantConsent(String? value) {
  if (value == null || value.isEmpty) return AssistantConsent.none;
  try {
    final decoded = jsonDecode(value);
    return decoded is Map
        ? AssistantConsent.fromJson(decoded)
        : AssistantConsent.none;
  } on FormatException {
    return AssistantConsent.none;
  }
}

class AssistantContextSource {
  const AssistantContextSource({
    required this.logs,
    required this.periodStarts,
    required this.goal,
    required this.today,
    required this.prediction,
    this.pregnancyLMP,
  });
  final List<DailyLog> logs;
  final List<ISODate> periodStarts;
  final String goal;
  final ISODate today;
  final ISODate? pregnancyLMP;

  /// The forecast the app itself shows. What it hides is not in here.
  final Prediction prediction;
}

/// The most recent [limit] matching days, oldest first, with null fields
/// dropped so an unanswered field is absent rather than empty.
List<JsonMap> _recent(
  List<DailyLog> logs,
  int limit,
  bool Function(DailyLog) include,
  JsonMap Function(DailyLog) pick,
) {
  final matching = logs.where(include).toList();
  mergeSort(matching, compare: (a, b) => a.date.compareTo(b.date));
  return [
    for (final log in takeLast(matching, limit))
      pick(log)..removeWhere((_, value) => value == null),
  ];
}

/// Every field is guarded by its explicit toggle. A new tracker field must be
/// added to a named consent category before it can be shared.
///
/// Differs on purpose: the original sent the old `sex` field, which can hold a
/// level of sex drive and misses later choices.
JsonMap buildApprovedAssistantContext(
  AssistantContextSource source,
  AssistantConsent consent,
) {
  if (!consent.any) return {};
  final prediction = source.prediction;
  final logs = source.logs;
  bool any(List<String>? values) => values != null && values.isNotEmpty;

  return {
    'asOf': source.today,
    'sharedCategories': [
      for (final entry in consent.toJson().entries)
        if (entry.value) entry.key,
    ],
    if (consent.cycle)
      'cycle': {
        'trackingMode': source.goal,
        'recentPeriodStarts': takeLast(source.periodStarts, 8),
        'prediction': {
          'cycleDay': prediction.cycleDay,
          'averageCycleLength': prediction.averageCycleLength == 0
              ? null
              : prediction.averageCycleLength,
          'nextPeriodStart': prediction.nextPeriodStart,
          'uncertaintyDays': prediction.uncertaintyDays,
          'method': prediction.source.id,
        },
      },
    if (consent.symptoms)
      'symptoms': _recent(
        logs,
        30,
        (log) =>
            any(log.symptoms) ||
            any(log.moods) ||
            _events(log, _careEvents) != null,
        (log) => {
          'date': log.date,
          'symptoms': log.symptoms,
          'moods': log.moods,
          'events': _events(log, _careEvents),
        },
      ),
    if (consent.fertility)
      'fertilityAndPregnancy': {
        'trackingMode': source.goal,
        if (source.goal == 'pregnancy' && source.pregnancyLMP != null)
          'pregnancyLMP': source.pregnancyLMP,
        'prediction': {
          'ovulationDate': prediction.ovulationDate,
          'fertileWindow': prediction.fertileWindow?.toJson(),
        },
        'recentObservations': _recent(
          logs,
          30,
          (log) =>
              log.bbt != null ||
              log.opk != null ||
              log.discharge != null ||
              _events(log, _contraceptionEvents) != null ||
              _sex(log).isNotEmpty,
          (log) => {
            'date': log.date,
            'bbtCelsius': log.bbt == null ? null : log.bbt! / 100,
            'ovulationTest': log.opk,
            'discharge': log.discharge,
            'intimacy': _sex(log).isEmpty ? null : _sex(log),
            'contraception': _events(log, _contraceptionEvents),
          },
        ),
      },
    if (consent.notes)
      'notes': _recent(
        logs,
        12,
        (log) => log.notes?.trim().isNotEmpty ?? false,
        (log) {
          final text = log.notes!.trim();
          return {
            'date': log.date,
            'text': text.length > 400 ? text.substring(0, 400) : text,
          };
        },
      ),
  };
}

/// What the tick for symptoms says it sends besides them. Appointments and the
/// prenatal vitamin are in no category, so they are never sent.
final _careEvents = {..._itemsOf('sleep'), ..._itemsOf('care')}
  ..removeAll(const {'Medical appointment', 'Prenatal vitamin'});
final _contraceptionEvents = _itemsOf('contraception');

Set<String> _itemsOf(String group) =>
    trackerGroups.firstWhere((item) => item.id == group).items.toSet();

List<String>? _events(DailyLog log, Set<String> allowed) {
  final events = [...?log.events?.where(allowed.contains)];
  return events.isEmpty ? null : events;
}

/// Only what says something about fertility. Never drive or other choices.
List<String> _sex(DailyLog log) => [
  for (final event in intimacyEventsOf(log))
    if (event == 'protected' || event == 'unprotected') event,
];
