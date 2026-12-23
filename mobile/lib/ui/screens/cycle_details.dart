// What the detail pages of Cycles share: the stored data as a report, and the
// small pieces they are built from.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/taxonomy.dart';
import '../design/loading.dart';
import '../design/card.dart';
import '../design/info.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/summary_model.dart';
import '../design/tokens.dart';
import 'summary.dart';

typedef CycleDetails = ({
  SummaryModel summary,
  List<DailyLog> logs,
  CycleReport report,
});

final cycleDetailsProvider = Provider.autoDispose<CycleDetails?>((ref) {
  final summary = ref.watch(summaryProvider);
  final logs = ref.watch(logsProvider).value;
  if (summary == null || logs == null) return null;
  return (
    summary: summary,
    logs: logs,
    report: buildCycleReport(
      logs,
      periodStartsFromLogs(logs, today: ref.watch(todayProvider)),
      ref.watch(todayProvider),
    ),
  );
});

/// One detail page. After an ended pregnancy it shows [plain], or else only
/// that averages and patterns are off.
class DetailPage extends ConsumerWidget {
  const DetailPage({
    super.key,
    required this.title,
    required this.content,
    this.plain,
    this.counted,
  });

  /// How the numbers are counted, behind an info button.
  final String Function(CycleDetails data)? counted;
  final String title;
  final List<Widget> Function(BuildContext context, CycleDetails data) content;
  final List<Widget> Function(BuildContext context, CycleDetails data)? plain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(cycleDetailsProvider);
    if (data == null) {
      return LoadingPage(label: 'Loading ${title.toLowerCase()}');
    }
    final ended = data.summary.plain;
    return SubScreen(
      title: title,
      plain: ended,
      trailing: ended || counted == null
          ? null
          : InfoButton(
              Info('How this is counted', counted!(data)),
              round: true,
            ),
      children: !ended
          ? content(context, data)
          : plain?.call(context, data) ??
                const [
                  NoticeCard(
                    title: 'Patterns are off',
                    text:
                        'Averages and patterns are not shown after a pregnancy '
                        'has ended. Your earlier entries are still saved.',
                  ),
                ],
    );
  }
}

/// A name, an amount in words and a flat petal as long as its share.
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.title,
    required this.amount,
    required this.share,
    required this.tone,
    this.text,
  });
  final String title;
  final String? text;
  final String amount;

  /// From 0 to 1.
  final double share;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final soft = TypeScale.small.copyWith(color: p.soft);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s8,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: Space.s12,
              children: [
                Text(title, style: TypeScale.heading),
                Text(amount, style: soft),
              ],
            ),
            if (text != null) Text(text!, style: soft),
            ExcludeSemantics(
              child: Container(
                height: 12,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: p.inset,
                  borderRadius: BorderRadius.circular(Corner.round),
                ),
                child: FractionallySizedBox(
                  widthFactor: share.clamp(0, 1),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.tone(tone).fill,
                      borderRadius: BorderRadius.circular(Corner.round),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Tone signalTone(String signal) =>
    moods.contains(signal) ? Tone.mood : Tone.body;

Glyph signalGlyph(String signal) =>
    Glyphs.moods[signal] ?? Glyphs.symptoms[signal] ?? Glyphs.info;

String counted(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// "June 3", with the year once it is more than a year back.
String dayText(BuildContext context, ISODate date, ISODate today) {
  final locale = Localizations.localeOf(context).toString();
  final format = daysBetween(date, today) > 365
      ? DateFormat.yMMMMd(locale)
      : DateFormat.MMMMd(locale);
  return format.format(dateOf(date));
}

/// The methods used in the last 90 days, or null without any.
String? contraceptionContext(
  List<ContraceptionRegimen> regimens,
  ISODate today,
  String locale,
) {
  final from = addDays(today, -89);
  final used = sortRegimens([
    for (final entry in regimens)
      if (entry.startDate.compareTo(today) <= 0 &&
          (entry.endDate == null ||
              entry.endDate!.isEmpty ||
              entry.endDate!.compareTo(from) >= 0))
        entry,
  ]);
  if (used.isEmpty) return null;
  String day(ISODate date) => DateFormat.yMMMd(locale).format(dateOf(date));
  final methods = [
    for (final entry in used)
      '${contraceptionMethodName(entry.method)} (${day(entry.startDate)} '
          'to ${switch (entry.endDate) {
            null || '' => 'present',
            final end => day(end),
          }})',
  ];
  return 'Contraception context for the last 90 days: ${methods.join(', ')}. '
      'Hormonal methods can suppress or reshape the bleeding pattern. '
      'Interpret accordingly.';
}
