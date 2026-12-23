import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/summary_model.dart';

import '../support/app.dart';
import 'support.dart';

final _evenCycles = periods(['2026-05-06', '2026-06-03', '2026-07-01']);

SummaryModel _summary(
  String today,
  List<DailyLog> logs, [
  List<String> conditions = const [],
]) => SummaryModel(
  today: today,
  logs: logs,
  profile: profileWith({'conditions': conditions}),
);

void _expectPaused(SummaryModel summary, String code) {
  final forecast = summary.model.forecast;
  expect(forecast.pause?.code, code);
  expect(forecast.prediction.nextPeriodStart, isNull);
  expect(forecast.prediction.ovulationDate, isNull);
  expect(forecast.prediction.fertileWindow, isNull);
  expect(forecast.prediction.cycleDay, isNull);
  expect(summary.periodWindow, isNull);
  expect(summary.days.where((day) => day.estimate), isEmpty);
  expect(summary.model.startNotice.body, forecast.pause!.message);
}

void main() {
  group('15. after a birth', () {
    test('bleeding since the birth gives no estimate', () {
      _expectPaused(
        _summary('2026-05-10', periods(['2026-05-01'], days: 10), [
          'postpartum',
        ]),
        'recent-birth',
      );
    });

    test('two cycles logged after setup bring the estimates back', () {
      _expectPaused(
        _summary('2026-06-15', _evenCycles.sublist(0, 10), ['postpartum']),
        'recent-birth',
      );
      expect(
        _summary('2026-07-15', _evenCycles, [
          'postpartum',
        ]).model.forecast.pause,
        isNull,
      );
    });
  });

  group('15. after a positive or faint test', () {
    for (final result in ['positive', 'faint']) {
      test('$result pauses until a negative one', () {
        final logs = [
          ..._evenCycles,
          day('2026-07-30', {'pregnancyTest': result}),
        ];
        expect(_summary('2026-07-29', logs).model.forecast.pause, isNull);
        _expectPaused(_summary('2026-07-31', logs), 'positive-test');
        expect(
          _summary('2026-08-05', [
            ...logs,
            day('2026-08-04', {'pregnancyTest': 'negative'}),
          ]).model.forecast.pause,
          isNull,
        );
      });
    }

    test('three later periods end the pause', () {
      final logs = [
        ..._evenCycles,
        day('2026-07-30', {'pregnancyTest': 'positive'}),
        ...periods(every('2026-08-20', 28, 3)),
      ];
      _expectPaused(_summary('2026-10-10', logs), 'positive-test');
      expect(
        _summary(addDays('2026-10-15', 3), logs).model.forecast.pause,
        isNull,
      );
    });
  });

  testApp('Summary, Trying and the doctor summary say that it is paused', (
    app,
  ) async {
    await app.seed(
      settings: {...onboarded, SK.goal: 'ttc'},
      logs: [
        for (final log in _evenCycles) log.json,
        {'date': '2026-07-14', 'pregnancyTest': 'positive'},
      ],
    );
    await app.start();
    expect(find.text('Estimates are paused'), findsOneWidget);
    expect(find.text('Paused'), findsWidgets);
    await app.open(Routes.ttc);
    expect(find.text('Estimates are paused'), findsOneWidget);
    await app.open(Routes.doctorReport);
    expect(
      find.textContaining('Paused for current context', findRichText: true),
      findsOneWidget,
    );
  });
}
