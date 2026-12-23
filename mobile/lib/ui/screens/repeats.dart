// Every pattern, and one page for each that says why it appeared.
import 'package:material_ui/material_ui.dart';

import '../../domain/engine/patterns.dart';
import '../design/grow_route.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import 'cycle_details.dart';

String confidenceText(PatternConfidence confidence) => switch (confidence) {
  PatternConfidence.early => 'Based on a few entries',
  PatternConfidence.developing => 'Based on several entries',
  PatternConfidence.established => 'Based on many entries',
};

void openPattern(BuildContext context, PatternInsight pattern) =>
    Navigator.of(context)
        .push(GrowRoute<void>(builder: (_) => PatternScreen(pattern)));

class PatternRow extends StatelessWidget {
  const PatternRow(this.pattern, {super.key});
  final PatternInsight pattern;

  @override
  Widget build(BuildContext context) => CardRow(
    title: pattern.title,
    text: confidenceText(pattern.confidence),
    glyph: signalGlyph(pattern.signal),
    tone: signalTone(pattern.signal),
    onTap: () => openPattern(context, pattern),
  );
}

class RepeatsScreen extends StatelessWidget {
  const RepeatsScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'What repeats',
    counted: (data) => data.report.methodology,
    content: (context, data) {
      final patterns = data.report.patterns;
      if (patterns.isEmpty) {
        return const [
          NoticeCard(
            title: 'No repeatable pattern yet',
            text:
                'Patterns need at least three entries across two completed '
                'cycles. Selenya does not turn one unusual day into a '
                'conclusion.',
            glyph: Glyphs.cycles,
          ),
        ];
      }
      return [
        RowsCard(
          title: '${patterns.length} found',
          rows: [for (final pattern in patterns) PatternRow(pattern)],
        ),
      ];
    },
  );
}

class PatternScreen extends StatelessWidget {
  const PatternScreen(this.pattern, {super.key});
  final PatternInsight pattern;

  @override
  Widget build(BuildContext context) => SubScreen(
    title: pattern.title,
    wraps: true,
    children: [
      DesignCard(child: Text(pattern.summary)),
      RowsCard(
        rows: [
          TextRow(title: 'Why this appeared', text: pattern.explanation),
          TextRow(
            title: 'Confidence',
            text:
                '${confidenceText(pattern.confidence)}. Counted '
                '${counted(pattern.evidence.occurrences, 'time')} across '
                '${counted(pattern.evidence.cyclesObserved, 'cycle')}.',
          ),
        ],
      ),
      const NoticeCard(
        title: 'Association only',
        text:
            'This describes your entries. It does not establish a cause or '
            'diagnose a condition.',
      ),
    ],
  );
}
