import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/pregnancy_guide.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/safety_check.dart';
import 'package:selenya/ui/design/week_ring.dart';
import 'package:selenya/ui/screens/log.dart';
import 'package:selenya/ui/screens/pregnancy.dart';
import 'package:selenya/ui/screens/pregnancy_dates.dart';

import '../support/app.dart';
import '../support/contrast.dart';

const _key = 'pregnancyChecklistCompleted';

const _emergency =
    'Bleeding heavier than spotting, severe persistent belly pain, trouble '
    'breathing, fainting, fluid leaking, or a noticeable reduction in baby '
    'movement can need immediate care. Contact emergency services or your '
    'maternity team; do not wait for an app.';

final _settings = {
  ...onboarded,
  SK.goal: 'pregnancy',
  SK.pregnancyLMP: '2026-04-20',
};
final _noDate = {...onboarded, SK.goal: 'pregnancy'};
final _partner = {..._settings, SK.partnerViewerMode: 'true'};

Future<void> _open(TestApp app, {Map<String, String>? settings}) async {
  await app.seed(settings: settings ?? _settings);
  await app.start();
  await app.open(Routes.pregnancy);
}

Future<String?> _saved(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))![_key];

Future<Map<String, Object?>?> _dating(TestApp app) async =>
    (await app.tester.runAsync(app.store.healthProfile))!
        .reproductive
        .pregnancyDating;

Future<String?> _lmp(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))![SK.pregnancyLMP];

Finder _back() => find.bySemanticsLabel('Back');

void main() {
  testApp('without a date it offers to set one', (app) async {
    await _open(app, settings: _noDate);
    expect(find.text('Check the pregnancy date'), findsOneWidget);
    expect(find.byType(WeekRing), findsNothing);
    expect(find.text('Feeling unwell or unsafe?'), findsOneWidget);
    await app.tap(find.text('Set the date'));
    expect(find.byType(PregnancyDatesScreen), findsOneWidget);
    await app.tap(_back());
    await app.tap(_back());
    expect(find.byType(PregnancyScreen), findsNothing);
  });

  testApp('a date outside the pregnancy window asks to check it', (app) async {
    await _open(app, settings: {..._settings, SK.pregnancyLMP: '2025-01-01'});
    expect(find.text('Check the pregnancy date'), findsOneWidget);
  });

  testApp('the week view shows the timeline and moves between weeks', (
    app,
  ) async {
    await _open(app);
    final week = pregnancyWeekDetail(12);
    for (final text in [
      'Pregnancy',
      'First trimester',
      '12',
      'weeks, 2 days',
      'Estimated due date\nJanuary 25',
      '194 days to your estimated due date',
      'Last-period start: Apr 20 · Provisional until reviewed by your '
          'prenatal-care team',
      week.development,
      week.body,
      week.focus,
      'This week',
      _emergency,
      'Educational only, not prenatal care',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining(week.overview), findsOneWidget);
    expect(find.textContaining('care team’s dates'), findsOneWidget);
    expect(find.byType(SafetyNotice), findsNothing);
    expect(find.text('Return to your current week'), findsNothing);

    await app.tap(find.bySemanticsLabel('Next week'));
    expect(find.text('Week 13'), findsWidgets);
    expect(find.text('Focus for week 13'), findsOneWidget);
    // The ring keeps to today.
    expect(find.text('weeks, 2 days'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Previous week'));
    await app.tap(find.bySemanticsLabel('Previous week'));
    expect(find.text('Week 11'), findsWidgets);
    await app.tap(find.text('Return to your current week'));
    expect(find.text('Week 12'), findsWidgets);
    for (var i = 0; i < 13; i++) {
      await app.tap(find.bySemanticsLabel('Previous week'));
    }
    expect(find.text('Week 0'), findsWidgets);
    expect(find.text(_emergency), findsOneWidget);
  });

  testApp('week 0 counts from the first day', (app) async {
    await _open(app, settings: {..._settings, SK.pregnancyLMP: '2026-07-14'});
    expect(find.text('0'), findsOneWidget);
    expect(find.text('weeks, 1 day'), findsOneWidget);
    expect(find.text('First trimester'), findsOneWidget);
    expect(find.text('279 days to your estimated due date'), findsOneWidget);
  });

  for (final (lmp, weeks, shown, past) in [
    ('2025-10-01', '41', 41, 7),
    ('2025-09-17', '43', 42, 21),
  ]) {
    testApp('past 40 weeks, at week $weeks', (app) async {
      await _open(app, settings: {..._settings, SK.pregnancyLMP: lmp});
      expect(find.text(weeks), findsOneWidget);
      expect(find.text('Third trimester'), findsOneWidget);
      expect(
        find.text('$past days past your estimated due date'),
        findsOneWidget,
      );
      expect(find.text('Week $shown'), findsWidgets);
      expect(find.text(pregnancyWeekDetail(shown).focus), findsOneWidget);
      expect(find.text('Return to your current week'), findsNothing);
      expect(app.tester.widget<WeekRing>(find.byType(WeekRing)).weeks, 40);
    });
  }

  testApp('a clinician due date is not called an estimate', (app) async {
    await app.seed(settings: _noDate);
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
    expect(find.text('Due January 20'), findsOneWidget);
    expect(find.text('189 days to your due date'), findsOneWidget);
    expect(
      find.text('Clinician-assigned due date: Jan 20 · Clinician assigned'),
      findsOneWidget,
    );
    await app.tap(find.text('Dates'));
    expect(find.text('Clinician assigned'), findsOneWidget);
  });

  testApp('a warning sign logged today shows the safety notice first', (
    app,
  ) async {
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
    expect(
      app.tester.getTopLeft(find.byType(SafetyNotice)).dy,
      lessThan(
        app.tester.getTopLeft(find.text('Feeling unwell or unsafe?')).dy,
      ),
    );
  });

  testApp('the safety row opens Log at the safety questions', (app) async {
    await _open(app);
    await app.tap(find.text('Feeling unwell or unsafe?'));
    expect(app.tester.widget<LogPage>(find.byType(LogPage)).openSafety, isTrue);
    expect(find.text('Any of these right now?'), findsOneWidget);
  });

  testApp('checklist ticks are saved in the original format', (app) async {
    await _open(app);
    await app.tap(find.text('To do'));
    expect(find.text('0 of 16 done'), findsOneWidget);
    for (final group in pregnancyChecklists) {
      expect(find.text(group.title), findsWidgets);
      expect(find.text(group.weeks), findsOneWidget);
    }
    final first = find.text('Contact a prenatal-care professional');
    final second = find.text('Review screening choices');
    await app.tap(second);
    await app.tap(first);
    expect(find.text('2 of 16 done'), findsOneWidget);
    expect(await _saved(app), '["screening-options","contact-care"]');
    await app.tap(second);
    expect(find.text('1 of 16 done'), findsOneWidget);
    expect(await _saved(app), '["contact-care"]');
  });

  testApp('saved ticks are shown again and kept when one is added', (
    app,
  ) async {
    await _open(app, settings: {..._settings, _key: '["history"]'});
    await app.tap(find.text('To do'));
    expect(find.text('1 of 16 done'), findsOneWidget);
    await app.tap(find.text('Review screening choices'));
    expect(find.text('2 of 16 done'), findsOneWidget);
    expect(await _saved(app), '["history","screening-options"]');

    // On the next visit too.
    await app.tap(_back());
    await app.open(Routes.pregnancy);
    await app.tap(find.text('To do'));
    expect(find.text('2 of 16 done'), findsOneWidget);
  });

  testApp('two quick ticks are both saved', (app) async {
    await _open(app);
    await app.tap(find.text('To do'));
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
    await app.tap(find.text('To do'));
    expect(find.text('0 of 16 done'), findsOneWidget);
    await app.tester.runAsync(
      () => app.store.setSetting(_key, '["history","from-the-future",3]'),
    );
    await app.settle();
    expect(find.text('1 of 16 done'), findsOneWidget);
    await app.tap(find.text('Review screening choices'));
    expect(
      await _saved(app),
      '["history","from-the-future","screening-options"]',
    );
  });

  testApp('questions open and link to their sources', (app) async {
    await _open(app);
    await app.tap(find.text('To ask'));
    final faq = pregnancyFaqs.first;
    expect(find.text(faq.answer), findsNothing);
    await app.tap(find.text(faq.question));
    expect(find.text(faq.answer), findsOneWidget);
    await app.tap(find.text('Read source'));
    await app.tap(_back());
    expect(find.text(faq.answer), findsNothing);
    for (final source in pregnancySources) {
      await app.tap(find.text(source.label));
    }
    expect(app.device.opened, [
      Uri.parse(faq.sourceUrl),
      for (final source in pregnancySources) Uri.parse(source.url),
    ]);
  });

  testApp('a new date is saved, shown as provisional, and can be cleared', (
    app,
  ) async {
    await _open(app, settings: _noDate);
    await app.tap(find.text('Set the date'));
    // Nothing to save yet.
    await app.tap(find.text('Update pregnancy timeline'));
    expect(await _dating(app), isNull);
    await app.tap(find.text('Choose a date'));
    await app.tap(find.text('1'));
    await app.tap(find.text('OK'));
    await app.tap(find.text('Update pregnancy timeline'));
    expect(
      find.text('Pregnancy timeline updated with a provisional estimate.'),
      findsOneWidget,
    );
    expect((await _dating(app))!['inputDate'], '2026-07-01');
    expect(await _lmp(app), '2026-07-01');
    expect(find.text('Provisional estimate'), findsOneWidget);
    await app.tap(_back());
    expect(find.text('weeks, 0 days'), findsOneWidget);

    await app.tap(find.text('Dates'));
    await app.tap(find.bySemanticsLabel('Clear date'));
    expect((await _dating(app))!['inputDate'], '2026-07-01');
    await app.tap(find.text('Update pregnancy timeline'));
    expect(find.text('Pregnancy dating source cleared.'), findsOneWidget);
    expect(await _dating(app), isNull);
    expect(await _lmp(app), isNull);
    await app.tap(_back());
    expect(find.text('Check the pregnancy date'), findsOneWidget);
  });

  testApp('a clinician due date replaces the last-period date', (app) async {
    await _open(app);
    await app.tap(find.text('Dates'));
    await app.tap(find.text('Due date assigned by my clinician'));
    // Looking at another source must not offer to wipe the saved one.
    await app.tap(find.text('Update pregnancy timeline'));
    expect(await _lmp(app), '2026-04-20');
    await app.tap(find.text('Choose a date'));
    await app.tap(find.text('20').first);
    await app.tap(find.text('OK'));
    await app.tap(find.text('Update pregnancy timeline'));
    expect(
      find.text(
        'Pregnancy timeline updated with the clinician-assigned due date.',
      ),
      findsOneWidget,
    );
    final dating = (await _dating(app))!;
    expect(dating['method'], 'clinician-edd');
    expect(dating['inputDate'], '2026-07-20');
    expect(await _lmp(app), isNull);
    expect(find.text('Clinician assigned'), findsOneWidget);
  });

  testApp('a save that fails says so', (app) async {
    await _open(app);
    await app.tap(find.text('Dates'));
    unawaited(app.store.close());
    await app.settle();
    await app.tap(find.text('Update pregnancy timeline'));
    expect(
      find.text('The pregnancy timeline could not be updated.'),
      findsOneWidget,
    );
  });

  testApp('a partner view can only be read', (app) async {
    await _open(app, settings: _partner);
    expect(find.text('Feeling unwell or unsafe?'), findsNothing);
    await app.tap(find.text('To do'));
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    await app.tap(find.text('Review screening choices'));
    expect(await _saved(app), isNull);

    await app.tap(find.text('Dates'));
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    expect(find.text('Update pregnancy timeline'), findsNothing);
    expect(find.text('Due date assigned by my clinician'), findsNothing);
    expect(find.bySemanticsLabel('Clear date'), findsNothing);
    await app.tap(find.text('First day of last period'));
    expect(find.text('OK'), findsNothing);
  });

  testApp('a partner view without a date has no button', (app) async {
    await _open(app, settings: {..._noDate, SK.partnerViewerMode: 'true'});
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    expect(find.text('Set the date'), findsNothing);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final scale in [1.0, 2.0]) {
      testApp('readable in $mode at text size $scale', (app) async {
        if (dark) {
          app.tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await app.seed(
          settings: _settings,
          logs: [
            {
              'date': '2026-07-15',
              'safetyCheckIn': {'pregnancyVaginalBleeding': true},
            },
          ],
        );
        await app.start(textScale: scale);
        if (scale == 2) app.tester.view.physicalSize = const Size(320, 700);
        await app.open(Routes.pregnancy);
        void check() {
          expect(app.tester.takeException(), isNull);
          expect(unreadableTexts(app.tester), isEmpty);
        }

        check();
        await app.tap(find.bySemanticsLabel('Next week'));
        check();
        await app.tap(find.text('To do'));
        await app.tap(find.text('Review screening choices'));
        check();
        await app.tap(find.text('To ask'));
        check();
        await app.tap(find.text(pregnancyFaqs.first.question));
        check();
        await app.tap(_back().last);
        await app.tap(find.widgetWithText(CardRow, 'Dates'));
        check();
        await app.tap(find.bySemanticsLabel('Clear date'));
        check();
      });
    }
  }
}
