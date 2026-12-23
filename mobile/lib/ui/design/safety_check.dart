// The safety questions at the top of Log. The questions, the rules and the
// results are the app's own (domain/engine/safety.dart). Kept plain on
// purpose: no petals, no category colour, no motion.
import 'package:material_ui/material_ui.dart';

import '../../domain/daily_log.dart';
import '../../domain/engine/safety.dart';
import 'buttons.dart';
import 'card.dart';
import 'glyphs.dart';
import 'tappable.dart';
import 'tokens.dart';

const selfHarmQuestion = ('thoughtsOfSelfHarm', 'Thoughts of self-harm');

const safetyQuestions = [
  ('heavySoakingTwoHoursPlus', 'Soaking a pad/tampon hourly, 2+ hrs'),
  ('dizziness', 'Dizziness'),
  ('lightheadedness', 'Lightheadedness'),
  ('chestPain', 'Chest pain'),
  ('shortnessOfBreath', 'Trouble breathing'),
  // Stored under its old name, but asked of everyone.
  ('pregnancyFainting', 'Fainting'),
  ('bleedingBetweenPeriods', 'Bleeding between periods'),
  ('bleedingAfterMenopause', 'Bleeding after menopause'),
  ('suddenSeverePelvicPain', 'Sudden severe pelvic pain'),
  ('persistentOrRecurringPelvicPain', 'Pelvic pain that keeps recurring'),
];

/// Added when a pregnancy is possible or confirmed.
const pregnancySafetyQuestions = [
  ('pregnancyVaginalBleeding', 'Vaginal bleeding'),
  ('pregnancyPelvicPain', 'Pelvic pain'),
  ('pregnancyShoulderPain', 'Shoulder pain'),
];

/// Pains that open the questions when they are strong.
const strongPains = {'Cramps', 'Abdominal pain', 'Back pain', 'Ovulation pain'};

/// The same when a pregnancy is possible or confirmed.
const pregnancyStrongPains = {
  ...strongPains,
  'Headache',
  'Migraine',
  'Tender breasts',
  'Muscle aches',
  'Sore throat',
  'Painful urination',
  'Joint pain',
};

/// Whether [log] opens the questions by itself: heavy flow or clots, a strong
/// pain, or an answer that is ticked.
bool opensSafetyCheck(DailyLog log, String pregnancyStatus) {
  final pains = pregnancyStatus == 'none' ? strongPains : pregnancyStrongPains;
  return log.flow == 'heavy' ||
      log.flow == 'clots' ||
      tickedSafetyAnswers(log).isNotEmpty ||
      (log.symptoms ?? const <String>[]).any(
        (symptom) =>
            pains.contains(symptom) &&
            (log.symptomRatings?[symptom] as Map?)?['severity'] == 'severe',
      );
}

List<String> tickedSafetyAnswers(DailyLog log) => [
  for (final MapEntry(:key, :value)
      in log.safetyCheckIn?.json.entries ?? const <MapEntry<String, Object?>>[])
    if (value == true) key,
];

/// One row that opens the questions under it.
class SafetyCheck extends StatelessWidget {
  const SafetyCheck({
    super.key,
    required this.log,
    required this.pregnancyStatus,
    required this.open,
    required this.onOpen,
    required this.onAnswer,
    this.locked = false,
  });
  final DailyLog log;

  /// none | possible | confirmed
  final String pregnancyStatus;
  final bool open;
  final ValueChanged<bool> onOpen;
  final ValueChanged<String> onAnswer;

  /// Ignores taps for a moment after the page has moved, so that a tap meant
  /// for something else cannot tick an answer.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ticked = tickedSafetyAnswers(log).length;
    final small = TypeScale.small.copyWith(color: p.soft);
    Widget question((String, String) question) => ChoicePill(
      question.$2,
      still: true,
      selected: log.safetyCheckIn?[question.$1] == true,
      onTap: () => onAnswer(question.$1),
    );
    return DesignCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tappable(
            onTap: () => onOpen(!open),
            scale: 1,
            expanded: open,
            focusRadius: 16,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                spacing: 10,
                children: [
                  GlyphIcon(Glyphs.info, color: p.ink),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Feeling unwell or unsafe?',
                          style: TypeScale.heading,
                        ),
                        Text(switch (ticked) {
                          0 => 'Check for signs that need care',
                          1 => '1 answer ticked',
                          _ => '$ticked answers ticked',
                        }, style: small),
                      ],
                    ),
                  ),
                  RotatedBox(
                    quarterTurns: open ? 2 : 0,
                    child: GlyphIcon(Glyphs.down, size: 16, color: p.soft),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            AbsorbPointer(
              absorbing: locked,
              child: Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Any of these right now?',
                        style: TypeScale.heading,
                      ),
                    ),
                    Text(
                      'Optional. Answers here are used only for a local, non-diagnostic care-level check — nothing is sent anywhere.',
                      style: small,
                    ),
                    // On a line of its own and first, so it is easy to find.
                    question(selfHarmQuestion),
                    Divider(height: 1, thickness: 1, color: p.line),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final item in [
                          ...safetyQuestions,
                          if (pregnancyStatus != 'none')
                            ...pregnancySafetyQuestions,
                        ])
                          question(item),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The app's safety message in the new look, word for word.
class SafetyNotice extends StatelessWidget {
  const SafetyNotice(this.result, {super.key});
  final SafetyTriageResult result;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: NoticeCard(
      title: result.headline,
      text: result.action,
      glyph: Glyphs.warning,
      points: [for (final reason in result.reasons) reason.detail],
      small: result.caveat,
    ),
  );
}
