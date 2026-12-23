import 'package:material_ui/material_ui.dart';

import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../design/card.dart';
import '../design/day_strip.dart';
import '../design/glyphs.dart';
import 'cycle_details.dart';

class CompletenessScreen extends StatelessWidget {
  const CompletenessScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Data completeness',
    content: (context, data) {
      final counts = data.report.completeness;
      // The same days the report counts, the oldest first.
      final from = addDays(data.summary.today, 1 - counts.windowDays);
      final logs = {for (final log in data.logs) log.date: log};
      final days = [
        for (var i = 0; i < counts.windowDays; i++) logs[addDays(from, i)],
      ];
      return [
        DesignCard(
          title: 'Marked complete',
          glyph: Glyphs.done,
          trailing: 'last ${counts.windowDays} days',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              BigNumber(
                '${counts.completeCoveragePercent}%',
                size: 44,
                unit: 'complete',
                note: counted(counts.completeCheckInDays, 'complete check-in'),
              ),
              DayStrip([
                for (final log in days) log?.checkInComplete == true,
              ], perRow: 30),
            ],
          ),
        ),
        DesignCard(
          title: 'Any entry',
          glyph: Glyphs.edit,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              BigNumber(
                '${counts.entryCoveragePercent}%',
                note: counted(
                  counts.daysWithAnyEntry,
                  'day with any entry',
                  'days with any entry',
                ),
              ),
              DayStrip([
                for (final log in days) log != null && dailyLogHasEntry(log),
              ], perRow: 30),
            ],
          ),
        ),
        CountedNote(counts.methodology),
      ];
    },
  );
}
