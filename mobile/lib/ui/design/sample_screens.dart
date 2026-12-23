// Summary and Log with made-up data, for the gallery. Everything stays in
// memory: nothing here opens the database.
import 'package:material_ui/material_ui.dart';

import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/health_profile.dart';
import '../../domain/log_draft.dart';
import 'calendar_screen.dart';
import 'cycles_screen.dart';
import 'floating_tab_bar.dart';
import 'log_screen.dart';
import 'summary_model.dart';
import 'summary_screen.dart';
import 'tokens.dart';

const ISODate sampleToday = '2026-12-22';

enum SampleCase {
  reference('Regular'),
  empty('No data'),
  oneCycle('One cycle'),
  late('Late period'),
  irregular('Long, irregular'),
  paused('Paused: long gap'),
  hormonal('Paused: contraception'),
  varied('Small changes'),
  pregnancy('Pregnancy'),
  conceive('Trying to conceive'),
  perimenopause('Perimenopause'),
  loss('After a loss'),
  ended('Pregnancy ended'),
  notSaid('Ended, not said how'),
  partner('Partner’s phone');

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
    hormonal || conceive || partner => _reference(),
    varied => _varied(),
    pregnancy => [
      ..._periods(_startsBefore('2026-07-20', const [29, 29])),
      DailyLog({
        'date': sampleToday,
        'symptoms': ['Fatigue', 'Back pain'],
        'moods': ['Calm'],
      }),
    ],
    perimenopause => _perimenopause(),
    loss || ended || notSaid => [
      ..._periods(_startsBefore('2026-07-20', const [29, 29])),
      ..._periods(const ['2026-12-12']),
    ],
  };

  /// Someone who has answered the question about contraception. Without an
  /// answer fertile days are hidden.
  static final _answered = mergeHealthProfile(null, {
    'reproductive': {'contraception': 'none'},
  }, '2026-12-22T08:00:00.000Z');

  HealthProfile get profile => mergeHealthProfile(_answered, switch (this) {
    pregnancy => {
      'goals': ['pregnancy'],
      'primaryGoal': 'pregnancy',
      'reproductive': {
        'pregnancyDating': {
          'method': 'lmp',
          'inputDate': '2026-07-20',
          'authority': 'user-estimated',
        },
      },
    },
    conceive => {
      'goals': ['ttc'],
      'primaryGoal': 'ttc',
    },
    perimenopause => {
      'goals': ['peri'],
      'primaryGoal': 'peri',
    },
    hormonal => {
      'reproductive': {'contraception': 'combined-pill-patch-ring'},
    },
    _ => const {},
  }, '2026-12-22T08:00:00.000Z');

  SummaryModel model([Iterable<DailyLog>? changed]) => SummaryModel(
    today: sampleToday,
    logs: [...changed ?? logs],
    profile: profile,
    ended: switch (this) {
      loss => PregnancyEnd.loss,
      SampleCase.ended => PregnancyEnd.ended,
      notSaid => PregnancyEnd.notSaid,
      _ => null,
    },
  );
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

/// The lengths in the Cycles picture, with three things that repeat.
List<DailyLog> _varied() {
  final starts = _startsBefore('2026-12-11', const [29, 30, 27, 31, 28, 29]);
  return [
    for (final (cycle, start) in starts.indexed)
      for (
        var day = 0;
        start == starts.last
            ? day < 12
            : day < daysBetween(start, starts[cycle + 1]);
        day++
      )
        DailyLog({
          'date': addDays(start, day),
          if (day < _flow.length) 'flow': _flow[day],
          'symptoms': [
            if (day < 2) 'Cramps',
            if (start == starts.last
                ? day == 8 || day == 9 || day == 11
                : cycle > 0 && day >= daysBetween(start, starts[cycle + 1]) - 4)
              'Fatigue',
          ],
          'moods': [
            if (day == 1 && cycle > 1) 'Sad',
            if (addDays(start, day) == sampleToday) 'Calm',
          ],
          if (start != starts.last) 'checkInComplete': true,
        }),
  ];
}

List<DailyLog> _perimenopause() => [
  for (final log in _periods(
    _startsBefore('2026-12-01', const [31, 26, 38, 29, 34]),
  ))
    log,
  for (final (date, symptom) in const [
    ('2026-12-08', 'Hot flashes'),
    ('2026-12-09', 'Night sweats'),
    ('2026-12-13', 'Hot flashes'),
    ('2026-12-14', 'Insomnia'),
    ('2026-12-18', 'Brain fog'),
    ('2026-12-21', 'Hot flashes'),
  ])
    DailyLog({
      'date': date,
      'symptoms': [symptom],
    }),
];

/// The three tabs for one case, with Log on the + button.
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

  /// Days as they were before their period was taken away, so tapping the
  /// button twice brings the same flow back.
  final Map<ISODate, DailyLog> _removed = {};
  MainTab _tab = MainTab.summary;

  bool get _partner => widget.sample == SampleCase.partner;
  SummaryModel get _model => widget.sample.model(_logs.values);

  void _togglePeriod(ISODate date) => setState(() {
    final log = _logs[date];
    if (log?.flow != null) {
      _removed[date] = log!;
      _put(date, togglePeriodDay(log, date));
    } else {
      final before = _removed.remove(date);
      final next = togglePeriodDay(log, date)!;
      _put(date, before == null ? next : next.copyWith({'flow': before.flow}));
    }
  });

  void _put(ISODate date, DailyLog? log) =>
      log == null ? _logs.remove(date) : _logs[date] = log;

  /// Days whose safety questions do not open by themselves again.
  final Set<ISODate> _safetyShown = {};

  Widget _scaled(Widget child) =>
      _model.plain ? PlainLook(child: _resized(child)) : _resized(child);

  Widget _resized(Widget child) => widget.textScale == null
      ? child
      : Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(widget.textScale!)),
            child: child,
          ),
        );

  void _openLog(ISODate date, {bool safety = false}) {
    final log = _logs[date] ?? DailyLog.empty(date);
    void close() => Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _scaled(
          _partner
              ? ReadOnlyLogScreen(
                  log: log,
                  label: _partnerLabel,
                  onClose: close,
                )
              : LogScreen(
                  log: log,
                  today: sampleToday,
                  profile: widget.sample.profile,
                  openSafety: safety,
                  safetyShown: _safetyShown.contains(date),
                  onSafetyShown: () => _safetyShown.add(date),
                  cycleDay: _model.cycleDayOf(date),
                  onSave: (log) async => setState(
                    () => _put(date, dailyLogHasEntry(log) ? log : null),
                  ),
                  onClose: close,
                ),
        ),
      ),
    );
  }

  /// The other pages are not part of the gallery.
  void _open(String route) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text('Opens $route')));

  @override
  Widget build(BuildContext context) {
    final model = _model;
    void select(MainTab tab) => setState(() => _tab = tab);
    return _scaled(
      TabFrame(
        active: _tab,
        onSelect: select,
        onLog: () => _openLog(sampleToday),
        logLabel: _partner ? 'See today’s log' : 'Log today',
        child: IndexedStack(
          index: _tab.index,
          children: [
            SummaryScreen(
              model: model,
              partnerLabel: _partner ? _partnerLabel : null,
              onTogglePeriod: () => _togglePeriod(sampleToday),
              onLog: _openLog,
              onSafetyCheck: () => _openLog(sampleToday, safety: true),
              onSettings: () => Navigator.of(context).maybePop(),
              onOpen: _open,
            ),
            CalendarScreen(
              model: model,
              readOnly: _partner,
              onTogglePeriod: _togglePeriod,
              onLogPeriod: (dates) => dates.forEach(_togglePeriod),
              onLog: _openLog,
              onSafetyCheck: () => _openLog(sampleToday, safety: true),
            ),
            CyclesScreen(
              model: model,
              readOnly: _partner,
              onOpen: _open,
              onLog: _openLog,
              onSafetyCheck: () => _openLog(sampleToday, safety: true),
            ),
          ],
        ),
      ),
    );
  }
}

const _partnerLabel = 'your partner\'s';
