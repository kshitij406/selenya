import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/cycle_forecast.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/domain/engine/perimenopause.dart';
import 'package:selenya/domain/engine/prediction_context.dart';
import 'package:selenya/domain/engine/pregnancy.dart';
import 'package:selenya/domain/engine/stats.dart';
import 'package:selenya/domain/engine/ttc.dart';
import 'package:selenya/domain/health_profile.dart';

import 'fixture_logs.dart';

/// Port of app/src/engine/estimateAudit.test.ts: every user-facing estimate
/// stays inside its documented bounds, over all generated histories.
void main() {
  void finite(Object? value, String path) {
    if (value is num) expect(value.isFinite, isTrue, reason: path);
    if (value is Map) {
      value.forEach((key, item) => finite(item, '$path.$key'));
    }
    if (value is Iterable) {
      for (final item in value) {
        finite(item, path);
      }
    }
  }

  final percent = inInclusiveRange(0, 100);
  final plausibleDay = anyOf(isNull, inInclusiveRange(1, maxPlausibleCycleDay));
  final profile = createDefaultHealthProfile('2026-07-26T12:00:00.000Z');

  for (final s in loadLogScenarios()) {
    test(s.name, () {
      final starts = s.periodStarts;
      final options = EngineOptions(baselineCycleLength: s.baselineCycleLength);
      final band = uncertaintyDays(starts);
      expect(averageCycleLength(starts), greaterThanOrEqualTo(0));
      expect(
        averageFollicularGrowthInDays(starts, s.ovulations),
        greaterThanOrEqualTo(0),
      );
      expect(band, inInclusiveRange(2, 14));
      expect(getCycleDay(starts, s.today, s.today), plausibleDay);
      final next = predictNextPeriod(s.input, options);
      expect(next == null || isForecastAnchorLive(next, s.today, band), isTrue);
      expect(
        recalibrateBaseline(28, [
          for (final cycle in completedCycles(starts)) cycle.length,
        ]),
        greaterThan(0),
      );
      final p = predict(s.input, options);
      finite(p.toJson(), 'predict');
      expect(p.cycleDay, plausibleDay);

      final forecast = buildCycleForecast(
        s.input,
        CycleForecastOptions(
          baselineCycleLength: s.baselineCycleLength,
          positiveOpkDates: [
            for (final log in s.logs)
              if (log.opk == 'positive') log.date,
          ],
          bbtShiftDates: s.ovulations,
        ),
      );
      final fp = forecast.prediction;
      final fd = forecast.diagnostics;
      finite(forecast.toJson(), 'forecast');
      expect(fp.cycleDay, plausibleDay);
      expect(fp.uncertaintyDays, inInclusiveRange(2, 14));
      expect(fp.averageCycleLength, anyOf(0, inInclusiveRange(15, 90)));
      if (fp.nextPeriodStart case final anchor?) {
        expect(
          isForecastAnchorLive(anchor, s.today, fp.uncertaintyDays),
          isTrue,
        );
        expect(
          anchor.compareTo(fd.periodWindow!.start),
          greaterThanOrEqualTo(0),
        );
        expect(anchor.compareTo(fd.periodWindow!.end), lessThanOrEqualTo(0));
      }
      for (final window in [
        fp.fertileWindow,
        fd.ovulationWindow,
        fd.fertileWindowRange,
      ]) {
        if (window != null) {
          expect(window.start.compareTo(window.end), lessThanOrEqualTo(0));
        }
      }
      expect(fd.includedCycleLengths, everyElement(inInclusiveRange(15, 90)));
      expect(fd.completedCycleCount, fd.includedCycleLengths.length);
      final last = starts.lastOrNull;
      if (last != null && daysBetween(last, s.today) > staleHistoryDays) {
        expect(fp.cycleDay, isNull);
        expect(fd.forecastAnchor == ForecastAnchor.none || fd.stale, isTrue);
      }

      expect(
        applyPredictionContext(
          fp,
          profile,
          completedCycles: fd.completedCycleCount,
          bbtShiftEstimateCount: s.ovulations.length,
          positiveOpkThisCycle: false,
        ).prediction.uncertaintyDays,
        inInclusiveRange(2, 14),
      );
      expect(
        periodTimingStatus(
          s.today,
          fp.nextPeriodStart,
          fp.uncertaintyDays,
        ).daysBeyondWindow,
        inInclusiveRange(0, lateForecastGraceDays),
      );

      for (final window in [6, 12]) {
        final stats = cycleWindowStatistics(starts, window);
        finite(stats.toJson(), 'window');
        expect(stats.sampleSize, lessThanOrEqualTo(window));
        if (stats.averageDays case final average?) {
          expect(stats.rangeDays, stats.longestDays! - stats.shortestDays!);
          expect(
            average,
            inInclusiveRange(
              stats.shortestDays! - 0.05,
              stats.longestDays! + 0.05,
            ),
          );
        }
      }
      for (final episode in bleedingTrend(s.logs).episodes) {
        expect(episode.days, greaterThanOrEqualTo(1));
        expect(
          episode.heavyOrClotDays,
          lessThanOrEqualTo(episode.knownFlowDays),
        );
      }
      final completeness = trackingCompleteness(s.logs, s.today);
      expect(completeness.entryCoveragePercent, percent);
      expect(completeness.completeCoveragePercent, percent);
      expect(irregularity(starts).rangeDays, greaterThanOrEqualTo(0));
      expect(
        periSeverityScore(s.logs, ['Cramps', 'Bloating']),
        inInclusiveRange(0, 10),
      );

      final overview = buildTtcOverview(s.today, fp, s.logs);
      finite(overview.toJson(), 'ttc');
      expect(
        (overview.day.relativeDay ?? 0).abs(),
        lessThanOrEqualTo(maxPlausibleCycleDay),
      );
      expect(overview.fertileWindowSexDays, inInclusiveRange(0, 6));
      expect(overview.prenatalVitaminDaysLast14, inInclusiveRange(0, 14));
      expect(overview.bbt.readingsLast30Days, inInclusiveRange(0, 30));
      final suggested = overview.testPlan.suggestedDate;
      expect(
        suggested == null ||
            isForecastAnchorLive(suggested, s.today, fp.uncertaintyDays),
        isTrue,
      );

      for (final window in periMonthlyTimeline(s.logs, s.today)) {
        expect(window.score, percent);
        expect(window.trackingCoverage, percent);
        expect(window.domains.map((d) => d.score), everyElement(percent));
      }
      for (final pattern in analyzePatterns(s.logs, starts)) {
        final range = pattern.evidence.cycleDayRange;
        if (range != null) {
          expect(range.start, inInclusiveRange(1, range.end));
        }
      }
      finite(buildCycleReport(s.logs, starts, s.today).toJson(), 'report');

      if (last != null && last.compareTo(s.today) <= 0) {
        final timeline = pregnancyTimeline(
          resolvePregnancyDating(
            PregnancyDatingInput(method: 'lmp', date: last),
          ),
          s.today,
        );
        if (timeline != null) {
          expect(timeline.week, inInclusiveRange(0, 45));
          expect(timeline.dayOfWeek, inInclusiveRange(0, 6));
          expect(timeline.daysRemaining, greaterThanOrEqualTo(0));
        }
      }
    });
  }

  test('a ten-month-old period start gives no current cycle day', () {
    const today = '2026-07-26';
    const start = '2025-09-20';
    final forecast = buildCycleForecast(
      const EngineInput(periodStarts: [start], ovulations: [], today: today),
      const CycleForecastOptions(baselineCycleLength: 28),
    );
    expect(daysBetween(start, today), 309);
    expect(forecast.prediction.cycleDay, isNull);
    expect(forecast.diagnostics.stale, isTrue);
    expect(forecast.prediction.nextPeriodStart, isNull);
  });
}
