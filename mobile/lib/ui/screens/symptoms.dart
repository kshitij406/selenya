// What was logged most, what often shares a day, and in which phase.
import 'package:material_ui/material_ui.dart';

import '../../domain/engine/patterns.dart';
import '../../domain/engine/stats.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import 'cycle_details.dart';
import 'repeats.dart';

class SymptomsScreen extends StatelessWidget {
  const SymptomsScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Symptoms',
    counted: (data) =>
        'Each symptom, mood or event counts once for every day it was '
        'logged.',
    content: (context, data) {
      // Every signal, not only the report's first eight.
      final signals = symptomFrequency(data.logs);
      if (signals.isEmpty) {
        return const [
          NoticeCard(
            title: 'Nothing logged yet',
            text:
                'Symptoms, moods, and events will appear here after you log '
                'them.',
            glyph: Glyphs.cramps,
          ),
        ];
      }
      final together = [
        for (final pattern in data.report.patterns)
          if (pattern.kind == PatternKind.coOccurrence) pattern,
      ];
      return [
        DesignCard(
          title: 'Most logged',
          rowsFirst: true,
          rowsLast: true,
          trailing: 'all time',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final signal in signals)
                AmountRow(
                  title: signal.name,
                  amount: counted(signal.count, 'day'),
                  share: signal.count / signals.first.count,
                  tone: signalTone(signal.name),
                ),
            ],
          ),
        ),
        if (together.isNotEmpty)
          RowsCard(
            title: 'Logged together',
            rows: [for (final pattern in together) PatternRow(pattern)],
          ),
      ];
    },
  );
}

class SymptomsByPhaseScreen extends StatelessWidget {
  const SymptomsByPhaseScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Symptoms by phase',
    counted: (data) =>
        'Unlogged and partial days are excluded. These are associations in '
        'your entries. They do not show that a phase caused a symptom and '
        'they do not diagnose a condition.',
    content: (context, data) {
      final summaries = data.report.symptomPhaseSummaries;
      final complete = data.report.completeness.completeCheckInDays;
      return [
        if (summaries.isEmpty)
          const NoticeCard(
            title: 'No comparable phase summary yet',
            text:
                'Mark check-ins complete so an unlogged day is never treated '
                'as symptom-free.',
            glyph: Glyphs.done,
          )
        else
          DesignCard(
            title: 'Complete check-ins only',
            rowsFirst: true,
            rowsLast: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final summary in summaries)
                  AmountRow(
                    title: summary.signal,
                    text:
                        '${_phase(summary.phase)} · '
                        '${counted(summary.cyclesObserved, 'cycle')}',
                    amount:
                        '${summary.occurrences} of '
                        '${summary.completedCheckInsInPhase} check-ins',
                    share: summary.rate,
                    tone: signalTone(summary.signal),
                  ),
              ],
            ),
          ),
        DesignCard(
          title: 'Marked complete',
          glyph: Glyphs.done,
          child: BigNumber(
            '$complete',
            unit: complete == 1 ? 'check-in' : 'check-ins',
            note: 'in the last 90 days',
          ),
        ),
      ];
    },
  );

  static String _phase(CyclePhase phase) =>
      '${phase.label[0].toUpperCase()}${phase.label.substring(1)}';
}
