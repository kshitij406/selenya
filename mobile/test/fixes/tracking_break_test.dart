import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/domain/engine/stats.dart';

import '../support/app.dart';
import 'support.dart';

/// Three periods, a pregnancy, then four more.
final _starts = [...every('2025-01-01', 28, 3), ...every('2026-04-08', 28, 4)];

void main() {
  test('6. a pregnancy or a break is not a cycle in the statistics', () {
    final report = buildCycleReport(periods(_starts), _starts, '2026-07-15');
    expect(report.sixCycles.averageDays, 28);
    expect(report.sixCycles.rangeDays, 0);
    expect(report.averageCycleDays, 28);
    expect(report.longestCycleDays, 28);
    expect(report.completedCycleCount, 5);
    expect(report.leftOutGaps, [406]);
    expect(irregularity(_starts).classification, 'regular');
  });

  testApp('the doctor summary says how many gaps it left out', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        for (final log in periods(['2026-01-20', '2026-02-17', '2026-07-01']))
          log.json,
      ],
    );
    await app.start();
    await app.open(Routes.doctorReport);
    expect(
      find.textContaining('the longest 134 days', findRichText: true),
      findsOneWidget,
    );
  });
}
