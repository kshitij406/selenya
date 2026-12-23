// The parts of Summary that depend on what the app is used for: a pregnancy,
// trying to conceive, perimenopause, a partner's phone, and after a loss.
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart' show Routes;
import '../../domain/engine/pregnancy.dart';
import '../../domain/content/pregnancy_guide.dart';
import '../../domain/dates.dart';
import '../../domain/widget_snapshot.dart'
    show dueDistance, pregnancyDatingStatus;
import '../screens/today_model.dart';
import 'buttons.dart';
import 'card.dart';
import 'glyphs.dart';
import 'summary_model.dart';
import 'tokens.dart';

Widget partnerNotice(String label) => NoticeCard(
  title: 'Viewing $label cycle · read-only',
  text: 'Logging happens on their device. Partner sharing is not available in this version, so new entries from their device will not appear here.',
  glyph: Glyphs.partner,
);

/// Every article, the search in them and the assistant.
Widget libraryCard(ValueChanged<String> onOpen) => DesignCard(
  child: CardRow(
    title: 'All articles and assistant',
    text: 'Read, search or ask a question.',
    glyph: Glyphs.search,
    onTap: () => onOpen(Routes.insights),
  ),
);

/// The article that suits the day.
Widget readingCard(TodayModel model, ValueChanged<String> onOpen) {
  final peri = model.goal == 'peri';
  final (title, text, slug) = model.fertileSoon
      ? (
          'Understand your fertile window',
          'Spot the signals that can add context to a calendar estimate.',
          'fertile-window',
        )
      : peri
      ? (
          'Understand midlife changes',
          'Track changes month to month without turning a pattern into a diagnosis.',
          'peri-what-is',
        )
      : (
          'For this part of your cycle',
          'Learn what may be changing, and what can vary from person to person.',
          'cycle-phases',
        );
  return DesignCard(
    child: CardRow(
      title: title,
      text: text,
      glyph: Glyphs.article,
      onTap: () => onOpen(Routes.article(slug)),
    ),
  );
}

Widget tryingCard(ValueChanged<String> onOpen) => DesignCard(
  child: CardRow(
    title: 'Trying to conceive',
    text: 'Logging discharge, ovulation tests, and temperature can add useful context.',
    glyph: Glyphs.conceive,
    tone: Tone.fertile,
    onTap: () => onOpen(Routes.ttc),
  ),
);

Widget periCard(int score, ValueChanged<String> onOpen) => DesignCard(
  title: 'Your monthly symptom summary',
  glyph: Glyphs.perimenopause,
  tone: Tone.body,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BigNumber('$score', unit: 'of 100'),
      CardRow(
        title: score == 0
            ? 'Ready for your first check-in'
            : 'Your recent pattern is ready to review',
        text: 'Calculated only from symptoms you chose to record',
        glyph: Glyphs.report,
        onTap: () => onOpen(Routes.perimenopause),
      ),
    ],
  ),
);

List<Widget> pregnancyCards(
  BuildContext context,
  SummaryModel summary, {
  required bool readOnly,
  required ValueChanged<String> onOpen,
  required VoidCallback onLog,
  required VoidCallback onSettings,
}) {
  final pregnancy = summary.model.pregnancy;
  final locale = Localizations.localeOf(context).toString();
  final signals = loggedSignals(summary.model.log);
  final log = readOnly
      ? null
      : PillButton(
          'Log today',
          glyph: Glyphs.plus,
          look: ButtonLook.plain,
          onTap: onLog,
        );
  final today = DesignCard(
    title: 'Your daily log',
    glyph: Glyphs.edit,
    child: BigNumber(
      signals.count > 0 ? '${signals.count}' : 'None',
      unit: signals.count > 0 ? 'logged' : null,
      note: signals.detail,
    ),
  );
  if (pregnancy == null) {
    return [
      DesignCard(
        child: CardRow(
          title: 'Your pregnancy',
          text:
              'Add or check your pregnancy date in You to see your progress. '
              'Weeks are shown until 21 days after the due date.',
          glyph: Glyphs.pregnancy,
          onTap: onSettings,
        ),
      ),
      today,
      ?log,
      const SectionTitle('Read more'),
    ];
  }
  final basis =
      'Based on ${pregnancyDatingLabels[pregnancy.dating.method]} · '
      '${pregnancyDatingStatus(pregnancy.dating)}';
  final soft = TypeScale.small.copyWith(color: Palette.of(context).soft);
  return [
    DesignCard(
      title: 'Your pregnancy',
      glyph: Glyphs.pregnancy,
      trailing: 'Trimester ${pregnancy.trimester}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          BigNumber(
            '${pregnancy.week}',
            size: 45,
            unit:
                'weeks, ${pregnancy.dayOfWeek} '
                '${pregnancy.dayOfWeek == 1 ? 'day' : 'days'}',
          ),
          WeekBar(week: pregnancy.week),
          Text(basis, style: soft),
          if (pregnancy.daysPast > 0) const Text(pastDueDateText),
          ?log,
        ],
      ),
    ),
    CardPair(
      DesignCard(
        title: 'Due date',
        glyph: Glyphs.calendar,
        child: BigNumber(
          formatShort(pregnancy.estimatedDueDate, locale),
          size: 26,
          note: dueDateDistance(pregnancy),
        ),
      ),
      today,
    ),
    const SectionTitle('Read more'),
    DesignCard(
      child: CardRow(
        title: 'What to expect at ${pregnancy.week} weeks',
        text:
            pregnancyWeeks.elementAtOrNull(pregnancy.week) ??
            'Growing steadily, one quiet day at a time.',
        glyph: Glyphs.article,
        onTap: () => onOpen(Routes.pregnancy),
      ),
    ),
  ];
}

/// "12 days to your due date", or "5 days past it".
String dueDateDistance(PregnancyTimeline pregnancy) {
  final due = pregnancy.dating.provisional
      ? 'your estimated due date'
      : 'your due date';
  return dueDistance(pregnancy.daysRemaining, pregnancy.daysPast, due);
}

const pastDueDateText =
    'Your due date has passed. Ask your midwife or clinic what happens next, '
    'and contact them about anything that worries you.';

/// Forty weeks as small bars, with a gap between the trimesters.
class WeekBar extends StatelessWidget {
  const WeekBar({super.key, required this.week});

  /// Completed weeks.
  final int week;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            for (var i = 0; i < 40; i++) ...[
              if (i == 14 || i == 28) const SizedBox(width: 7),
              Expanded(
                child: Center(
                  child: Container(
                    height: i == week ? 32 : 22,
                    margin: const EdgeInsets.symmetric(horizontal: 1.25),
                    decoration: BoxDecoration(
                      color: i == week
                          ? p.ink
                          : i < week
                          ? p.soft
                          : p.idle,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The row that opens Log at the safety questions.
Widget safetyRow(VoidCallback onTap) => DesignCard(
  child: CardRow(
    title: 'Feeling unwell or unsafe?',
    text: 'Check for signs that need care',
    glyph: Glyphs.info,
    onTap: onTap,
  ),
);

/// Plain cards only: no ring, petals, countdown, dates or estimates.
List<Widget> pregnancyEndedCards(
  PregnancyEnd ended, {
  required VoidCallback onSafetyCheck,
  required VoidCallback onLog,
  required VoidCallback onSettings,
}) => [
  DesignCard(
    title: ended == PregnancyEnd.loss ? 'We’re sorry for your loss.' : null,
    child: const Text(
      'Weekly updates, due dates and predictions are off until you turn them on. Your earlier entries are still saved.',
    ),
  ),
  safetyRow(onSafetyCheck),
  DesignCard(
    child: Column(
      children: [
        CardRow(
          title: 'Write something down',
          text: 'Only if it helps you',
          glyph: Glyphs.edit,
          onTap: onLog,
        ),
        CardRow(
          title: 'Support and settings',
          text: 'People to talk to, and predictions when you want them',
          glyph: Glyphs.settings,
          onTap: onSettings,
        ),
      ],
    ),
  ),
];
