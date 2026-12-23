import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/contraception.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/forecast.dart';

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

/// Whether fertile days are hidden, with [setup] as the answer from setup.
bool _hidden(
  List<ContraceptionRegimen> entries, {
  String setup = 'none',
  String today = '2026-07-15',
}) {
  final forecast = Forecast(
    today: today,
    logs: _logs,
    profile: profileWith({
      'reproductive': {'contraception': setup},
    }),
    regimens: entries,
  );
  expect(forecast.prediction.nextPeriodStart, isNotNull);
  expect(forecast.pause != null, forecast.prediction.fertileWindow == null);
  return forecast.prediction.fertileWindow == null;
}

void main() {
  test('1. a method added later counts from its first to its last day', () {
    final implant = _entry('implant', '2026-07-10', '2026-07-20');
    for (final (today, hidden) in [
      ('2026-07-09', false),
      ('2026-07-10', true),
      ('2026-07-20', true),
      ('2026-07-21', false),
    ]) {
      expect(_hidden([implant], today: today), hidden, reason: today);
    }
  });

  test('every hormonal method of setup counts, the others do not', () {
    for (final (method, hidden) in [
      ('combined-pill-patch-ring', true),
      ('progestin-only-pill', true),
      ('injection', true),
      ('implant', true),
      ('hormonal-iud', true),
      ('copper-iud', false),
      ('barrier', false),
      ('sterilization', false),
      ('other', false),
      ('unknown', false),
    ]) {
      expect(_hidden([_entry(method, '2026-06-01')]), hidden, reason: method);
    }
  });

  test('with two methods the hormonal one decides', () {
    expect(
      _hidden([
        _entry('copper-iud', '2026-07-01'),
        _entry('progestin-only-pill', '2026-06-01'),
      ]),
      isTrue,
    );
  });

  test('the answer from setup ends when its own entry does', () {
    final ended = _entry('implant', '2024-01-01', '2026-03-01');
    expect(_hidden([ended], setup: 'implant'), isFalse);
    expect(_hidden([], setup: 'implant'), isTrue);
    // Another method, or a start still to come, says nothing about it.
    expect(
      _hidden([_entry('barrier', '2026-06-01')], setup: 'implant'),
      isTrue,
    );
    expect(
      _hidden([_entry('implant', '2026-08-01')], setup: 'implant'),
      isTrue,
    );
  });

  testApp('Summary, Trying and the assistant follow the dated entry', (
    app,
  ) async {
    await app.seed(
      settings: onboarded,
      logs: [for (final log in _logs) log.json],
    );
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'method': 'implant',
        'startDate': addDays('2026-07-15', -40),
      }),
    );
    await app.start();
    expect(find.text('Hormonal contraception'), findsOneWidget);
    await app.open(Routes.ttc);
    expect(find.text('Estimates are hidden'), findsOneWidget);
  });

  testApp('Medicine says how to end the answer from setup', (app) async {
    await app.seed(settings: onboarded);
    await app.tester.runAsync(
      () => app.store.putHealthProfile(
        profileWith({
          'reproductive': {'contraception': 'implant'},
        }).json,
      ),
    );
    await app.start();
    await app.open(Routes.contraception);
    expect(
      find.textContaining('add it here with its end date'),
      findsOneWidget,
    );
  });
}
