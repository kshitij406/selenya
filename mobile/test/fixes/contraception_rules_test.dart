// What the owner decided on 23 December 2026 for methods without a rule.
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/contraception.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/forecast.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/domain/taxonomy.dart';

import '../support/app.dart';
import 'support.dart';

ContraceptionRegimen _entry(String method, String start, [String? end]) =>
    ContraceptionRegimen({
      'id': '$method $start',
      'method': method,
      'startDate': start,
      'endDate': ?end,
    });

final _logs = periods(['2026-05-06', '2026-06-03', '2026-07-01']);
DailyLog _pill(String date) => day(date, {
  'events': [emergencyContraceptionEvent],
});

Forecast _on(
  String today, {
  List<DailyLog>? logs,
  List<ContraceptionRegimen> entries = const [],
  String setup = 'none',
  Map<String, String> settings = const {},
}) => Forecast(
  today: today,
  logs: logs ?? _logs,
  profile: profileWith({
    'reproductive': {'contraception': setup},
  }),
  regimens: entries,
  settings: settings,
);

/// What stops both estimates, or null when the period is estimated.
String? _paused(Forecast forecast) {
  final paused = forecast.prediction.nextPeriodStart == null;
  expect(forecast.context.periodForecast, !paused);
  if (paused) expect(forecast.prediction.fertileWindow, isNull);
  return paused ? forecast.pause!.code : null;
}

void main() {
  group('emergency pill', () {
    test('pauses both estimates until the next period', () {
      final logs = [..._logs, _pill('2026-07-10')];
      expect(_paused(_on('2026-07-09', logs: logs)), isNull);
      expect(_paused(_on('2026-07-10', logs: logs)), 'emergency-pill');
      expect(_paused(_on('2026-08-20', logs: logs)), 'emergency-pill');
      final after = [
        ...logs,
        ...periods(['2026-08-02']),
      ];
      expect(_paused(_on('2026-08-01', logs: after)), 'emergency-pill');
      expect(_paused(_on('2026-08-03', logs: after)), isNull);
    });

    test('says what to expect and when to test', () {
      final text = _on(
        '2026-07-12',
        logs: [..._logs, _pill('2026-07-10')],
      ).pause!.message;
      expect(text, contains('early or late'));
      expect(text, contains('pregnancy test'));
      expect(text, contains('within 3 weeks'));
    });

    test('a coil fitted for it pauses nothing', () {
      final logs = [..._logs, _pill('2026-07-10')];
      final coil = [_entry(emergencyCoil, '2026-07-12')];
      expect(_paused(_on('2026-07-13', logs: logs, entries: coil)), isNull);
    });
  });

  test('an emergency coil counts as a copper coil', () {
    for (final method in [emergencyCoil, 'copper-iud']) {
      final forecast = _on(
        '2026-07-15',
        entries: [_entry(method, '2026-07-12')],
      );
      expect(_paused(forecast), isNull);
      expect(forecast.prediction.fertileWindow, isNotNull);
    }
  });

  test('sterilization keeps the period and hides fertile days', () {
    for (final (setup, entries) in [
      ('sterilization', <ContraceptionRegimen>[]),
      ('none', [_entry('sterilization', '2020-01-01')]),
    ]) {
      final hidden = _on('2026-07-15', setup: setup, entries: entries);
      expect(_paused(hidden), isNull);
      expect(hidden.prediction.fertileWindow, isNull);
      expect(hidden.prediction.ovulationDate, isNull);
      expect(hidden.pause!.code, 'sterilization');
      final shown = _on(
        '2026-07-15',
        setup: setup,
        entries: entries,
        settings: {SK.fertileAfterSterilization: '1'},
      );
      expect(shown.prediction.fertileWindow, isNotNull);
      expect(shown.pause, isNull);
    }
    // Showing them again must not bring them back during a hormonal method.
    expect(
      _on(
        '2026-07-15',
        setup: 'sterilization',
        entries: [_entry('implant', '2026-07-01')],
        settings: {SK.fertileAfterSterilization: '1'},
      ).prediction.fertileWindow,
      isNull,
    );
  });

  group('after an injection ends', () {
    final ended = [_entry('injection', '2025-06-01', '2026-05-20')];

    test('both estimates wait for three periods', () {
      expect(
        _on('2026-05-19', entries: ended).pause!.code,
        'hormonal-contraception',
      );
      expect(_paused(_on('2026-05-21', entries: ended)), 'injection-ended');
      expect(_paused(_on('2026-07-15', entries: ended)), 'injection-ended');
      final third = [
        ..._logs,
        ...periods(['2026-07-29']),
      ];
      expect(_paused(_on('2026-07-30', logs: third, entries: ended)), isNull);
    });

    test('a new injection hides only the fertile days again', () {
      final again = [...ended, _entry('injection', '2026-07-01')];
      final forecast = _on('2026-07-15', entries: again);
      expect(_paused(forecast), isNull);
      expect(forecast.pause!.code, 'hormonal-contraception');
    });

    test('the text never says that pregnancy is impossible', () {
      final text = _on('2026-07-15', entries: ended).pause!.message;
      expect(text, contains('up to a year'));
      expect(text, contains('pregnancy is possible'));
    });
  });

  test('a chosen "other" or "I don’t know" pauses both estimates', () {
    for (final setup in ['other', methodNotKnown]) {
      expect(_paused(_on('2026-07-15', setup: setup)), 'method-unclear');
      // A dated entry for a known method is the answer.
      expect(
        _paused(
          _on(
            '2026-07-15',
            setup: setup,
            entries: [_entry('barrier', '2026-07-01')],
          ),
        ),
        isNull,
      );
    }
    final other = _entry('other', '2026-07-01');
    expect(_paused(_on('2026-07-15', entries: [other])), 'method-unclear');
    expect(
      _paused(
        _on('2026-07-15', entries: [_entry('barrier', '2026-07-01'), other]),
      ),
      'method-unclear',
    );
    final ended = _entry('other', '2026-06-01', '2026-07-01');
    expect(
      _paused(_on('2026-07-15', setup: 'other', entries: [ended])),
      isNull,
    );
  });

  test('no answer, or not wanting to say, hides only fertile days', () {
    for (final (setup, code) in [
      ('unknown', 'method-unanswered'),
      ('prefer-not-to-say', 'method-private'),
    ]) {
      final forecast = _on('2026-07-15', setup: setup);
      expect(_paused(forecast), isNull);
      expect(forecast.prediction.fertileWindow, isNull);
      expect(forecast.prediction.ovulationDate, isNull);
      expect(forecast.pause!.code, code);
      expect(forecast.pause!.message, contains('may be wrong with hormonal'));
      // An entry says it after all.
      final known = _on(
        '2026-07-15',
        setup: setup,
        entries: [_entry('barrier', '2026-07-01')],
      );
      expect(known.prediction.fertileWindow, isNotNull);
      expect(known.pause, isNull);
      final hormonal = _on(
        '2026-07-15',
        setup: setup,
        entries: [_entry('implant', '2026-07-01')],
      );
      expect(hormonal.pause!.code, 'hormonal-contraception');
      // A method that has ended says nothing about now.
      final ended = _on(
        '2026-07-15',
        setup: setup,
        entries: [_entry('implant', '2025-01-01', '2026-01-01')],
      );
      expect(ended.pause!.code, code);
    }
  });

  testApp('Summary leads to the question, and an answer ends the pause', (
    app,
  ) async {
    await app.seed(
      settings: onboarded,
      logs: [for (final log in _logs) log.json],
    );
    await app.tester.runAsync(
      () => app.store.putHealthProfile({
        'reproductive': {'contraception': methodNotKnown},
      }),
    );
    await app.start();
    expect(find.text('Estimates are paused'), findsOneWidget);
    await app.tap(find.text('Open Medicine'));
    await app.tap(find.text('Choose a method'));
    await app.tap(find.text('None'));
    await app.settle();
    expect(find.text('Which method do you use?'), findsNothing);
    app.container.read(routerProvider).pop();
    await app.settle();
    expect(find.text('Estimates are paused'), findsNothing);
    expect(find.text('Open Medicine'), findsNothing);
  });

  testApp('Medicine shows the test advice and the switch', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [for (final log in _logs) log.json],
    );
    await app.tester.runAsync(() async {
      for (final method in [emergencyCoil, 'sterilization']) {
        await app.store.addContraceptionRegimen({
          'method': method,
          'startDate': method == emergencyCoil ? '2026-07-12' : '2026-07-01',
        });
      }
    });
    await app.start();
    expect(find.text('Sterilization'), findsOneWidget);
    await app.open(Routes.contraception);
    expect(find.text(emergencyTestAdvice), findsOneWidget);
    await app.tap(find.text('Show fertile days'));
    await app.settle();
    app.container.read(routerProvider).pop();
    await app.settle();
    expect(find.text('Sterilization'), findsNothing);
  });
}
