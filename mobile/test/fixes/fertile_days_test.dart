import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/summary_model.dart';

import '../support/app.dart';
import 'support.dart';

final _even = periods(['2026-05-06', '2026-06-03', '2026-07-01']);

void main() {
  test('13. the range follows the margin of the period estimate', () {
    for (final (conditions, start, end) in [
      // Next period 29 July, 5 days either way, 10 with PCOS.
      (<String>[], '2026-07-03', '2026-07-24'),
      (['pcos'], '2026-07-01', '2026-07-29'),
    ]) {
      final summary = SummaryModel(
        today: '2026-07-10',
        logs: _even,
        profile: profileWith({'conditions': conditions}),
      );
      final range = summary.model.forecast.fertileRange!;
      expect((range.start, range.end), (start, end));
      expect(
        range.start.compareTo(summary.cycleStart!),
        greaterThanOrEqualTo(0),
      );
      expect(summary.fertileWindow!.start, '2026-07-10');
    }
  });

  test('nothing hidden comes back as a range', () {
    final summary = SummaryModel(
      today: '2026-07-10',
      logs: _even,
      profile: profileWith({
        'reproductive': {'contraception': 'implant'},
      }),
    );
    expect(summary.model.forecast.fertileRange, isNull);
  });

  testApp('Summary, Calendar and Trying give the range in words', (app) async {
    await app.seed(
      settings: {...onboarded, SK.goal: 'ttc'},
      logs: [for (final log in _even) log.json],
    );
    await app.start();
    // Two completed cycles: the wide range, and never the narrow one.
    expect(find.textContaining('3–24 Jul', findRichText: true), findsOneWidget);
    expect(find.text('Still learning your cycle'), findsOneWidget);
    expect(find.textContaining('10–15', findRichText: true), findsNothing);
    await app.tap(find.text('Calendar'));
    expect(find.textContaining('from Jul 3 to Jul 24'), findsOneWidget);
    await app.open(Routes.ttc);
    expect(find.textContaining('from Jul 3 to Jul 24'), findsOneWidget);
  });

  testApp('a day just outside the six days is not called outside', (app) async {
    app.now = DateTime(2026, 7, 18, 10);
    await app.seed(
      settings: {...onboarded, SK.goal: 'ttc'},
      logs: [for (final log in _even) log.json],
    );
    await app.start();
    await app.open(Routes.ttc);
    expect(find.text('Within the wider estimate'), findsOneWidget);
  });

  group('14. a positive ovulation test', () {
    for (final (date, positive) in [
      ('2026-07-20', true),
      ('2026-07-18', true),
      ('2026-07-17', false),
    ]) {
      testApp('on $date, seen on 20 July', (app) async {
        app.now = DateTime(2026, 7, 20, 10);
        await app.seed(
          settings: {...onboarded, SK.goal: 'ttc'},
          logs: [
            for (final log in _even) log.json,
            {'date': date, 'opk': 'positive'},
          ],
        );
        await app.start();
        await app.open(Routes.ttc);
        expect(
          find.text('Positive test: higher-fertility estimate'),
          positive ? findsOneWidget : findsNothing,
        );
      });
    }
  });
}
