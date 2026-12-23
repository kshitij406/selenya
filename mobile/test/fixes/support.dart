// Short ways to write a history for the tests in this folder.
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/health_profile.dart';

HealthProfile profileWith([JsonMap patch = const {}]) => mergeHealthProfile(
  // Without an answer to this question every estimate is paused.
  mergeHealthProfile(null, {
    'reproductive': {'contraception': 'none'},
  }, _then),
  patch,
  _then,
);
const _then = '2025-01-01T08:00:00.000Z';

HealthProfile profileFor(String goal, [JsonMap patch = const {}]) =>
    profileWith({
      'goals': [goal],
      'primaryGoal': goal,
      ...patch,
    });

DailyLog day(String date, JsonMap values) =>
    DailyLog({'date': date, ...values});

/// Periods that start on [starts], [days] long, without the days in [skip].
List<DailyLog> periods(
  Iterable<String> starts, {
  int days = 5,
  Set<int> skip = const {},
}) => [
  for (final start in starts)
    for (var i = 0; i < days; i++)
      if (!skip.contains(i)) day(addDays(start, i), {'flow': 'medium'}),
];

/// [count] starts, [length] days apart.
List<String> every(String first, int length, int count) => [
  for (var i = 0; i < count; i++) addDays(first, i * length),
];
