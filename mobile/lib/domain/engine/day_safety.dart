// The safety check for one day, worked out in one place for every screen and
// report. The rules themselves are in safety.dart.
import '../daily_log.dart';
import '../health_profile.dart';
import '../pregnancy_end.dart';
import 'cycle.dart';
import 'safety.dart';

/// How long a positive or faint test keeps a pregnancy possible: 42 weeks.
const rememberedTestDays = 294;

/// The last test up to [date] when it was positive or faint and no negative
/// one followed. Bleeding does not end it, because bleeding after a positive
/// test is what the safety questions are for.
ISODate? positiveTestBefore(ISODate date, Iterable<DailyLog> logs) {
  DailyLog? last;
  for (final log in logs) {
    if (!const {'positive', 'faint', 'negative'}.contains(log.pregnancyTest) ||
        log.date.compareTo(date) > 0 ||
        daysBetween(log.date, date) > rememberedTestDays) {
      continue;
    }
    if (last == null || log.date.compareTo(last.date) > 0) last = log;
  }
  return last == null || last.pregnancyTest == 'negative' ? null : last.date;
}

/// none | possible | recent | confirmed, for the safety rules. Recent is the
/// year after a pregnancy, whether or not normal tracking is on again.
String pregnancyStatusOn(
  ISODate date,
  HealthProfile? profile,
  Iterable<DailyLog> logs,
) =>
    profile != null &&
        (profile.primaryGoal == 'pregnancy' ||
            profile.reproductive.pregnancyDating != null)
    ? 'confirmed'
    : _afterPregnancy(date, endedPregnancy(profile), logs);

String _afterPregnancy(
  ISODate date,
  EndedPregnancy? ended,
  Iterable<DailyLog> logs,
) {
  final test = positiveTestBefore(date, logs);
  if (ended == null) return test == null ? 'none' : 'possible';
  final since = daysBetween(ended.date, date);
  // A test from before the end belongs to that pregnancy.
  if (test != null && (since < 0 || test.compareTo(ended.date) > 0)) {
    return 'possible';
  }
  if (since >= 0) return since <= daysAfterPregnancy ? 'recent' : 'none';
  return since >= -rememberedTestDays ? 'confirmed' : 'none';
}

/// How long the bleeding that reaches [date] has lasted, up to that day. Null
/// when there was none on that day or the day before.
int? bleedingLengthOn(ISODate date, Iterable<DailyLog> logs) {
  final days = [
    for (final log in logs)
      if (log.flow != null && log.date.compareTo(date) <= 0) log.date,
  ]..sort();
  if (days.isEmpty || daysBetween(days.last, date) > 1) return null;
  var first = days.last;
  for (final day in days.reversed) {
    if (daysBetween(day, first) > joinedGapDays + 1) break;
    first = day;
  }
  return daysBetween(first, days.last) + 1;
}

/// What the rules say about [date]. [logs] is the whole history. [draft] is
/// that day as it is being edited, and counts instead of the stored one.
SafetyTriageResult safetyOn(
  ISODate date,
  HealthProfile? profile,
  Iterable<DailyLog> logs, {
  DailyLog? draft,
  bool inPregnancy = false,
}) {
  final all = draft == null ? logs : withDraft(logs, draft);
  final status = inPregnancy
      ? 'confirmed'
      : pregnancyStatusOn(date, profile, all);
  final length = bleedingLengthOn(date, all);
  var answers = all.where((log) => log.date == date).firstOrNull?.safetyCheckIn;
  // In a possible pregnancy long bleeding cannot wait for an appointment. After
  // one it is common, and heavy bleeding has its own question.
  if (status != 'none' && status != 'recent' && length != null && length > 7) {
    answers = SafetyCheckIn({
      ...?answers?.json,
      'pregnancyVaginalBleeding': true,
    });
  }
  return evaluateSafetyTriage(
    buildSafetyTriageInput(
      answers,
      pregnancyStatus: status,
      bleedingDurationDays: length,
    ),
  );
}

Iterable<DailyLog> withDraft(Iterable<DailyLog> logs, DailyLog draft) =>
    logs.where((log) => log.date != draft.date).followedBy([draft]);

/// The days from [from] to [to] that asked for care, newest first. Long
/// bleeding without an answer is listed once, on its last day.
List<(ISODate, SafetyTriageResult)> flaggedDays(
  ISODate from,
  ISODate to,
  HealthProfile? profile,
  List<DailyLog> logs,
) {
  final days = <(ISODate, SafetyTriageResult)>[];
  final flow = {
    for (final log in logs)
      if (log.flow != null && log.date.compareTo(to) <= 0) log.date,
  };
  bool endsBleeding(ISODate date) =>
      flow.contains(date) &&
      [for (var i = 1; i <= joinedGapDays + 1; i++) addDays(date, i)]
          .every((next) => !flow.contains(next));
  for (final log in logs) {
    if (log.date.compareTo(from) < 0 || log.date.compareTo(to) > 0) continue;
    if (log.safetyCheckIn == null && !endsBleeding(log.date)) continue;
    if (safetyOn(log.date, profile, logs) case final result
        when result.urgency != SafetyUrgency.none) {
      days.add((log.date, result));
    }
  }
  return days..sort((a, b) => b.$1.compareTo(a.$1));
}

/// The most urgent of [days], the newest first among equals.
SafetyTriageResult? mostUrgent(List<(ISODate, SafetyTriageResult)> days) {
  SafetyTriageResult? highest;
  for (final (_, result) in days) {
    if (highest == null || result.urgency.index > highest.urgency.index) {
      highest = result;
    }
  }
  return highest;
}
