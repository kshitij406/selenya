// The safety check for one day, worked out in one place for every screen and
// report. The rules themselves are in safety.dart.
import '../daily_log.dart';
import '../health_profile.dart';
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

/// none | possible | confirmed, for the safety rules.
String pregnancyStatusOn(
  ISODate date,
  HealthProfile? profile,
  Iterable<DailyLog> logs,
) =>
    profile != null &&
        (profile.primaryGoal == 'pregnancy' ||
            profile.reproductive.pregnancyDating != null)
    ? 'confirmed'
    : positiveTestBefore(date, logs) != null
    ? 'possible'
    : 'none';

/// What the rules say about [date]. [logs] is the whole history. [draft] is
/// that day as it is being edited, and counts instead of the stored one.
SafetyTriageResult safetyOn(
  ISODate date,
  HealthProfile? profile,
  Iterable<DailyLog> logs, {
  DailyLog? draft,
}) {
  final all = draft == null ? logs : withDraft(logs, draft);
  return evaluateSafetyTriage(
    buildSafetyTriageInput(
      all.where((log) => log.date == date).firstOrNull?.safetyCheckIn,
      pregnancyStatus: pregnancyStatusOn(date, profile, all),
    ),
  );
}

Iterable<DailyLog> withDraft(Iterable<DailyLog> logs, DailyLog draft) =>
    logs.where((log) => log.date != draft.date).followedBy([draft]);

/// The days from [from] to [to] whose answers asked for care, newest first.
List<(ISODate, SafetyTriageResult)> flaggedDays(
  ISODate from,
  ISODate to,
  HealthProfile? profile,
  List<DailyLog> logs,
) => [
  for (final log in logs)
    if (log.safetyCheckIn != null &&
        log.date.compareTo(from) >= 0 &&
        log.date.compareTo(to) <= 0)
      if (safetyOn(log.date, profile, logs) case final result
          when result.urgency != SafetyUrgency.none)
        (log.date, result),
]..sort((a, b) => b.$1.compareTo(a.$1));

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
