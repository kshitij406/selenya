import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';

import '../support/app.dart';

Future<String?> _stored(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))![trackerCustomizationKey];

Future<TestApp> _open(TestApp app, {String? stored, double scale = 1}) async {
  await app.seed(settings: {...onboarded, trackerCustomizationKey: ?stored});
  await app.start(textScale: scale);
  await app.open(Routes.trackers);
  return app;
}

Finder _button(String label) => find.bySemanticsLabel(label);

void main() {
  testApp('shows every section in the default order', (app) async {
    await _open(app);
    expect(find.text('Customize tracking'), findsOneWidget);
    expect(find.text('14 visible'), findsOneWidget);
    expect(find.text('Bleeding level and clots · 4 items'), findsOneWidget);
    expect(find.text('Free-form private context · 1 item'), findsOneWidget);
    var above = double.negativeInfinity;
    for (final section in trackerCatalog) {
      final top = app.tester.getTopLeft(find.text(section.label)).dy;
      expect(top, greaterThan(above));
      above = top;
    }
  });

  testApp('moves and hides sections and saves the original JSON', (app) async {
    await _open(app);
    await app.tap(_button('Move Period flow up'));
    await app.tap(_button('Move Notes down'));
    await app.tap(_button('Move Symptoms up'));
    await app.tap(_button('Move Mood down'));
    await app.tap(_button('Hide Discharge'));
    await app.tap(_button('Hide Notes'));
    await app.tap(_button('Show Notes'));
    expect(find.text('13 visible'), findsOneWidget);
    expect(await _stored(app), isNull);

    await app.tap(find.text('Save tracker layout'));
    final order = defaultTrackerOrder;
    order.setRange(0, 4, ['symptoms', 'flow', 'discharge', 'mood']);
    expect(
      await _stored(app),
      jsonEncode({
        'order': order,
        'hidden': ['discharge'],
      }),
    );
    expect(find.text('Customize tracking'), findsNothing);
  });

  testApp('loads the stored layout, restores it and keeps one visible', (
    app,
  ) async {
    final stored = jsonEncode({
      'order': ['notes', 'flow'],
      'hidden': [...defaultTrackerOrder.where((id) => id != 'flow')],
    });
    await _open(app, stored: stored);
    expect(find.text('1 visible'), findsOneWidget);
    expect(
      app.tester.getTopLeft(find.text('Notes')).dy,
      lessThan(app.tester.getTopLeft(find.text('Period flow')).dy),
    );
    await app.tap(_button('Hide Period flow'));
    expect(find.text('1 visible'), findsOneWidget);

    await app.tap(find.text('Restore default order'));
    expect(find.text('14 visible'), findsOneWidget);
    expect(await _stored(app), stored);
  });

  testApp('closing does not save, and bad JSON falls back', (app) async {
    await _open(app, stored: '{nope');
    expect(find.text('14 visible'), findsOneWidget);
    await app.tap(_button('Hide Mood'));
    await app.tap(_button('Close without saving'));
    expect(find.text('Customize tracking'), findsNothing);
    expect(await _stored(app), '{nope');
  });

  testApp('fits at double text size', (app) async {
    await _open(app, scale: 2);
    await app.tester.ensureVisible(find.text('Restore default order'));
    await app.settle();
    expect(app.tester.takeException(), isNull);
  });
}
