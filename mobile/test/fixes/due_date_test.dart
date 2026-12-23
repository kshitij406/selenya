import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/engine/pregnancy.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/domain/widget_snapshot.dart';
import 'package:selenya/ui/design/summary_modes.dart';

import '../support/app.dart';

void main() {
  test('22. after the due date the days count on', () {
    String on(String today) => dueDateDistance(
      pregnancyTimeline(
        resolvePregnancyDating(
          const PregnancyDatingInput(
            method: 'clinician-edd',
            date: '2026-07-15',
          ),
        ),
        today,
      )!,
    );
    expect(on('2026-07-13'), '2 days to your due date');
    expect(on('2026-07-14'), '1 day to your due date');
    expect(on('2026-07-15'), 'Today is your due date');
    expect(on('2026-07-16'), '1 day past your due date');
    expect(on('2026-08-05'), '21 days past your due date');
  });

  testApp('Summary, Pregnancy and the widget say so', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.goal: 'pregnancy',
        SK.pregnancyLMP: '2025-10-03',
      },
    );
    await app.start();
    expect(find.text('5 days past your estimated due date'), findsOneWidget);
    expect(find.text(pastDueDateText), findsOneWidget);
    await app.open(Routes.pregnancy);
    expect(find.text('5 days past your estimated due date'), findsWidgets);
    final timeline = pregnancyTimeline(
      resolvePregnancyDating(
        const PregnancyDatingInput(method: 'lmp', date: '2025-10-03'),
      ),
      '2026-07-09',
    );
    final widget = pregnancyWidgetSnapshot(
      timeline,
      '2026-07-09',
      DateTime.utc(2026, 7, 9),
    );
    expect(widget.detail, startsWith('1 day to your estimated due date'));
    expect(
      widget.days['2026-07-12']!.$2,
      startsWith('2 days past your estimated due date'),
    );
  });
}
