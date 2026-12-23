import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/contraception.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/ui/design/fields.dart';

import '../support/app.dart';
import '../support/contrast.dart';

Future<List<ContraceptionRegimen>> _saved(TestApp app) async =>
    (await app.tester.runAsync(app.store.contraceptionRegimens))!;

Future<TestApp> _open(
  TestApp app, {
  List<Map<String, Object?>> entries = const [],
  Map<String, String> settings = const {},
  double scale = 1,
}) async {
  await app.seed(settings: {...onboarded, ...settings});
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

class _Phone implements NotificationService {
  @override
  bool get available => true;
  @override
  Future<String> permission({bool request = false}) async => 'granted';
  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Stream<NotificationAction> get actions => const Stream.empty();
}

const _partner = {SK.partnerViewerMode: 'true'};

const _long = [
  {
    'method': 'barrier',
    'productName': 'A product with a very long name that wraps over lines',
    'startDate': '2026-06-01',
    'notes':
        'A long note about where it was fitted, who to call and what to ask '
        'at the next visit.',
  },
  ..._history,
];

/// The button at the top, or the one in the card while the list is empty.
Finder get _plus {
  final top = find.bySemanticsLabel('Add a method');
  return top.evaluate().isEmpty ? find.text('Add') : top;
}

final _add = find.text('Add');
Finder _field(String label) => find.descendant(
  of: find.widgetWithText(LabelField, label),
  matching: find.byType(TextField),
);
Finder get _product => _field('Product name (optional)');
Finder get _renewal => _field('Renewal interval, days (optional)');
Finder get _notes => _field('Notes (optional)');

String _text(TestApp app, Finder field) =>
    app.tester.widget<TextField>(field).controller!.text;

Future<void> _back(TestApp app) => app.tap(find.bySemanticsLabel('Back').last);

void main() {
  testApp('starts empty, and adding starts with the pill and today', (
    app,
  ) async {
    await _open(app);
    expect(
      find.text('No current method or medicine recorded.'),
      findsOneWidget,
    );
    expect(find.text('Before'), findsNothing);
    await app.tap(find.bySemanticsLabel('About this record'));
    expect(find.textContaining('Stored on this phone'), findsOneWidget);
    await app.tap(find.text('Close'));
    await app.settle();
    await app.tap(_plus);
    expect(find.text('Combined pill, patch, or ring'), findsOneWidget);
    expect(find.text('Jul 15, 2026'), findsOneWidget);
    expect(_text(app, _renewal), '28');
  });

  testApp('adds an entry, and the next one starts with empty fields', (
    app,
  ) async {
    await _open(app);
    await app.tap(_add);
    await app.tester.enterText(_product, '  Brand  ');
    await app.tester.enterText(_notes, ' evenings ');
    await app.tap(_add);

    final entry = (await _saved(app)).single;
    expect(entry.method, 'combined-pill-patch-ring');
    expect(entry.productName, 'Brand');
    expect(entry.startDate, '2026-07-15');
    expect(entry.renewalIntervalDays, 28);
    expect(entry.nextRenewalDate, '2026-08-12');
    expect(entry.notes, 'evenings');
    expect(entry.endDate, isNull);
    expect(find.text('Combined pill, patch, or ring'), findsOneWidget);
    expect(find.text('Brand'), findsOneWidget);
    expect(find.text('Since Jul 15, 2026'), findsOneWidget);
    expect(find.text('Aug 12, 2026'), findsOneWidget);
    expect(find.text('evenings'), findsOneWidget);

    await app.tap(_plus);
    expect(_text(app, _product), '');
    expect(_text(app, _notes), '');
    expect(_text(app, _renewal), '28');
  });

  testApp('the method sets the interval, and it can be left out', (app) async {
    await _open(app);
    await app.tap(_plus);
    Future<void> choose(String from, String to) async {
      await app.tap(find.text(from));
      expect(find.text('Unknown'), findsNothing);
      await app.tap(find.text(to).last);
    }

    await choose('Combined pill, patch, or ring', 'Injection');
    expect(_text(app, _renewal), '90');
    await choose('Injection', 'Implant');
    expect(_text(app, _renewal), '');
    expect(
      find.text('For example 28 for pill/patch/ring, 90 for injection.'),
      findsOneWidget,
    );
    await app.tap(_add);

    final entry = (await _saved(app)).single;
    expect(entry.method, 'implant');
    expect(entry.json.containsKey('renewalIntervalDays'), isFalse);
    expect(entry.json.containsKey('nextRenewalDate'), isFalse);
    expect(entry.json.containsKey('productName'), isFalse);
    expect(entry.json.containsKey('notes'), isFalse);
  });

  testApp('a start date is needed, and can be picked again', (app) async {
    await _open(app);
    await app.tap(_plus);
    await app.tap(find.bySemanticsLabel('Clear Start date'));
    await app.tap(_add);
    expect(find.text('Add a start date.'), findsOneWidget);
    expect(await _saved(app), isEmpty);

    await app.tap(find.text('Choose a date'));
    await app.tap(find.text('10'));
    await app.tap(find.text('OK'));
    await app.tester.enterText(_renewal, '0');
    await app.tap(_add);
    expect(find.text('Add a start date.'), findsNothing);
    expect(
      find.text('A renewal interval must be at least 1 day.'),
      findsOneWidget,
    );
    expect(await _saved(app), isEmpty);

    await app.tester.enterText(_renewal, '');
    await app.tap(_add);
    expect((await _saved(app)).single.startDate, '2026-07-10');
  });

  testApp('lists current and past entries, ends and deletes them', (app) async {
    await _open(app, entries: _history);
    expect(find.text('2 current in total'), findsOneWidget);
    expect(find.text('Injection'), findsOneWidget);
    expect(find.text('Depo'), findsOneWidget);
    expect(find.text('Since Jun 1, 2026'), findsOneWidget);
    expect(find.text('Aug 30, 2026'), findsOneWidget);
    expect(find.text('Left arm'), findsOneWidget);
    expect(find.text('Since Mar 5, 2026'), findsOneWidget);
    expect(find.text('Before'), findsOneWidget);
    expect(find.text('Jan 10, 2025 to Feb 20, 2026'), findsOneWidget);

    await app.tap(find.text('End or delete'));
    await app.tap(find.text('End'));
    expect(find.text('Jul 15, 2026'), findsOneWidget);
    expect(find.text('End'), findsNothing);
    final ended = (await _saved(app)).first;
    expect(ended.endDate, '2026-07-15');
    await _back(app);
    expect(find.text('Depo\nJun 1, 2026 to Jul 15, 2026'), findsOneWidget);
    expect(find.text('Also current'), findsNothing);

    await app.tap(find.text('End or delete'));
    await app.tap(find.text('Delete'));
    expect(
      find.text(
        'Implant will be removed from your history. If you '
        'stopped using it, choose End instead.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Cancel'));
    expect(await _saved(app), hasLength(3));
    await app.tap(find.text('Delete'));
    await app.tap(find.text('Delete').last);
    expect((await _saved(app)).map((e) => e.method), [
      'injection',
      'copper-iud',
    ]);
    // It comes back as it was, with its own id and dates.
    await app.tap(find.text('Undo'));
    expect(
      (await _saved(app)).firstWhere((e) => e.id == ended.id).json,
      ended.json,
    );
    await app.tap(find.text('End or delete'));
    await app.tap(find.text('Delete'));
    await app.tap(find.text('Delete').last);

    for (final name in ['Copper IUD', 'Injection']) {
      await app.tap(find.text(name));
      await app.tap(find.text('Delete'));
      await app.tap(find.text('Delete').last);
    }
    expect(await _saved(app), isEmpty);
    expect(find.text('Before'), findsNothing);
    await _back(app);
    expect(find.text('Medicine'), findsNothing);
  });

  testApp('says which reminders are on, and opens them', (app) async {
    await _open(app);
    expect(find.text('Not available in this version'), findsOneWidget);
    await app.tap(find.text('Reminders'));
    expect(find.text('Medicine'), findsNothing);
  });

  testApp('shows which of the two reminders are on', (app) async {
    app.notifications = _Phone();
    final reminders = serializeReminderPreferences(
      updateReminderPlan(
        defaultReminderPreferences(
          timeZone: 'Europe/London',
          startDate: '2026-07-01',
          permission: 'granted',
        ),
        'medication',
        enabled: true,
      ),
    );
    await _open(app, settings: {reminderSettingsKey: reminders});
    expect(find.text('Contraception off, medication on'), findsOneWidget);
  });

  testApp('says when an entry cannot be added', (app) async {
    await _open(app);
    await app.tap(_plus);
    await app.tester.runAsync(app.store.close);
    await app.tap(_add);
    expect(find.text('Not saved'), findsOneWidget);
    await app.tap(find.text('OK'));
    expect(find.text('Add a method'), findsOneWidget);
  });

  testApp('a partner can only read', (app) async {
    await _open(app, entries: _history, settings: _partner);
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    expect(_plus, findsNothing);
    expect(find.text('End or delete'), findsNothing);
    expect(find.text('Reminders'), findsNothing);
    await app.tap(find.text('Copper IUD'));
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Feb 20, 2026'), findsOneWidget);
  });

  for (final (name, brightness, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('narrow double text', Brightness.light, 2.0),
    ('dark narrow double text', Brightness.dark, 2.0),
  ]) {
    testApp('every page reads well, $name', (app) async {
      app.tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(
        app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
      );
      await _open(app, entries: _long, scale: scale);
      if (scale > 1) {
        app.tester.view.physicalSize = const Size(320, 700);
        await app.settle();
      }
      void check() {
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
      }

      check();
      await app.tap(find.text('End or delete'));
      check();
      await _back(app);
      await app.tap(_plus);
      check();
      await app.tap(find.text('Method'));
      check();
    });
  }
}
