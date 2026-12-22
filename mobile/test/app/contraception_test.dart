import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/contraception.dart';

import '../support/app.dart';

Future<List<ContraceptionRegimen>> _saved(TestApp app) async =>
    (await app.tester.runAsync(app.store.contraceptionRegimens))!;

Future<TestApp> _open(
  TestApp app, {
  List<Map<String, Object?>> entries = const [],
  double scale = 1,
}) async {
  await app.seed(settings: onboarded);
  // Written before the app starts: its streams would stall later writes made
  // from outside the test clock.
  await app.tester.runAsync(() async {
    for (final entry in entries) {
      await app.store.addContraceptionRegimen(entry);
    }
  });
  await app.start(textScale: scale);
  await app.open(Routes.contraception);
  return app;
}

const _history = [
  {
    'method': 'injection',
    'productName': 'Depo',
    'startDate': '2026-06-01',
    'renewalIntervalDays': 90,
    'nextRenewalDate': '2026-08-30',
    'notes': 'Left arm',
  },
  {'method': 'implant', 'startDate': '2026-03-05'},
  {'method': 'copper-iud', 'startDate': '2025-01-10', 'endDate': '2026-02-20'},
];

Finder _input(String hint) => find.widgetWithText(TextField, hint);

void main() {
  testApp('starts empty with the pill and today filled in', (app) async {
    await _open(app);
    expect(find.text('0 active'), findsOneWidget);
    expect(find.text('No active regimen recorded.'), findsOneWidget);
    expect(find.text('Past'), findsNothing);
    expect(find.text('Combined pill, patch, or ring'), findsOneWidget);
    expect(find.text('Jul 15, 2026'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
  });

  testApp('adds a regimen and clears only product and notes', (app) async {
    await _open(app);
    final fields = find.byType(TextField);
    await app.tester.enterText(fields.at(0), '  Brand  ');
    await app.tester.enterText(fields.at(2), ' evenings ');
    await app.tap(find.text('Add regimen'));

    final entry = (await _saved(app)).single;
    expect(entry.method, 'combined-pill-patch-ring');
    expect(entry.productName, 'Brand');
    expect(entry.startDate, '2026-07-15');
    expect(entry.renewalIntervalDays, 28);
    expect(entry.nextRenewalDate, '2026-08-12');
    expect(entry.notes, 'evenings');
    expect(entry.endDate, isNull);
    expect(find.text('1 active'), findsOneWidget);
    expect(find.text('Combined pill, patch, or ring — Brand'), findsOneWidget);
    expect(find.text('Since Jul 15 · next renewal Aug 12'), findsOneWidget);
    expect(find.text('evenings'), findsOneWidget);
    expect(find.text('  Brand  '), findsNothing);
    expect(find.text('28'), findsOneWidget);
  });

  testApp('the method sets the interval, and it can be left out', (app) async {
    await _open(app);
    Future<void> choose(String from, String to) async {
      await app.tap(find.text(from));
      expect(find.text('Unknown'), findsNothing);
      await app.tap(find.text(to).last);
    }

    await choose('Combined pill, patch, or ring', 'Injection');
    expect(find.text('90'), findsOneWidget);
    await choose('Injection', 'Implant');
    expect(
      _input('e.g. 28 for pill/patch/ring, 90 for injection'),
      findsOneWidget,
    );
    await app.tap(find.text('Add regimen'));

    final entry = (await _saved(app)).single;
    expect(entry.method, 'implant');
    expect(entry.json.containsKey('renewalIntervalDays'), isFalse);
    expect(entry.json.containsKey('nextRenewalDate'), isFalse);
    expect(entry.json.containsKey('productName'), isFalse);
    expect(entry.json.containsKey('notes'), isFalse);
  });

  testApp('a start date is needed, and can be picked again', (app) async {
    await _open(app);
    await app.tap(find.bySemanticsLabel('Clear Start date'));
    await app.tap(find.text('Add regimen'));
    expect(find.text('Add a start date.'), findsOneWidget);
    expect(await _saved(app), isEmpty);

    await app.tap(find.text('Choose a date'));
    await app.tap(find.text('10'));
    await app.tap(find.text('OK'));
    await app.tap(find.text('Add regimen'));
    expect(find.text('Add a start date.'), findsNothing);
    expect((await _saved(app)).single.startDate, '2026-07-10');
  });

  testApp('lists current and past entries, ends and deletes them', (app) async {
    await _open(app, entries: _history);
    expect(find.text('2 active'), findsOneWidget);
    expect(find.text('Injection — Depo'), findsOneWidget);
    expect(find.text('Since Jun 1 · next renewal Aug 30'), findsOneWidget);
    expect(find.text('Left arm'), findsOneWidget);
    expect(find.text('Since Mar 5'), findsOneWidget);
    expect(find.text('Past'), findsOneWidget);
    expect(find.text('Jan 10 – Feb 20'), findsOneWidget);

    await app.tap(find.text('End').first);
    expect(find.text('1 active'), findsOneWidget);
    expect(find.text('Jun 1 – Jul 15'), findsOneWidget);
    final ended = (await _saved(app)).first;
    expect(ended.endDate, '2026-07-15');

    await app.tap(find.bySemanticsLabel('Delete entry').first);
    await app.tap(find.text('Delete').last);
    expect(find.text('0 active'), findsOneWidget);
    expect((await _saved(app)).map((e) => e.method), [
      'injection',
      'copper-iud',
    ]);
    await app.tap(find.bySemanticsLabel('Delete entry').last);
    await app.tap(find.text('Delete').last);
    await app.tap(find.bySemanticsLabel('Delete entry'));
    await app.tap(find.text('Delete').last);
    expect(await _saved(app), isEmpty);
    expect(find.text('Past'), findsNothing);

    await app.tap(find.bySemanticsLabel('Close'));
    expect(find.text('Regimen history'), findsNothing);
  });

  testApp('fits at double text size', (app) async {
    await _open(app, entries: _history, scale: 2);
    await app.tester.ensureVisible(find.textContaining('Stored locally'));
    await app.settle();
    expect(app.tester.takeException(), isNull);
  });
}
