// Questions, answers and the profile they produce. Port of the logic in
// app/src/screens/Onboarding.tsx.
import '../../domain/assistant_models.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/health_profile.dart';
import '../../domain/limits.dart';
import '../../domain/taxonomy.dart';

enum ObStep {
  welcome,
  name,
  birthYear,
  privacy,
  goal,
  cycleContext,
  cycleHistory,
  hormonalContext,
  pregnancyContext,
  ttcContext,
  tracking,
  symptomBaseline,
  conditions,
  cycleSignals,
  wellbeing,
  movement,
  biometrics,
  sleep,
  summary,
  ai,
  finish,
}

class ObOption {
  const ObOption(this.id, this.label, {this.detail, this.icon});
  final String id;
  final String label;
  final String? detail;
  final String? icon;
}

const goalOptions = [
  ObOption(
    'cycle',
    'Understand my cycle',
    icon: '◒',
    detail: 'Periods, body patterns, and what changes over time',
  ),
  ObOption(
    'ttc',
    'Try to conceive',
    icon: '✦',
    detail: 'A cautious fertile window, with ovulation tests and temperature',
  ),
  ObOption(
    'pregnancy',
    'Follow my pregnancy',
    icon: '◡',
    detail: 'Estimated dates, weekly information and a private journal',
  ),
  ObOption(
    'peri',
    'Follow perimenopause',
    icon: '≈',
    detail: 'Changing cycles, hot flashes, sleep, and symptom trends',
  ),
];

const contraceptionOptions = [
  ObOption(
    'none',
    'None',
    detail: 'Cycle estimates can use your natural bleeding history.',
  ),
  ObOption(
    'combined-pill-patch-ring',
    'Combined pill, patch, or ring',
    detail: 'These usually suppress ovulation, so Selenya will not show a fertile-window forecast.',
  ),
  ObOption(
    'progestin-only-pill',
    'Progestin-only pill',
    detail: 'Bleeding can be less predictable; medication tracking stays available.',
  ),
  ObOption(
    'injection',
    'Injection',
    detail: 'Cycle and fertile-window forecasts will be paused.',
  ),
  ObOption(
    'implant',
    'Implant',
    detail: 'Cycle and fertile-window forecasts will be paused.',
  ),
  ObOption(
    'hormonal-iud',
    'Hormonal IUD',
    detail: 'Bleeding tracking remains useful, but it may not represent a natural cycle.',
  ),
  ObOption(
    'copper-iud',
    'Copper IUD',
    detail: 'Natural-cycle estimates may still be available when enough history exists.',
  ),
  ObOption('barrier', 'Condoms or another barrier method'),
  ObOption(
    'sterilization',
    'Sterilization',
    detail: 'Periods go on, so their estimate stays. Fertile days are hidden, and you can show them in Medicine.',
  ),
  ObOption(
    'other',
    'Another method',
    detail: 'Estimates stay paused, because Selenya cannot tell how it changes your cycle.',
  ),
  ObOption(
    methodNotKnown,
    'I don’t know',
    detail: 'Estimates stay paused until you choose a method in Medicine.',
  ),
  ObOption(
    'prefer-not-to-say',
    'Prefer not to say',
    detail: 'Fertile days are hidden. The period estimate may be wrong with hormonal contraception.',
  ),
];

const regularityOptions = [
  ObOption(
    'regular',
    'Usually predictable',
    detail: 'The gap is roughly similar, though it does not need to be exactly the same.',
  ),
  ObOption(
    'irregular',
    'Often unpredictable',
    detail: 'Selenya will show wider ranges and avoid pretending there is one exact day.',
  ),
  ObOption(
    'unsure',
    'I’m not sure yet',
    detail: 'That is enough to start. Your prospective history matters more than a guess.',
  ),
];

const datingOptions = [
  ObOption(
    'clinician-edd',
    'Clinician-assigned due date',
    detail: 'Used as the current authoritative timeline anchor.',
  ),
  ObOption(
    'lmp',
    'First day of my last period',
    detail: 'Creates a provisional 280-day estimate.',
  ),
  ObOption(
    'conception',
    'Conception date',
    detail: 'Creates a provisional estimate from the date entered.',
  ),
  ObOption(
    'ivf-day-3',
    'Day-3 embryo transfer',
    detail: 'Uses the transfer date and embryo age.',
  ),
  ObOption(
    'ivf-day-5',
    'Day-5 embryo transfer',
    detail: 'Uses the transfer date and embryo age.',
  ),
];

String datingDateLabel(String method) => switch (method) {
  'clinician-edd' => 'Assigned due date',
  'lmp' => 'First day of last period',
  'conception' => 'Estimated conception date',
  _ => 'Embryo transfer date',
};

const trackingAreas = [
  ObOption('periods', 'Periods and spotting', icon: '◒'),
  ObOption('symptoms', 'Symptoms and pain', icon: '✣'),
  ObOption('mood', 'Mood and energy', icon: '◡'),
  ObOption('discharge', 'Discharge', icon: '◌'),
  ObOption('sleep', 'Sleep', icon: '☾'),
  ObOption('movement', 'Movement', icon: '↗'),
  ObOption('fertility', 'Fertility signals', icon: '✦'),
  ObOption('sexual-wellbeing', 'Sexual wellbeing', icon: '♡'),
];

const symptomOptions = [
  ObOption('cramps', 'Cramps'),
  ObOption('fatigue', 'Fatigue'),
  ObOption('bloating', 'Bloating'),
  ObOption('tender-breasts', 'Tender breasts'),
  ObOption('headache', 'Headache'),
  ObOption('backache', 'Backache'),
  ObOption('acne', 'Acne or oily skin'),
  ObOption('insomnia', 'Trouble sleeping'),
  ObOption('hot-flashes', 'Hot flashes'),
  ObOption('night-sweats', 'Night sweats'),
  ObOption('vaginal-dryness', 'Vaginal dryness'),
  ObOption('none', 'Nothing right now'),
];

const conditionOptions = [
  ObOption('pcos', 'PCOS'),
  ObOption('endometriosis', 'Endometriosis'),
  ObOption('fibroids', 'Fibroids'),
  ObOption('adenomyosis', 'Adenomyosis'),
  ObOption('thyroid-condition', 'A thyroid condition'),
  ObOption('perimenopause', 'Perimenopause'),
  ObOption('postpartum', 'Recently postpartum'),
  ObOption('yeast-infections', 'Recurring yeast infections'),
  ObOption('uti', 'Recurring UTIs'),
  ObOption('bacterial-vaginosis', 'Recurring bacterial vaginosis'),
  ObOption('other', 'Another relevant condition'),
];

const abnormalityOptions = [
  ObOption('unpredictable-cycles', 'Unpredictable cycles'),
  ObOption('missed-periods', 'Periods sometimes disappear for months'),
  ObOption('heavy-bleeding', 'Very heavy bleeding'),
  ObOption('spotting-between-periods', 'Spotting between periods'),
  ObOption('bleeding-over-8-days', 'Bleeding that lasts more than 8 days'),
  ObOption('severe-pain', 'Pain that disrupts daily life'),
  ObOption('none', 'None of these'),
];

const hormonalSignalOptions = [
  ObOption('acne-oily-skin', 'Acne or oily skin'),
  ObOption('excess-hair', 'New facial or body hair'),
  ObOption('hair-loss', 'Hair thinning or loss'),
  ObOption('weight-change', 'Unexplained weight change'),
  ObOption('low-libido', 'Lower sex drive'),
  ObOption('hot-flashes', 'Hot flashes or night sweats'),
  ObOption('none', 'None of these'),
];

const impactOptions = [
  ObOption('yes', 'Yes'),
  ObOption('no', 'No'),
  ObOption('unsure', 'Not sure'),
];

const mentalHealthOptions = [
  ObOption('mood-swings', 'Mood swings'),
  ObOption('anxiety', 'Anxiety'),
  ObOption('low-mood', 'Low mood'),
  ObOption('irritability', 'Irritability'),
  ObOption('brain-fog', 'Brain fog'),
  ObOption('none', 'None right now'),
];

const sexualWellnessOptions = [
  ObOption('comfort', 'More comfort'),
  ObOption('libido', 'Understand desire'),
  ObOption('connection', 'Feel more connected'),
  ObOption('confidence', 'Build confidence'),
  ObOption('prefer-not', 'Prefer not to answer'),
];

const activityOptions = [
  ObOption('mostly-sedentary', 'Mostly seated or resting'),
  ObOption('some-active-breaks', 'Some active breaks'),
  ObOption('on-feet-most-of-day', 'On my feet most of the day'),
  ObOption('very-active', 'Very active most days'),
  ObOption('unknown', 'I do not track this'),
];

const wearableOptions = [
  ObOption('none', 'No wearable'),
  ObOption('apple', 'Apple Watch / Health'),
  ObOption('fitbit', 'Fitbit'),
  ObOption('garmin', 'Garmin'),
  ObOption('other', 'Another device'),
  ObOption('unknown', 'Not sure'),
];

const sleepGoalOptions = [
  ObOption('fall-asleep', 'Fall asleep more easily'),
  ObOption('stay-asleep', 'Stay asleep through the night'),
  ObOption('wake-rested', 'Wake up feeling more rested'),
  ObOption('sleep-quality', 'Understand sleep quality'),
  ObOption('bedtime-routine', 'Build a steadier bedtime routine'),
];

const _hormonalMethods = {
  'combined-pill-patch-ring',
  'progestin-only-pill',
  'injection',
  'implant',
  'hormonal-iud',
};

num? _number(String text) {
  final value = num.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

/// The answers so far. The screen changes them in place.
class ObDraft {
  String displayName = '';
  String birthYear = '';
  bool privacyAccepted = false;
  String? goal;
  String regularity = 'unsure';
  String contraception = 'unknown';

  /// Newest first; empty when not given.
  final List<String> periodStarts = ['', '', ''];
  String dateConfidence = 'unknown';
  String typicalCycleLength = '28';
  String typicalPeriodLength = '5';

  /// 'YYYY-MM'
  String tryingSince = '';
  String datingMethod = 'lmp';
  String datingDate = '';
  int numberOfBabies = 1;
  List<String> trackingAreas = ['periods', 'symptoms', 'mood'];
  List<String> baselineSymptoms = [];
  List<String> conditions = [];
  List<String> abnormalities = [];
  List<String> hormonalSignals = [];
  String? sleepImpact;
  String? skinImpact;
  String? activityImpact;
  List<String> mentalHealthSignals = [];
  List<String> sexualWellnessGoals = [];
  String activityLevel = 'unknown';
  String wearable = 'unknown';
  String heightCm = '';
  String weightKg = '';
  List<String> sleepGoals = [];

  /// anthropic | openai
  String provider = 'anthropic';
  String apiKey = '';
  String model = defaultAnthropicModel;

  bool healthImportAttempted = false;
  String healthAuthorization = 'not-determined';

  int? ageIn(int year) => RegExp(r'^\d{4}$').hasMatch(birthYear)
      ? year - int.parse(birthYear)
      : null;

  bool birthYearValid(int year) => switch (ageIn(year)) {
    final age? => age >= 13 && age <= 100,
    null => false,
  };

  bool get hormonal => _hormonalMethods.contains(contraception);
  String get firstName => displayName.trim().split(RegExp(r'\s+')).first;
  List<String> get givenStarts => [
    for (final date in periodStarts)
      if (date.isNotEmpty) date,
  ];

  List<ObStep> steps(int year) => [
    ObStep.welcome,
    ObStep.name,
    ObStep.birthYear,
    ObStep.privacy,
    ObStep.goal,
    if (goal == 'pregnancy')
      ObStep.pregnancyContext
    else ...[
      ObStep.cycleContext,
      hormonal ? ObStep.hormonalContext : ObStep.cycleHistory,
      if (goal == 'ttc') ObStep.ttcContext,
    ],
    ObStep.tracking,
    ObStep.symptomBaseline,
    ObStep.conditions,
    if (goal != 'pregnancy') ObStep.cycleSignals,
    ObStep.wellbeing,
    ObStep.movement,
    ObStep.biometrics,
    if (trackingAreas.contains('sleep') ||
        sleepImpact == 'yes' ||
        goal == 'peri')
      ObStep.sleep,
    ObStep.summary,
    if (offersAssistant(year)) ObStep.ai,
    ObStep.finish,
  ];

  void chooseProvider(String next) {
    provider = next;
    model = next == 'anthropic' ? defaultAnthropicModel : defaultOpenAiModel;
  }

  bool offersAssistant(int year) => (ageIn(year) ?? 0) >= 18;

  /// Mistakes in the numbers on the page about recent periods.
  String? get cycleNumbersError => _joined([
    limitTextError('cycleLength', typicalCycleLength),
    limitTextError('periodLength', typicalPeriodLength),
  ]);

  /// Mistakes in height and weight.
  String? get measurementsError => _joined([
    limitTextError('heightCm', heightCm),
    limitTextError('weightKg', weightKg),
  ]);

  static String? _joined(List<String?> errors) {
    final text = errors.nonNulls.join(' ');
    return text.isEmpty ? null : text;
  }

  /// What the summary says about predictions.
  String get forecastSummary {
    final count = givenStarts.length;
    if (goal == 'pregnancy') {
      return datingDate.isEmpty
          ? 'Pregnancy timeline waiting for a date'
          : switch (datingMethod) {
              'clinician-edd' => 'Timeline from your assigned due date',
              'lmp' => 'Provisional timeline from your last period',
              _ => 'Provisional timeline from the date you gave',
            };
    }
    if (hormonal) return 'Bleeding tracking; fertility forecast paused';
    return count > 0
        ? '$count period start${count == 1 ? '' : 's'} added; still learning'
        : 'No forecast until you log a real period';
  }

  PregnancyDatingResult? get pregnancyDating =>
      goal == 'pregnancy' && datingDate.isNotEmpty
      ? resolvePregnancyDating(
          PregnancyDatingInput(
            method: datingMethod,
            date: datingDate,
            clinicianConfirmed: datingMethod == 'clinician-edd',
          ),
        )
      : null;

  /// Days to log as period starts, newest first.
  List<ISODate> get startsToLog => goal != 'pregnancy'
      ? (givenStarts..sort((a, b) => b.compareTo(a)))
      : datingMethod == 'lmp' && datingDate.isNotEmpty
      ? [datingDate]
      : const [];

  /// The complete profile, replacing whatever was stored.
  JsonMap profile({required int year, required String now}) {
    final age = ageIn(year);
    final latest = startsToLog.firstOrNull;
    final dating = pregnancyDating;
    final pregnant = goal == 'pregnancy';
    List<String> real(List<String> answers) => [
      for (final answer in answers)
        if (answer != 'none') answer,
    ];
    JsonMap consent(String purpose, String state) => {
      'purpose': purpose,
      'state': state,
      'version': 1,
      'decidedAt': now,
    };
    return {
      ...createDefaultHealthProfile(now).json,
      'displayName': displayName.trim().isEmpty ? null : displayName.trim(),
      'birthYear': _number(birthYear),
      'goals': [goal],
      'primaryGoal': goal,
      'cycle': {
        'regularity': regularity,
        'lastPeriodStart': latest,
        'typicalCycleLength': hormonal ? null : _number(typicalCycleLength),
        'typicalPeriodLength': _number(typicalPeriodLength),
        'dateConfidence': latest == null ? 'unknown' : dateConfidence,
        'abnormalities': real(abnormalities),
        'baselineSymptoms': real(baselineSymptoms),
        'hormonalSignals': real(hormonalSignals),
      },
      'reproductive': {
        'contraception': contraception,
        'pregnancyLmp': pregnant && datingMethod == 'lmp' && dating != null
            ? datingDate
            : null,
        'pregnancyDating': dating == null
            ? null
            : {...dating.toJson()..remove('explanation'), 'updatedAt': now},
        'numberOfBabies': pregnant ? numberOfBabies : null,
        'tryingSince': goal == 'ttc' && tryingSince.isNotEmpty
            ? tryingSince
            : null,
      },
      'conditions': conditions,
      'wellbeing': {
        'sleepImpact': sleepImpact,
        'sleepGoals': sleepGoals,
        'skinImpact': skinImpact,
        'activityImpact': activityImpact,
        'activityLevel': activityLevel,
        'wearable': wearable,
        'mentalHealthSignals': mentalHealthSignals,
        'sexualWellnessGoals': sexualWellnessGoals,
      },
      'biometrics': {
        'heightCm': _number(heightCm),
        'weightKg': _number(weightKg),
      },
      'permissions': {
        'motionFitness': 'not-requested',
        'healthData': switch (healthAuthorization) {
          'granted' || 'partial' => 'granted',
          'requested' => 'requested',
          'denied' => 'denied',
          _ => 'not-requested',
        },
        'notifications': 'not-requested',
      },
      'privacy': {
        'ageBand': switch (age) {
          null => 'unknown',
          >= 18 => 'adult',
          >= 16 => '16-17',
          _ => '13-15',
        },
        'minimumAgeConfirmed': birthYearValid(year),
        'localOnly': true,
        'onboardingVersion': 2,
        'consentLedger': [
          consent(
            'local-health-storage',
            privacyAccepted ? 'granted' : 'declined',
          ),
          consent(
            'assistant-sharing',
            (age ?? 0) >= 18 && apiKey.trim().isNotEmpty
                ? 'granted'
                : 'not-requested',
          ),
          consent(
            'health-import',
            !healthImportAttempted
                ? 'not-requested'
                : healthAuthorization == 'denied'
                ? 'declined'
                : 'granted',
          ),
        ],
      },
    };
  }
}

/// Adds or removes [id]. The [exclusive] answer ("None") stands alone.
List<String> toggleAnswer(List<String> values, String id, [String? exclusive]) {
  if (id == exclusive) return values.contains(id) ? [] : [id];
  return [
    for (final value in values)
      if (value != exclusive && value != id) value,
    if (!values.contains(id)) id,
  ];
}

/// Median gap between period starts given newest first, for believable gaps.
int? recentCycleLength(List<ISODate> newestFirst) {
  final gaps = [
    for (var i = 0; i + 1 < newestFirst.length; i++)
      toEpochDay(newestFirst[i]) - toEpochDay(newestFirst[i + 1]),
  ].where((gap) => gap >= 15 && gap <= 90).toList()..sort();
  return gaps.isEmpty ? null : gaps[gaps.length ~/ 2];
}
