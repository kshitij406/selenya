import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/pregnancy_guide.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/components/safety_banner.dart';

import '../support/app.dart';

const _key = 'pregnancyChecklistCompleted';

final _settings = {
  ...onboarded,
  SK.goal: 'pregnancy',
  SK.pregnancyLMP: '2026-04-20',
};

Future<void> _open(TestApp app, {Map<String, String>? settings}) async {
  await app.seed(settings: settings ?? _settings);
  await app.start();
  await app.open(Routes.pregnancy);
}

Future<String?> _saved(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))![_key];

void main() {
  testApp('without a date it asks to check it', (app) async {
    await _open(app, settings: {...onboarded, SK.goal: 'pregnancy'});
    expect(find.text('Pregnancy'), findsOneWidget);
    expect(find.text('Check the pregnancy date'), findsOneWidget);
    expect(
      find.text(
        'The dating source is missing or outside the supported pregnancy '
        'window. Update it in pregnancy settings.',
      ),
      findsOneWidget,
    );
    await app.tap(find.bySemanticsLabel('Close'));
    expect(find.text('Check the pregnancy date'), findsNothing);
  });

  testApp('a date outside the pregnancy window asks to check it', (app) async {
    await _open(app, settings: {..._settings, SK.pregnancyLMP: '2025-01-01'});
    expect(find.text('Check the pregnancy date'), findsOneWidget);
  });

  testApp('this week shows the timeline and moves between weeks', (app) async {
    await _open(app);
    for (final text in [
      'Pregnancy guide',
      'Trimester 1',
      '12 weeks, 2 days.',
      'Estimated due date Monday, January 25 · 194 days on the calendar',
      'Last-period start: Apr 20 · Provisional until reviewed by your '
          'prenatal-care team',
      'Week 12',
      pregnancyWeekDetail(12).development,
      pregnancyWeekDetail(12).body,
      pregnancyWeekDetail(12).overview,
      pregnancyWeekDetail(12).focus,
      'Last-period start: Apr 20 · Educational only, not prenatal care',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byType(SafetyBanner), findsNothing);
    expect(find.text('Return to your current week'), findsNothing);

    await app.tap(find.bySemanticsLabel('Next week'));
    expect(find.text('Week 13'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Previous week'));
    await app.tap(find.bySemanticsLabel('Previous week'));
    expect(find.text('Week 11'), findsOneWidget);
    await app.tap(find.text('Return to your current week'));
    expect(find.text('Week 12'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await app.tap(find.bySemanticsLabel('Previous week'));
    }
    expect(find.text('Week 0'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Previous week'));
    expect(find.text('Week 0'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Close pregnancy guide'));
    expect(find.text('Pregnancy guide'), findsNothing);
  });

  testApp('a clinician due date is not called an estimate', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'pregnancy'});
    await app.tester.runAsync(
      () => app.store.putHealthProfile({
        'reproductive': {
          'pregnancyDating': {
            'method': 'clinician-edd',
            'inputDate': '2027-01-20',
            'authority': 'clinician-assigned',
          },
        },
      }),
    );
    await app.start();
    await app.open(Routes.pregnancy);
    expect(
      find.text('Due date Wednesday, January 20 · 189 days on the calendar'),
      findsOneWidget,
    );
    expect(
      find.text('Clinician-assigned due date: Jan 20 · Clinician assigned'),
      findsOneWidget,
    );
  });

  testApp('a warning sign logged today shows the safety notice', (app) async {
    await app.seed(
      settings: _settings,
      logs: [
        {
          'date': '2026-07-15',
          'safetyCheckIn': {'pregnancyVaginalBleeding': true},
        },
      ],
    );
    await app.start();
    await app.open(Routes.pregnancy);
    expect(find.byType(SafetyBanner), findsOneWidget);
  });

  testApp('checklist ticks are saved in the original format', (app) async {
    await _open(app);
    await app.tap(find.text('Checklist'));
    expect(find.text('0% complete'), findsOneWidget);
    for (final group in pregnancyChecklists) {
      expect(find.text(group.title), findsOneWidget);
      expect(find.text(group.weeks), findsOneWidget);
    }
    final first = find.text('Contact a prenatal-care professional');
    final second = find.text('Review screening choices');
    await app.tap(second);
    await app.tap(first);
    expect(find.text('13% complete'), findsOneWidget);
    expect(await _saved(app), '["screening-options","contact-care"]');
    await app.tap(second);
    expect(find.text('6% complete'), findsOneWidget);
    expect(await _saved(app), '["contact-care"]');
  });

  testApp('saved ticks are shown again and kept when one is added', (
    app,
  ) async {
    await _open(app, settings: {..._settings, _key: '["history"]'});
    await app.tap(find.text('Checklist'));
    expect(find.text('6% complete'), findsOneWidget);
    await app.tap(find.text('Review screening choices'));
    expect(find.text('13% complete'), findsOneWidget);
    expect(await _saved(app), '["history","screening-options"]');

    // On the next visit too.
    await app.tap(find.bySemanticsLabel('Close pregnancy guide'));
    await app.open(Routes.pregnancy);
    await app.tap(find.text('Checklist'));
    expect(find.text('13% complete'), findsOneWidget);
  });

  testApp('two quick ticks are both saved', (app) async {
    await _open(app);
    await app.tap(find.text('Checklist'));
    await app.tester.ensureVisible(find.text('Review screening choices'));
    await app.tester.pump(const Duration(milliseconds: 300));
    final others = find.text('Contact a prenatal-care professional');
    await app.tester.tap(find.text('Review screening choices'));
    await app.tester.ensureVisible(others);
    await app.tester.pump();
    await app.tester.tap(others);
    await app.settle();
    expect(await _saved(app), '["screening-options","contact-care"]');
  });

  testApp('a damaged or unknown saved tick breaks nothing', (app) async {
    await _open(app, settings: {..._settings, _key: 'not json'});
    await app.tap(find.text('Checklist'));
    expect(find.text('0% complete'), findsOneWidget);
    await app.tester.runAsync(
      () => app.store.setSetting(_key, '["history","from-the-future",3]'),
    );
    await app.settle();
    expect(find.text('6% complete'), findsOneWidget);
    await app.tap(find.text('Review screening choices'));
    expect(
      await _saved(app),
      '["history","from-the-future","screening-options"]',
    );
  });

  testApp('questions open and link to their sources', (app) async {
    await _open(app);
    await app.tap(find.text('Questions'));
    expect(find.text('Questions that deserve calm answers.'), findsOneWidget);
    final faq = pregnancyFaqs.first;
    final answer = find.textContaining(faq.answer, findRichText: true);
    expect(answer, findsNothing);
    await app.tap(find.text(faq.question));
    expect(answer, findsOneWidget);
    await app.tester.tapOnText(find.textRange.ofSubstring('Read source'));
    await app.settle();
    for (final source in pregnancySources) {
      await app.tap(find.text(source.label));
    }
    expect(app.device.opened, [
      Uri.parse(faq.sourceUrl),
      for (final source in pregnancySources) Uri.parse(source.url),
    ]);
    await app.tap(find.text(faq.question));
    expect(answer, findsNothing);
  });

  testApp('nothing overflows at double text size', (app) async {
    await app.seed(settings: _settings);
    await app.start(textScale: 2);
    await app.open(Routes.pregnancy);
    await app.tap(find.bySemanticsLabel('Next week'));
    expect(app.tester.takeException(), isNull);
    await app.tap(find.text('Checklist'));
    expect(app.tester.takeException(), isNull);
    await app.tap(find.text('Questions'));
    await app.tap(find.text(pregnancyFaqs.first.question));
    expect(app.tester.takeException(), isNull);
  });
}
