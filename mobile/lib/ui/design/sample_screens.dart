// Summary and Log with made-up data, for the gallery. Everything stays in
// memory: nothing here opens the database.
import 'package:material_ui/material_ui.dart';

import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/health_profile.dart';
import '../../domain/log_draft.dart';
import 'log_screen.dart';
import 'summary_model.dart';
import 'summary_screen.dart';

const ISODate sampleToday = '2026-12-22';

enum SampleCase {
  reference('Regular'),
  empty('No data'),
  oneCycle('One cycle'),
  late('Late period'),
  irregular('Long, irregular'),
  paused('Paused');

  const SampleCase(this.label);
  final String label;

  List<DailyLog> get logs => switch (this) {
    reference => _reference(),
    empty => const [],
    oneCycle => _periods(const ['2026-12-11']),
    late => _periods(_startsBefore('2026-11-19', const [29, 29, 28, 29, 29])),
    irregular => _periods(
      _startsBefore('2026-11-05', const [44, 61, 38, 71, 52]),
    ),
    paused => _periods(_startsBefore('2026-08-20', const [29, 29])),
  };
}

const _flow = ['medium', 'heavy', 'heavy', 'medium', 'light'];

/// The starts that lead up to [last], with cycles of [lengths] between them.
List<ISODate> _startsBefore(ISODate last, List<int> lengths) {
  final starts = [last];
  for (final length in lengths.reversed) {
    starts.insert(0, addDays(starts.first, -length));
  }
  return starts;
}

List<DailyLog> _periods(List<ISODate> starts) => [
  for (final start in starts)
    for (var day = 0; day < _flow.length; day++)
      DailyLog({'date': addDays(start, day), 'flow': _flow[day]}),
];

/// Six cycles of 29 days, as in the reference pictures, with tired days mostly
/// before a period.
List<DailyLog> _reference() {
  const tired = {
    0: 2,
    1: 1,
    8: 1,
    9: 2,
    23: 1,
    24: 2,
    25: 4,
    26: 5,
    27: 5,
    28: 4,
  };
  final starts = _startsBefore('2026-12-11', const [29, 29, 29, 29, 29, 29]);
  return [
    for (final (cycle, start) in starts.indexed)
      for (var day = 0; day < (start == starts.last ? 12 : 29); day++)
        DailyLog({
          'date': addDays(start, day),
          if (day < _flow.length) 'flow': _flow[day],
          if (start == starts.last
              ? day == 8 || day == 9
              : cycle < (tired[day] ?? 0))
            'symptoms': ['Fatigue'],
          if (start != starts.last) 'checkInComplete': true,
          if (addDays(start, day) == sampleToday) ...{
            // Bloating was logged without a strength, as older entries are.
            'symptoms': ['Cramps', 'Fatigue', 'Bloating'],
            'symptomRatings': {
              'Cramps': {'severity': 'mild'},
              'Fatigue': {'severity': 'moderate'},
            },
            'moods': ['Calm'],
          },
        }),
  ];
}

/// Summary for one case, with Log on the + button.
class SampleHome extends StatefulWidget {
  const SampleHome(this.sample, {super.key, this.textScale});
  final SampleCase sample;

  /// Null keeps the text size of the phone.
  final double? textScale;

  @override
  State<SampleHome> createState() => _SampleHomeState();
}

class _SampleHomeState extends State<SampleHome> {
  late final Map<ISODate, DailyLog> _logs = {
    for (final log in widget.sample.logs) log.date: log,
  };

  /// The day as it was before the period was taken away, so tapping the button
  /// twice brings the same flow back.
  DailyLog? _removed;

  SummaryModel get _model => SummaryModel(
    today: sampleToday,
    logs: _logs.values.toList(),
    profile: createDefaultHealthProfile('2026-12-22T08:00:00.000Z'),
  );

  void _togglePeriod() => setState(() {
    final log = _logs[sampleToday];
    final removed = _removed;
    if (log?.flow != null) {
      _removed = log;
      _put(sampleToday, togglePeriodDay(log, sampleToday));
    } else {
      final next = togglePeriodDay(log, sampleToday)!;
      _removed = null;
      _put(
        sampleToday,
        removed == null ? next : next.copyWith({'flow': removed.flow}),
      );
    }
  });

  void _put(ISODate date, DailyLog? log) =>
      log == null ? _logs.remove(date) : _logs[date] = log;

  Widget _scaled(Widget child) => widget.textScale == null
      ? child
      : Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(widget.textScale!)),
            child: child,
          ),
        );

  void _openLog(ISODate date) {
    final start = _model.cycleStart;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _scaled(
          LogScreen(
            log: _logs[date] ?? DailyLog.empty(date),
            today: sampleToday,
            cycleDay: start == null ? null : daysBetween(start, date) + 1,
            onSave: (log) async =>
                setState(() => _put(date, dailyLogHasEntry(log) ? log : null)),
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _scaled(
    SummaryScreen(
      model: _model,
      onTogglePeriod: _togglePeriod,
      onLog: _openLog,
      onSettings: () => Navigator.of(context).pop(),
      onTab: (_) {},
      onEstimates: () {},
    ),
  );
}
