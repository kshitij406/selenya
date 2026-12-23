// Deterministic care-routing rules. Port of app/src/engine/safety.ts, with
// rules added for warning signs that are ticked alone. The sources are in
// docs/HEALTH_SOURCES.md.
import '../daily_log.dart';

enum SafetyUrgency {
  none(
    'none',
    'No safety rule matched',
    'Continue monitoring how you feel. If you are worried, symptoms are worsening, or something feels wrong, contact a qualified clinician.',
  ),
  routine(
    'routine',
    'Arrange a clinician appointment',
    'Arrange an appointment with a qualified clinician to discuss these symptoms. Seek care sooner if they become severe or you feel unsafe.',
  ),
  sameDay(
    'same-day',
    'Contact a clinician today',
    'Contact your clinician or an urgent-care service today. Use emergency services if symptoms become severe, you faint, have chest pain, or have trouble breathing.',
  ),
  emergency(
    'emergency',
    'Seek emergency care now',
    'Contact local emergency services or go to the nearest emergency department now. Do not wait for an app response.',
  );

  const SafetyUrgency(this.id, this.headline, this.action);
  final String id;
  final String headline;
  final String action;
}

class SafetyTriageInput {
  const SafetyTriageInput({
    this.thoughtsOfSelfHarm,
    this.soakedProductsPerHour,
    this.consecutiveHours,
    this.dizziness,
    this.lightheadedness,
    this.chestPain,
    this.shortnessOfBreath,
    this.betweenPeriods,
    this.afterMenopause,
    this.durationDays,
    this.pregnancyStatus,
    this.pregnancyVaginalBleeding,
    this.pregnancyPelvicPain,
    this.pregnancyFainting,
    this.pregnancyShoulderPain,
    this.pregnancySuddenSeverePelvicPain,
    this.suddenSeverePelvicPain,
    this.persistentPelvicPain,
  });

  final bool? thoughtsOfSelfHarm;

  /// Pads or tampons fully soaked in one hour. The heavy-bleeding rule needs
  /// at least 1, for at least 2 consecutive hours.
  final num? soakedProductsPerHour;
  final num? consecutiveHours;
  final bool? dizziness;
  final bool? lightheadedness;
  final bool? chestPain;
  final bool? shortnessOfBreath;
  final bool? betweenPeriods;
  final bool? afterMenopause;
  final num? durationDays;

  /// none | possible | confirmed
  final String? pregnancyStatus;
  final bool? pregnancyVaginalBleeding;
  final bool? pregnancyPelvicPain;
  final bool? pregnancyFainting;
  final bool? pregnancyShoulderPain;
  final bool? pregnancySuddenSeverePelvicPain;
  final bool? suddenSeverePelvicPain;
  final bool? persistentPelvicPain;
}

class SafetyReason {
  const SafetyReason(this.id, this.label, this.detail, this.sourceIds);
  final String id;
  final String label;
  final String detail;
  final List<String> sourceIds;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'detail': detail,
    'sourceIds': sourceIds,
  };
}

class SafetyTriageResult {
  const SafetyTriageResult({required this.urgency, required this.reasons});
  final SafetyUrgency urgency;
  final List<SafetyReason> reasons;

  String get headline => urgency.headline;
  String get action => urgency.action;
  List<String> get sourceIds =>
      reasons.expand((reason) => reason.sourceIds).toSet().toList();
  String get caveat =>
      'This is a limited, non-diagnostic safety screen based only on the answers provided. A lower care level or no match does not mean a symptom is safe, and Selenya cannot rule out an emergency.';

  Map<String, Object?> toJson() => {
    'urgency': urgency.id,
    'headline': headline,
    'action': action,
    'reasons': [for (final reason in reasons) reason.toJson()],
    'sourceIds': sourceIds,
    'caveat': caveat,
  };
}

const _uterineBleeding = ['ACOG_ABNORMAL_UTERINE_BLEEDING'];
const _pregnancySources = [
  'ACOG_BLEEDING_DURING_PREGNANCY',
  'ACOG_ECTOPIC_PREGNANCY',
];

List<(SafetyUrgency, SafetyReason)> _matchingRules(SafetyTriageInput input) {
  // The year after a pregnancy has the same rules, in words that do not say
  // that someone is pregnant.
  final recent = input.pregnancyStatus == 'recent';
  final possiblePregnancy =
      input.pregnancyStatus == 'possible' ||
      input.pregnancyStatus == 'confirmed' ||
      recent;
  final pregnancyBleedingOrPain =
      input.pregnancyVaginalBleeding == true ||
      input.pregnancyPelvicPain == true ||
      input.pregnancySuddenSeverePelvicPain == true;
  final pregnancyEmergencySign =
      input.pregnancyFainting == true ||
      input.pregnancyShoulderPain == true ||
      input.pregnancySuddenSeverePelvicPain == true;
  bool atLeast(num? value, num floor) =>
      value != null && value.isFinite && value >= floor;
  final heavyBleeding =
      atLeast(input.soakedProductsPerHour, 1) &&
      atLeast(input.consecutiveHours, 2);
  final systemicSymptom =
      input.dizziness == true ||
      input.lightheadedness == true ||
      input.chestPain == true ||
      input.shortnessOfBreath == true;
  final duration = input.durationDays;

  return [
    if (input.thoughtsOfSelfHarm == true)
      (
        SafetyUrgency.emergency,
        const SafetyReason(
          'self-harm-thoughts',
          'Thoughts of self-harm need immediate human support',
          'Stay with someone you trust if possible, move away from anything you could use to hurt yourself, and seek emergency help now.',
          ['NIMH_SELF_HARM_CRISIS'],
        ),
      ),
    if (heavyBleeding && systemicSymptom)
      (
        SafetyUrgency.emergency,
        const SafetyReason(
          'very-heavy-bleeding-with-systemic-symptoms',
          'Very heavy bleeding with dizziness, chest pain, or breathing symptoms',
          'Soaking at least one pad or tampon an hour for at least two hours together with dizziness, lightheadedness, chest pain, or shortness of breath can require emergency care.',
          _uterineBleeding,
        ),
      ),
    if (possiblePregnancy && pregnancyBleedingOrPain && pregnancyEmergencySign)
      (
        SafetyUrgency.emergency,
        recent
            ? const SafetyReason(
                'after-possible-pregnancy-emergency-signs',
                'Bleeding or pelvic pain after a pregnancy and an emergency warning sign',
                'Fainting, shoulder pain, or sudden severe pelvic pain alongside bleeding or pelvic pain needs emergency assessment in the year after a pregnancy.',
                _pregnancySources,
              )
            : const SafetyReason(
                'possible-pregnancy-emergency-signs',
                'Possible pregnancy with bleeding or pelvic pain and an emergency warning sign',
                'Fainting, shoulder pain, or sudden severe pelvic pain alongside bleeding or pelvic pain in a possible pregnancy needs emergency assessment.',
                _pregnancySources,
              ),
      ),
    if (input.chestPain == true)
      (
        SafetyUrgency.emergency,
        const SafetyReason(
          'chest-pain',
          'Chest pain',
          'Chest pain can have a serious cause and needs urgent medical assessment, even when it is the only symptom.',
          ['NHS_CHEST_PAIN'],
        ),
      ),
    if (input.shortnessOfBreath == true)
      (
        SafetyUrgency.emergency,
        const SafetyReason(
          'trouble-breathing',
          'Trouble breathing',
          'Trouble breathing can have a serious cause and needs urgent medical assessment, even when it is the only symptom.',
          ['NHS_SHORTNESS_OF_BREATH'],
        ),
      ),
    if (possiblePregnancy &&
        input.pregnancyFainting == true &&
        !pregnancyBleedingOrPain)
      (
        SafetyUrgency.emergency,
        recent
            ? const SafetyReason(
                'after-fainting-in-pregnancy',
                'Fainting in the year after a pregnancy',
                'Fainting in the year after a pregnancy needs emergency assessment, even without bleeding or pain.',
                ['CDC_MATERNAL_WARNING_SIGNS', 'MEDLINEPLUS_FAINTING'],
              )
            : const SafetyReason(
                'fainting-in-pregnancy',
                'Fainting during a possible pregnancy',
                'Fainting when you are or may be pregnant needs emergency assessment, even without bleeding or pain.',
                ['CDC_MATERNAL_WARNING_SIGNS', 'MEDLINEPLUS_FAINTING'],
              ),
      ),
    if (possiblePregnancy && pregnancyBleedingOrPain)
      (
        SafetyUrgency.sameDay,
        recent
            ? const SafetyReason(
                'after-possible-pregnancy-bleeding-or-pain',
                'Bleeding or pelvic pain after a pregnancy',
                'Contact a clinician or urgent-care service today about bleeding or pelvic pain that worries you. Use emergency services if you soak a pad soon after putting it on, feel faint, or the pain is severe.',
                _pregnancySources,
              )
            : const SafetyReason(
                'possible-pregnancy-bleeding-or-pain',
                'Bleeding or pelvic pain during a possible pregnancy',
                'Contact an obstetric clinician or urgent-care service today for individualized assessment.',
                _pregnancySources,
              ),
      ),
    if (heavyBleeding)
      (
        SafetyUrgency.sameDay,
        const SafetyReason(
          'very-heavy-bleeding',
          'Very heavy bleeding',
          'Soaking at least one pad or tampon an hour for at least two hours warrants prompt clinician guidance even when no systemic warning symptom was selected.',
          _uterineBleeding,
        ),
      ),
    if (input.suddenSeverePelvicPain == true)
      (
        SafetyUrgency.sameDay,
        const SafetyReason(
          'sudden-severe-pelvic-pain',
          'Sudden severe pelvic pain',
          'Sudden severe pelvic pain needs prompt in-person assessment. Use emergency services if you faint, have chest pain, have trouble breathing, or symptoms are rapidly worsening.',
          ['ACOG_ECTOPIC_PREGNANCY'],
        ),
      ),
    if (input.afterMenopause == true)
      (
        SafetyUrgency.sameDay,
        const SafetyReason(
          'bleeding-after-menopause',
          'Bleeding after menopause',
          'Contact a gynecologic clinician today to arrange evaluation of any bleeding after menopause.',
          ['ACOG_POSTMENOPAUSAL_BLEEDING'],
        ),
      ),
    if (!possiblePregnancy && input.pregnancyFainting == true)
      (
        SafetyUrgency.sameDay,
        const SafetyReason(
          'fainting',
          'Fainting',
          'Fainting needs medical advice. Use emergency services if you do not fully recover within a few minutes, hurt yourself, have chest pain or trouble breathing, or could be pregnant.',
          ['NHS_FAINTING', 'MEDLINEPLUS_FAINTING'],
        ),
      ),
    if (possiblePregnancy &&
        input.pregnancyShoulderPain == true &&
        !pregnancyBleedingOrPain)
      (
        SafetyUrgency.sameDay,
        recent
            ? const SafetyReason(
                'after-shoulder-pain-in-pregnancy',
                'Shoulder pain after a pregnancy',
                'Shoulder pain in the weeks after a pregnancy needs medical advice right away, even without bleeding. Use emergency services if you feel faint or very unwell.',
                ['NHS_ECTOPIC_PREGNANCY'],
              )
            : const SafetyReason(
                'shoulder-pain-in-pregnancy',
                'Shoulder pain during a possible pregnancy',
                'Shoulder pain when you are or may be pregnant needs medical advice right away, even without bleeding. Use emergency services if you feel faint or very unwell.',
                ['NHS_ECTOPIC_PREGNANCY'],
              ),
      ),
    if (input.betweenPeriods == true)
      (
        SafetyUrgency.routine,
        const SafetyReason(
          'bleeding-between-periods',
          'Bleeding between periods',
          'Arrange a clinician appointment to discuss bleeding between periods, especially if it repeats or changes.',
          _uterineBleeding,
        ),
      ),
    if (duration != null && duration.isFinite && duration > 7)
      (
        SafetyUrgency.routine,
        const SafetyReason(
          'bleeding-longer-than-seven-days',
          'Bleeding lasting longer than seven days',
          'Arrange a clinician appointment to discuss bleeding that lasts longer than seven days.',
          _uterineBleeding,
        ),
      ),
    if (input.persistentPelvicPain == true)
      (
        SafetyUrgency.routine,
        const SafetyReason(
          'persistent-or-recurring-pelvic-pain',
          'Persistent or recurring pelvic pain',
          'Arrange a clinician appointment to discuss pelvic pain that persists or keeps returning.',
          _uterineBleeding,
        ),
      ),
  ];
}

/// Applies a deliberately small rule set. It does not parse free text,
/// estimate probabilities, diagnose a condition or infer missing answers.
SafetyTriageResult evaluateSafetyTriage(SafetyTriageInput input) {
  final matches = _matchingRules(input);
  final urgency = matches.fold(
    SafetyUrgency.none,
    (highest, match) => match.$1.index > highest.index ? match.$1 : highest,
  );
  return SafetyTriageResult(
    urgency: urgency,
    reasons: [
      for (final (level, reason) in matches)
        if (level == urgency) reason,
    ],
  );
}

/// Maps a day's check-in answers plus context onto the rule input. One
/// "soaking for two hours" checkbox stands in for the engine's rate and
/// duration thresholds.
SafetyTriageInput buildSafetyTriageInput(
  SafetyCheckIn? checkIn, {
  String? pregnancyStatus,
  num? bleedingDurationDays,
}) {
  if (checkIn == null) {
    return SafetyTriageInput(
      pregnancyStatus: pregnancyStatus,
      durationDays: bleedingDurationDays,
    );
  }
  final soaking = checkIn['heavySoakingTwoHoursPlus'] == true;
  return SafetyTriageInput(
    thoughtsOfSelfHarm: checkIn['thoughtsOfSelfHarm'],
    soakedProductsPerHour: soaking ? 1 : null,
    consecutiveHours: soaking ? 2 : null,
    dizziness: checkIn['dizziness'],
    lightheadedness: checkIn['lightheadedness'],
    chestPain: checkIn['chestPain'],
    shortnessOfBreath: checkIn['shortnessOfBreath'],
    betweenPeriods: checkIn['bleedingBetweenPeriods'],
    afterMenopause: checkIn['bleedingAfterMenopause'],
    durationDays: bleedingDurationDays,
    pregnancyStatus: pregnancyStatus,
    pregnancyVaginalBleeding: checkIn['pregnancyVaginalBleeding'],
    pregnancyPelvicPain: checkIn['pregnancyPelvicPain'],
    pregnancyFainting: checkIn['pregnancyFainting'],
    pregnancyShoulderPain: checkIn['pregnancyShoulderPain'],
    pregnancySuddenSeverePelvicPain: checkIn['suddenSeverePelvicPain'],
    suddenSeverePelvicPain: checkIn['suddenSeverePelvicPain'],
    persistentPelvicPain: checkIn['persistentOrRecurringPelvicPain'],
  );
}
