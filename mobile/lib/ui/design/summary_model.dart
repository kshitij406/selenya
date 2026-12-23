// What the Summary screen shows, worked out from the logs by the app's own
// prediction and pattern rules. No widgets and no storage in here.
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/day_safety.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/stats.dart';
import '../../domain/health_profile.dart';
import '../screens/today_model.dart';
import 'petal.dart';
import 'tokens.dart' show Tone;

/// How full a petal is for each stored flow. Clots has no amount of its own
/// and counts as heavy, as in the app's statistics.
const flowLevels = {'light': 0.42, 'medium': 0.68, 'heavy': 1.0, 'clots': 1.0};

/// The most days the ring can show clearly.
const _ringLimit = 60;

/// The answer in the middle of the ring.
typedef RingAnswer = ({String top, String value, String unit, DayNote note});

/// The last line of the answer.
enum DayNote {
  none(''),
  estimate('Estimate'),
  logged('Logged'),
  fertile('May be fertile'),
  symptoms('Symptoms logged');

  const DayNote(this.text);
  final String text;
}

/// The honest range beside the six drawn days.
String fertileRangeText(DateWindow range, String Function(ISODate) short) =>
    'These are the most likely days. Ovulation can move, so fertile days may '
    'fall anywhere from ${short(range.start)} to ${short(range.end)}.';

/// A pattern the insight rules support, with how often it was logged on each
/// day of the cycle.
typedef Highlight = ({PatternInsight pattern, List<int> perDay});

/// How the user said that a pregnancy ended. Only [loss] may be called a loss.
enum PregnancyEnd { loss, ended, notSaid }

class SummaryModel {
  SummaryModel._(
    this.today,
    this.model,
    this._logs,
    this._profile,
    this.cycleStart,
    this.starts,
    this.ended,
  );

  factory SummaryModel({
    required ISODate today,
    required List<DailyLog> logs,
    required HealthProfile profile,
    Map<String, String> settings = const {},
    List<ContraceptionRegimen> regimens = const [],
    PregnancyEnd? ended,
  }) {
    final model = TodayModel(
      date: today,
      logs: logs,
      profile: profile,
      settings: settings,
      regimens: regimens,
    );
    final starts = model.forecast.periodStarts;
    // Nothing is counted during or after a pregnancy, or across a long gap.
    final counts =
        ended == null &&
        model.goal != 'pregnancy' &&
        !model.paused &&
        !model.diagnostics.stale;
    return SummaryModel._(
      today,
      model,
      {for (final log in logs) log.date: log},
      profile,
      counts ? starts.lastOrNull : null,
      starts,
      ended,
    );
  }

  final ISODate today;
  final TodayModel model;
  final Map<ISODate, DailyLog> _logs;
  final HealthProfile _profile;

  /// The days in the last 90 that asked for care.
  late final flagged = flaggedDays(
    addDays(today, -89),
    today,
    _profile,
    _logs.values.toList(),
  );

  /// Every period start up to today, the oldest first.
  final List<ISODate> starts;

  /// Set from the end of a pregnancy until normal tracking is turned back on.
  /// Nothing is counted or estimated then.
  final PregnancyEnd? ended;

  bool get plain => ended != null;

  /// Completed cycles, the oldest first.
  late final List<CompletedCycle> cycles = comparableCycles(starts);

  /// The first day with anything logged.
  late final ISODate? firstLogged = _logs.keys.isEmpty
      ? null
      : _logs.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b);

  /// First day of the current cycle. Null without one, or when tracking has
  /// paused for so long that a day count would mean nothing.
  final ISODate? cycleStart;

  /// Today as an index into [days].
  int get todayIndex =>
      cycleStart == null ? 0 : daysBetween(cycleStart!, today);

  /// When the next period may start, or null without an estimate. It uses the
  /// margin that the app widens for irregular cycles, PCOS and perimenopause.
  DateWindow? get periodWindow {
    final next = model.prediction.nextPeriodStart;
    if (cycleStart == null || next == null) return null;
    final margin = model.prediction.uncertaintyDays;
    return DateWindow(
      start: addDays(next, -margin),
      end: addDays(next, margin),
    );
  }

  DateWindow? get fertileWindow =>
      cycleStart == null ? null : model.prediction.fertileWindow;

  /// Fewer than three completed cycles are behind the estimates.
  bool get learning => cycles.length < 3;

  /// The fertile days to name in words. While [learning] that is every day
  /// that may be fertile, never only the six most likely ones.
  DateWindow? get namedFertile {
    final likely = fertileWindow;
    if (likely == null || !learning) return likely;
    final margin = model.prediction.uncertaintyDays;
    return model.forecast.fertileRange ??
        DateWindow(
          start: addDays(likely.start, -margin),
          end: addDays(likely.end, margin),
        );
  }

  DailyLog? logOf(ISODate date) => _logs[date];

  /// The day of its cycle, or null when that is not known.
  int? cycleDayOf(ISODate date) {
    if (plain || model.goal == 'pregnancy') return null;
    final index = starts.lastIndexWhere((start) => start.compareTo(date) <= 0);
    if (index < 0) return null;
    final day = daysBetween(starts[index], date) + 1;
    if (day > maxPlausibleCycleDay) return null;
    if (index < starts.length - 1) return day;
    // A day to come counts only as far as the estimate goes.
    final known = date.compareTo(today) <= 0 || day <= days.length;
    return cycleStart != null && known ? day : null;
  }

  bool get loggedToday => _logs[today]?.flow != null;

  /// How many days today is past the last day of the estimate.
  int get daysLate => model.daysLate;

  /// Whether petals may show estimates. An estimate that ends past what the
  /// ring can show is too wide to draw, so a long cycle shows only what is
  /// known and gives its range in words.
  bool get drawsEstimates =>
      periodWindow != null &&
      daysBetween(cycleStart!, periodWindow!.end) < _ringLimit;

  /// The days on the ring: up to the end of the estimate, or up to today when
  /// no estimate is drawn.
  late final List<DayMark> days = () {
    final start = cycleStart;
    if (start == null) return const <DayMark>[];
    final past = todayIndex + 1;
    final toEnd = drawsEstimates
        ? daysBetween(start, periodWindow!.end) + 1
        : 0;
    final count = toEnd > past ? toEnd : past;
    return [for (var i = 0; i < count; i++) markOf(addDays(start, i))];
  }();

  /// Places on the ring. Those after the known days stay empty.
  int get slots {
    final open = periodWindow == null
        ? 35
        : daysBetween(cycleStart!, periodWindow!.end) + 1;
    final least = days.isEmpty ? 35 : open.clamp(20, _ringLimit);
    return days.length > least ? days.length : least;
  }

  ISODate dateAt(int index) => addDays(cycleStart!, index);

  DayMark markOf(ISODate date) {
    bool inside(DateWindow? window) =>
        window != null &&
        date.compareTo(window.start) >= 0 &&
        date.compareTo(window.end) <= 0;
    final log = _logs[date];
    final noted = log?.symptoms?.isNotEmpty ?? false;
    if (log?.flow case final flow?) {
      return DayMark.period(level: flowLevels[flow] ?? 1, noted: noted);
    }
    // Estimates belong to the current cycle only.
    if (drawsEstimates && date.compareTo(cycleStart!) >= 0) {
      if (inside(periodWindow)) return DayMark.expectedPeriod(noted: noted);
      if (inside(fertileWindow)) {
        return DayMark.fertile(noted: noted);
      }
    }
    return date.compareTo(today) > 0 && !plain
        ? const DayMark.upcoming()
        : DayMark.ordinary(noted: noted);
  }

  /// The answer for a day of the current cycle. [short] writes a date.
  RingAnswer answer(int index, String Function(ISODate) short) {
    final date = dateAt(index);
    final mark = days[index];
    final isToday = index == todayIndex;
    final note = switch ((mark.tone, mark.estimate)) {
      (Tone.period, false) => DayNote.logged,
      (Tone.period, true) => DayNote.estimate,
      (Tone.fertile, _) => DayNote.fertile,
      _ when mark.noted => DayNote.symptoms,
      _ => DayNote.none,
    };
    if (note == DayNote.logged) {
      return (
        top: 'Period',
        value: 'Day ${index + 1}',
        unit: isToday ? 'logged today' : short(date),
        note: isToday ? DayNote.none : note,
      );
    }
    final fertile = namedFertile;
    if (isToday &&
        drawsEstimates &&
        model.goal == 'ttc' &&
        fertile != null &&
        today.compareTo(fertile.end) <= 0) {
      return (
        top: 'Fertile days',
        value: short(fertile.start),
        unit: 'to ${short(fertile.end)}',
        note: DayNote.estimate,
      );
    }
    if (isToday && drawsEstimates) {
      if (daysLate > 0) {
        return (
          top: 'Period',
          value: _days(daysLate),
          unit: 'past the estimate',
          note: DayNote.none,
        );
      }
      final from = daysBetween(today, periodWindow!.start);
      final to = daysBetween(today, periodWindow!.end);
      if (from > 0) {
        return (
          top: 'Period in',
          value: from == to ? '$from' : '$from–$to',
          unit: to == 1 ? 'day' : 'days',
          note: note == DayNote.fertile ? note : DayNote.estimate,
        );
      }
      return (
        top: 'Period may start',
        value: 'Any day',
        unit: to == 0 ? 'from today' : 'in the next ${_days(to)}',
        note: DayNote.estimate,
      );
    }
    if (note == DayNote.estimate) {
      return (top: 'Period may', value: 'start', unit: short(date), note: note);
    }
    return (
      top: 'Day',
      value: '${index + 1}',
      unit: 'of your cycle',
      note: note,
    );
  }

  /// Bleeding up to today, one entry for days in a row, the latest first.
  List<PeriodEpisode> get bleeding => periodEpisodes([
    for (final log in _logs.values)
      if (log.flow != null && log.date.compareTo(today) <= 0) log.date,
  ]).reversed.toList();

  /// First and last day of the most recent period.
  late final DateWindow? lastPeriod = () {
    final last = periodEpisodeDetails([
      for (final log in _logs.values)
        if (log.date.compareTo(today) <= 0) log,
    ]).lastOrNull;
    return last == null
        ? null
        : DateWindow(
            start: last.start,
            end: addDays(last.start, last.days - 1),
          );
  }();

  /// Symptom and mood patterns, the best supported first, at most two.
  late final List<Highlight> highlights = [
    for (final pattern
        in model.patterns
            .where((pattern) => pattern.kind == PatternKind.cycleDayCluster)
            .take(2))
      (pattern: pattern, perDay: _perDay(pattern.signal)),
  ];

  List<int> _perDay(String signal) {
    final counts = <int>[];
    for (var i = 0; i + 1 < starts.length; i++) {
      final length = daysBetween(starts[i], starts[i + 1]);
      if (length > maxPlausibleCycleDay) continue;
      while (counts.length < length) {
        counts.add(0);
      }
      for (var day = 0; day < length; day++) {
        final log = _logs[addDays(starts[i], day)];
        // Only finished check-ins count, as in the pattern rules.
        final logged =
            log?.checkInComplete == true &&
            ((log?.symptoms?.contains(signal) ?? false) ||
                (log?.moods?.contains(signal) ?? false));
        if (logged) counts[day]++;
      }
    }
    return counts;
  }
}

String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';
