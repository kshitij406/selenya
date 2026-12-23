import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/dates.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/summary_model.dart';

import '../support/app.dart';
import 'support.dart';

const _today = '2026-07-15';

/// Three months of temperatures that rise after day 14, up to cycle day 17.
List<DailyLog> _temperatures() {
  final byDate = <String, DailyLog>{};
  for (final start in every('2026-04-07', 28, 4)) {
    for (var i = 0; i < 20; i++) {
      final date = addDays(start, i);
      if (date.compareTo(_today) > 0) continue;
      byDate[date] = day(date, {
        if (i < 5) 'flow': 'medium',
        if (i >= 5) 'bbt': i <= 13 ? 3640 : 3680,
      });
    }
  }
  return byDate.values.toList();
}

final _histories = <String, List<DailyLog>>{
  'even cycles': periods(['2026-05-06', '2026-06-03', '2026-07-01']),
  '28, 28 and 45 days': periods([
    '2026-03-23',
    '2026-04-20',
    '2026-05-18',
    '2026-07-02',
  ]),
  'after a long gap': periods([
    ...every('2025-01-01', 28, 3),
    ...every('2026-04-08', 28, 4),
  ]),
  'three months of temperatures': _temperatures(),
  'a period logged on a coming day by mistake': [
    ...periods(['2026-05-06', '2026-06-03', '2026-07-01']),
    day('2026-07-28', {'flow': 'medium'}),
  ],
};

void main() {
  for (final MapEntry(key: name, value: logs) in _histories.entries) {
    final prediction = SummaryModel(
      today: _today,
      logs: logs,
      profile: profileFor('ttc'),
    ).model.prediction;

    testApp(
      'the Trying page and the doctor summary agree with Summary: $name',
      (app) async {
        await app.seed(
          settings: {...onboarded, SK.goal: 'ttc'},
          logs: [for (final log in logs) log.json],
        );
        await app.start();
        await app.open(Routes.ttc);
        final ovulation = formatShort(prediction.ovulationDate!);
        expect(
          find.textContaining('Estimated ovulation $ovulation ·'),
          findsOneWidget,
        );
        await app.open(Routes.doctorReport);
        expect(
          find.textContaining(
            '${formatShort(prediction.nextPeriodStart!)} '
            '±${prediction.uncertaintyDays} days',
            findRichText: true,
          ),
          findsOneWidget,
        );
      },
    );
  }

  testApp('the Trying page hides what Summary hides', (app) async {
    await app.seed(
      settings: {...onboarded, SK.goal: 'ttc'},
      logs: [for (final log in _histories['even cycles']!) log.json],
    );
    await app.tester.runAsync(
      () => app.store.putHealthProfile(
        profileFor('ttc', {
          'reproductive': {'contraception': 'implant'},
        }).json,
      ),
    );
    await app.start();
    await app.open(Routes.ttc);
    expect(find.textContaining('Estimated ovulation'), findsNothing);
    expect(find.text('Estimates are hidden'), findsOneWidget);
    expect(find.text('Hidden for now'), findsOneWidget);
    expect(
      find.textContaining('this hormonal method can change'),
      findsOneWidget,
    );
  });

  test('ovulation found this cycle is not moved to the next one', () {
    final model = SummaryModel(
      today: _today,
      logs: _temperatures(),
      profile: profileFor('ttc'),
    ).model;
    expect(model.prediction.ovulationDate!.compareTo(_today), lessThan(0));
  });
}
