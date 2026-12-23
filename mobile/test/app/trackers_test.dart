import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/rows.dart';

import '../support/app.dart';
import '../support/contrast.dart';

Future<String?> _stored(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))![trackerCustomizationKey];

Future<TestApp> _open(
  TestApp app, {
  String? stored,
  double scale = 1,
  Map<String, String> settings = const {},
}) async {
  await app.seed(
    settings: {...onboarded, trackerCustomizationKey: ?stored, ...settings},
  );
  await app.start(textScale: scale);
  await app.open(Routes.trackers);
  return app;
}

Finder _button(String label) => find.bySemanticsLabel(label);

/// The switch row of a section.
Finder _row(String section) => find.widgetWithText(SwitchRow, section);

bool _on(TestApp app, String section) =>
    app.tester.widget<SwitchRow>(_row(section)).on;

Future<void> _ordering(TestApp app) => app.tap(find.text('Change order'));

Future<void> _switching(TestApp app) => app.tap(find.text('Show or hide'));

void main() {
  testApp('shows every section in the default order', (app) async {
    await _open(app);
    expect(find.text('What you log'), findsOneWidget);
    expect(find.text('14 of 14 shown'), findsOneWidget);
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
    await _ordering(app);
    await app.tap(_button('Move Period flow up'));
    await app.tap(_button('Move Notes down'));
    await app.tap(_button('Move Symptoms up'));
    await app.tap(_button('Move Mood down'));
    await _switching(app);
    await app.tap(_row('Discharge'));
    await app.tap(_row('Notes'));
    expect(_on(app, 'Notes'), isFalse);
    await app.tap(_row('Notes'));
    expect(_on(app, 'Notes'), isTrue);
    expect(find.text('13 of 14 shown'), findsOneWidget);
    expect(await _stored(app), isNull);

    await app.tap(find.text('Save'));
    final order = defaultTrackerOrder;
    order.setRange(0, 4, ['symptoms', 'flow', 'discharge', 'mood']);
    expect(
      await _stored(app),
      jsonEncode({
        'order': order,
        'hidden': ['discharge'],
      }),
    );
    expect(find.text('What you log'), findsNothing);
  });

  testApp('loads the stored layout, restores it and keeps one visible', (
    app,
  ) async {
    final stored = jsonEncode({
      'order': ['notes', 'flow'],
      'hidden': [...defaultTrackerOrder.where((id) => id != 'flow')],
    });
    await _open(app, stored: stored);
    expect(find.text('1 of 14 shown'), findsOneWidget);
    expect(
      app.tester.getTopLeft(find.text('Notes')).dy,
      lessThan(app.tester.getTopLeft(find.text('Period flow')).dy),
    );
    expect(find.text('At least one section stays on.'), findsOneWidget);
    await app.tap(_row('Period flow'));
    expect(find.text('1 of 14 shown'), findsOneWidget);

    await app.tap(find.text('Restore default order'));
    expect(find.text('14 of 14 shown'), findsOneWidget);
    expect(await _stored(app), stored);
  });

  testApp('closing does not save, and bad JSON falls back', (app) async {
    await _open(app, stored: '{nope');
    expect(find.text('14 of 14 shown'), findsOneWidget);
    await app.tap(_row('Mood'));
    await app.tap(_button('Close'));
    expect(find.text('What you log'), findsNothing);
    expect(await _stored(app), '{nope');
  });

  testApp('a partner can only read', (app) async {
    await _open(app, settings: {SK.partnerViewerMode: 'true'});
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Restore default order'), findsNothing);
    await app.tap(_row('Mood'));
    expect(_on(app, 'Mood'), isTrue);
    await _ordering(app);
    await app.tap(_button('Move Mood up'));
    expect(
      app.tester.getTopLeft(find.text('Symptoms')).dy,
      lessThan(app.tester.getTopLeft(find.text('Mood')).dy),
    );
    expect(await _stored(app), isNull);
  });

  testApp('says when the layout cannot be saved', (app) async {
    await _open(app);
    await app.tester.runAsync(app.store.close);
    await app.tap(find.text('Save'));
    expect(find.text('Not saved'), findsOneWidget);
    await app.tap(find.text('OK'));
    expect(find.text('What you log'), findsOneWidget);
  });

  for (final (name, brightness, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('narrow double text', Brightness.light, 2.0),
    ('dark narrow double text', Brightness.dark, 2.0),
  ]) {
    testApp('both views read well, $name', (app) async {
      app.tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(
        app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
      );
      await _open(app, scale: scale);
      if (scale > 1) {
        app.tester.view.physicalSize = const Size(320, 700);
        await app.settle();
      }
      void check() {
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
      }

      check();
      await _ordering(app);
      check();
    });
  }
}
