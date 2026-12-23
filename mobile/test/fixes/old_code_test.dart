// Problems 1, 10, 13, 22 and 25 as someone meets them on screen. This file uses
// nothing that the fixes added, so it also runs on the code before them (branch
// `feel`, commit b67dcf1), where every numbered test here fails.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/domain/widget_snapshot.dart';
import 'package:selenya/services/native_services.dart';

import '../support/app.dart';
import 'support.dart';

class _Widgets implements WidgetService {
  CycleWidgetSnapshot? last;
  @override
  Future<bool> available() async => true;
  @override
  Future<void> publish(CycleWidgetSnapshot snapshot) async => last = snapshot;
  @override
  Future<void> clear() async => last = null;
}

final _even = [
  for (final log in periods(['2026-05-06', '2026-06-03', '2026-07-01']))
    log.json,
];

Future<void> _seed(TestApp app, String goal, [List<JsonMap>? logs]) async {
  await app.seed(settings: {...onboarded, SK.goal: goal}, logs: logs ?? _even);
  await app.tester.runAsync(
    () => app.store.putHealthProfile({
      'goals': [goal],
      'primaryGoal': goal,
      'reproductive': {'contraception': 'none'},
    }),
  );
}

/// Every word on the page and every label a screen reader says.
String _said(TestApp app) => [
  for (final text in find.byType(RichText).evaluate())
    (text.widget as RichText).text.toPlainText(),
  for (final item in find.byType(Semantics).evaluate())
    (item.widget as Semantics).properties.label ?? '',
].join('\n').toLowerCase();

void main() {
  group('1. contraception added later', () {
    for (final (name, method, hidden) in [
      ('an implant', 'implant', true),
      ('the pill', 'combined-pill-patch-ring', true),
      ('no method', null, false),
    ]) {
      testApp('$name ${hidden ? 'hides' : 'keeps'} fertile days', (app) async {
        await _seed(app, 'ttc');
        if (method != null) {
          await app.tester.runAsync(
            () => app.store.addContraceptionRegimen({
              'method': method,
              'startDate': '2026-06-05',
            }),
          );
        }
        await app.start();
        final summary = _said(app);
        await app.tap(find.text('Calendar'));
        final calendar = _said(app);
        await app.open(Routes.ttc);
        await app.settle();
        final trying = _said(app);
        expect(summary.contains('hormonal contraception'), hidden);
        expect(calendar.contains('may be fertile, estimate'), !hidden);
        expect(trying.contains('estimated ovulation'), !hidden);
        expect(trying.contains('estimates are hidden'), hidden);
      });
    }
  });

  test('10. chance alone rarely looks like a pattern', () {
    final random = Random(11);
    final starts = every('2026-01-01', 28, 5);
    var people = 0;
    for (var person = 0; person < 200; person++) {
      final logs = [
        for (var i = 0; i < 4 * 28; i++)
          day(addDays(starts.first, i), {
            'checkInComplete': true,
            'symptoms': [
              for (final symptom in const [
                'Cramps',
                'Headache',
                'Acne',
                'Bloating',
                'Fatigue',
                'Nausea',
              ])
                if (random.nextDouble() < 0.15) symptom,
            ],
          }),
      ];
      if (analyzePatterns(logs, starts).isNotEmpty) people++;
    }
    expect(people, lessThan(20), reason: '$people of 200 people');
  });

  testApp('13. fertile days come with their whole range', (app) async {
    await _seed(app, 'ttc');
    await app.start();
    expect(_said(app), contains('3–24 jul'));
    expect(_said(app), contains('still learning your cycle'));
    await app.open(Routes.ttc);
    expect(_said(app), contains('from jul 3 to jul 24'));
  });

  for (final (due, words) in [
    ('2026-07-15', 'today is your due date'),
    ('2026-07-14', '1 day past your due date'),
    ('2026-07-10', '5 days past your due date'),
  ]) {
    testApp('22. due $due, seen on 15 July: $words', (app) async {
      await _seed(app, 'pregnancy');
      await app.tester.runAsync(
        () => app.store.putHealthProfile({
          'reproductive': {
            'pregnancyDating': {
              'method': 'clinician-edd',
              'inputDate': due,
              'authority': 'clinician-assigned',
            },
          },
        }),
      );
      await app.start();
      expect(_said(app), contains(words));
      expect(_said(app), isNot(contains('0 days left')));
    });
  }

  testApp('25. the widget says "Period" only while bleeding is logged', (
    app,
  ) async {
    final widgets = _Widgets();
    app
      ..widgets = widgets
      ..now = DateTime(2026, 7, 4, 10);
    await _seed(app, 'cycle', [
      for (final log in periods(['2026-05-06', '2026-06-03', '2026-07-01']))
        // The last period had two days of bleeding.
        if (log.date.compareTo('2026-07-03') < 0) log.json,
    ]);
    await app.start();
    expect(widgets.last?.headline, 'Cycle day 4');
  });
}
