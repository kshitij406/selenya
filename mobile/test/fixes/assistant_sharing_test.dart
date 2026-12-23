import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/assistant_context.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/forecast.dart';
import 'package:selenya/domain/health_profile.dart';

import 'support.dart';

JsonMap _shared(AssistantConsent consent, HealthProfile profile) {
  final logs = [
    ...periods(['2026-05-06', '2026-06-03', '2026-07-01']),
    day('2026-07-12', {
      'events': [
        'Restful sleep',
        'Pain relief',
        'Emergency contraception',
        'Pill missed',
        'Medical appointment',
        'Prenatal vitamin',
      ],
    }),
    day('2026-07-13', {
      'events': ['Condom used'],
    }),
  ];
  final forecast = Forecast(
    today: '2026-07-15',
    logs: logs,
    profile: profile,
    regimens: const [],
  );
  return buildApprovedAssistantContext(
    AssistantContextSource(
      logs: logs,
      periodStarts: forecast.periodStarts,
      goal: profile.primaryGoal,
      today: '2026-07-15',
      prediction: forecast.prediction,
    ),
    consent,
  );
}

void main() {
  test('16. symptoms take no contraception and no appointments along', () {
    expect(
      _shared(
        const AssistantConsent(symptoms: true),
        profileWith(),
      )['symptoms'],
      [
        {
          'date': '2026-07-12',
          'events': ['Restful sleep', 'Pain relief'],
        },
      ],
    );
  });

  test('contraception goes with the fertility tick', () {
    final sent =
        _shared(
              const AssistantConsent(fertility: true),
              profileWith(),
            )['fertilityAndPregnancy']!
            as Map;
    expect(sent['recentObservations'], [
      {
        'date': '2026-07-12',
        'contraception': ['Emergency contraception', 'Pill missed'],
      },
      {
        'date': '2026-07-13',
        'contraception': ['Condom used'],
      },
    ]);
  });

  test('estimates that the app hides are not sent', () {
    const all = AssistantConsent(cycle: true, fertility: true);
    for (final profile in [
      profileFor('pregnancy'),
      profileWith({
        'reproductive': {'contraception': 'implant'},
      }),
    ]) {
      final fertility = _shared(all, profile)['fertilityAndPregnancy']! as Map;
      expect(fertility['prediction'], {
        'ovulationDate': null,
        'fertileWindow': null,
      });
    }
    final cycle = _shared(all, profileFor('pregnancy'))['cycle']! as Map;
    expect((cycle['prediction'] as Map)['nextPeriodStart'], isNull);
  });
}
