// Port of app/src/db/taxonomy.ts. The text was generated from the TypeScript source by
// app/scripts/fixtures/content.export.ts, so it matches word for word.
//
// Symptom and mood names are also the values stored in users' encrypted logs,
// so they must not be renamed.
library;

class TaxonomyOption {
  const TaxonomyOption({required this.id, required this.label, this.icon});
  final String id;
  final String label;
  final String? icon;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'icon': icon};
}

class TrackerGroup {
  const TrackerGroup({
    required this.id,
    required this.label,
    required this.description,
    required this.tone,
    required this.items,
  });
  final String id;
  final String label;
  final String description;
  final String tone;
  final List<String> items;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'tone': tone,
    'items': items,
  };
}

const Map<String, String> contraceptionMethodLabels = {
  'none': 'None',
  'combined-pill-patch-ring': 'Combined pill, patch, or ring',
  'progestin-only-pill': 'Progestin-only pill',
  'injection': 'Injection',
  'implant': 'Implant',
  'hormonal-iud': 'Hormonal IUD',
  'copper-iud': 'Copper IUD',
  'barrier': 'Condoms or another barrier method',
  'sterilization': 'Sterilization',
  'other': 'Another method',
  'unknown': 'Unknown',
  'prefer-not-to-say': 'Prefer not to say',
};

/// A copper coil fitted as emergency contraception. Not in the original, whose
/// list above is compared with its recorded answers.
const emergencyCoil = 'emergency-copper-iud';

/// The chosen answer "I don't know". The original's 'unknown' means that the
/// question was never answered.
const methodNotKnown = 'not-sure';

/// Every method that a dated entry can have.
const Map<String, String> datedMethodLabels = {
  ...contraceptionMethodLabels,
  methodNotKnown: 'I don’t know',
  emergencyCoil: 'Copper IUD as emergency contraception',
};

String contraceptionMethodName(String method) =>
    datedMethodLabels[method] ?? 'Another method';

/// What Log calls an emergency pill or coil on the day it was used.
const emergencyContraceptionEvent = 'Emergency contraception';

/// Methods with a regular renewal cadence, used to suggest an interval.
const Map<String, int> contraceptionRenewalDays = {
  'combined-pill-patch-ring': 28,
  'injection': 90,
};

const List<TaxonomyOption> flows = [
  TaxonomyOption(id: 'light', label: 'Light', icon: '💧'),
  TaxonomyOption(id: 'medium', label: 'Medium', icon: '💧'),
  TaxonomyOption(id: 'heavy', label: 'Heavy', icon: '💧'),
  TaxonomyOption(id: 'clots', label: 'Clots', icon: '🩸'),
];

const List<String> symptoms = [
  'Cramps',
  'Headache',
  'Migraine',
  'Tender breasts',
  'Bloating',
  'Acne',
  'Back pain',
  'Fatigue',
  'Nausea',
  'Dizziness',
  'Cravings',
  'Abdominal pain',
  'Ovulation pain',
  'Constipation',
  'Diarrhea',
  'Gas',
  'Indigestion',
  'Swelling',
  'Muscle aches',
  'Sore throat',
  'Feverish',
  'Chills',
  'Frequent urination',
  'Painful urination',
  'Dry skin',
  'Oily skin',
  'Hair changes',
  'Hot flashes',
  'Night sweats',
  'Brain fog',
  'Joint pain',
  'Insomnia',
];

const List<String> moods = [
  'Calm',
  'Happy',
  'Energetic',
  'Sad',
  'Anxious',
  'Irritable',
  'Mood swings',
  'Low energy',
  'Focused',
  'Confident',
  'Sensitive',
  'Stressed',
  'Apathetic',
  'Restless',
];

const Map<String, String> symptomIcons = {
  'Cramps': '🌀',
  'Headache': '🤕',
  'Migraine': '🌩️',
  'Tender breasts': '💗',
  'Bloating': '🎈',
  'Acne': '🔴',
  'Back pain': '🦴',
  'Fatigue': '🥱',
  'Nausea': '🤢',
  'Dizziness': '😵‍💫',
  'Cravings': '🍫',
  'Abdominal pain': '😣',
  'Ovulation pain': '🥚',
  'Constipation': '🧱',
  'Diarrhea': '🚽',
  'Gas': '💨',
  'Indigestion': '🍽️',
  'Swelling': '🫧',
  'Muscle aches': '💪',
  'Sore throat': '🫁',
  'Feverish': '🤒',
  'Chills': '🥶',
  'Frequent urination': '💧',
  'Painful urination': '🔥',
  'Dry skin': '🏜️',
  'Oily skin': '🧴',
  'Hair changes': '💇',
  'Hot flashes': '🥵',
  'Night sweats': '💦',
  'Brain fog': '🌫️',
  'Joint pain': '🦵',
  'Insomnia': '🛏️',
};
const Map<String, String> moodIcons = {
  'Calm': '😌',
  'Happy': '😊',
  'Energetic': '⚡',
  'Sad': '😢',
  'Anxious': '😰',
  'Irritable': '😠',
  'Mood swings': '🎢',
  'Low energy': '🔋',
  'Focused': '🎯',
  'Confident': '😎',
  'Sensitive': '🥺',
  'Stressed': '😩',
  'Apathetic': '😐',
  'Restless': '🌪️',
};
String symptomIcon(String name) => symptomIcons[name] ?? '';
String moodIcon(String name) => moodIcons[name] ?? '';

const List<TaxonomyOption> discharges = [
  TaxonomyOption(id: 'none', label: 'No discharge'),
  TaxonomyOption(id: 'sticky', label: 'Sticky'),
  TaxonomyOption(id: 'creamy', label: 'Creamy'),
  TaxonomyOption(id: 'egg-white', label: 'Egg white'),
  TaxonomyOption(id: 'watery', label: 'Watery'),
  TaxonomyOption(id: 'spotting', label: 'Spotting'),
  TaxonomyOption(id: 'unusual', label: 'Unusual for me'),
  TaxonomyOption(id: 'clumpy-white', label: 'Clumpy white'),
  TaxonomyOption(id: 'gray', label: 'Gray'),
];

const List<TaxonomyOption> sexOptions = [
  TaxonomyOption(id: 'no-sex', label: 'Didn\'t have sex'),
  TaxonomyOption(id: 'protected', label: 'Protected sex'),
  TaxonomyOption(id: 'unprotected', label: 'Unprotected sex'),
  TaxonomyOption(id: 'oral', label: 'Oral sex'),
  TaxonomyOption(id: 'anal', label: 'Anal sex'),
  TaxonomyOption(id: 'masturbation', label: 'Masturbation'),
  TaxonomyOption(id: 'sensual-touch', label: 'Sensual touch'),
  TaxonomyOption(id: 'sex-toys', label: 'Sex toys'),
  TaxonomyOption(id: 'orgasm', label: 'Orgasm'),
  TaxonomyOption(id: 'neutral-drive', label: 'Neutral sex drive'),
  TaxonomyOption(id: 'high-drive', label: 'High sex drive'),
  TaxonomyOption(id: 'low-drive', label: 'Low sex drive'),
];

const List<TaxonomyOption> symptomSeverities = [
  TaxonomyOption(id: 'mild', label: 'Mild'),
  TaxonomyOption(id: 'moderate', label: 'Moderate'),
  TaxonomyOption(id: 'severe', label: 'Severe'),
];

const List<TaxonomyOption> symptomImpairments = [
  TaxonomyOption(id: 'none', label: 'No routine impact'),
  TaxonomyOption(id: 'noticeable', label: 'Noticeable impact'),
  TaxonomyOption(id: 'limited-routine', label: 'Limited my routine'),
];

const List<TaxonomyOption> pregnancyTestResults = [
  TaxonomyOption(id: 'not-taken', label: 'Didn\'t take a test'),
  TaxonomyOption(id: 'positive', label: 'Positive'),
  TaxonomyOption(id: 'negative', label: 'Negative'),
  TaxonomyOption(id: 'faint', label: 'Faint line'),
];

const List<TaxonomyOption> digestionEvents = [
  TaxonomyOption(id: 'nausea', label: 'Nausea'),
  TaxonomyOption(id: 'bloating', label: 'Bloating'),
  TaxonomyOption(id: 'constipation', label: 'Constipation'),
  TaxonomyOption(id: 'diarrhea', label: 'Diarrhea'),
  TaxonomyOption(id: 'gas', label: 'Gas'),
  TaxonomyOption(id: 'indigestion', label: 'Indigestion'),
  TaxonomyOption(id: 'appetite-low', label: 'Low appetite'),
  TaxonomyOption(id: 'appetite-high', label: 'Strong appetite'),
];

const List<TaxonomyOption> activityEvents = [
  TaxonomyOption(id: 'no-exercise', label: 'Didn\'t exercise'),
  TaxonomyOption(id: 'walking', label: 'Walking'),
  TaxonomyOption(id: 'running', label: 'Running'),
  TaxonomyOption(id: 'strength', label: 'Strength training'),
  TaxonomyOption(id: 'yoga', label: 'Yoga'),
  TaxonomyOption(id: 'cycling', label: 'Cycling'),
  TaxonomyOption(id: 'swimming', label: 'Swimming'),
  TaxonomyOption(id: 'aerobics-dance', label: 'Aerobics & dancing'),
  TaxonomyOption(id: 'team-sports', label: 'Team sports'),
  TaxonomyOption(id: 'stretching', label: 'Stretching'),
];

const List<TaxonomyOption> lifestyleEvents = [
  TaxonomyOption(id: 'travel', label: 'Travel'),
  TaxonomyOption(id: 'stress', label: 'Stress'),
  TaxonomyOption(id: 'meditation', label: 'Meditation'),
  TaxonomyOption(id: 'journaling', label: 'Journaling'),
  TaxonomyOption(id: 'kegel-exercises', label: 'Kegel exercises'),
  TaxonomyOption(id: 'breathing-exercises', label: 'Breathing exercises'),
  TaxonomyOption(id: 'illness-injury', label: 'Illness or injury'),
  TaxonomyOption(id: 'alcohol', label: 'Alcohol'),
  TaxonomyOption(id: 'caffeine', label: 'Caffeine'),
  TaxonomyOption(id: 'social-time', label: 'Social time'),
  TaxonomyOption(id: 'time-outdoors', label: 'Time outdoors'),
];

const List<TrackerGroup> trackerGroups = [
  TrackerGroup(
    id: 'sleep',
    label: 'Sleep',
    description: 'Quality, timing, and interruptions',
    tone: 'violet',
    items: [
      'Restful sleep',
      'Light sleep',
      'Interrupted sleep',
      'Trouble falling asleep',
      'Woke too early',
      'Vivid dreams',
      'Nap',
      'Late bedtime',
    ],
  ),
  TrackerGroup(
    id: 'contraception',
    label: 'Contraception',
    description: 'Private adherence notes',
    tone: 'rose',
    items: [
      'Pill taken',
      'Pill missed',
      'Patch changed',
      'Ring changed',
      'Injection',
      'Implant check',
      'IUD check',
      'Condom used',
      'Emergency contraception',
    ],
  ),
  TrackerGroup(
    id: 'care',
    label: 'Care & medication',
    description: 'What helped you feel better',
    tone: 'violet',
    items: [
      'Pain relief',
      'Medication taken',
      'Medication missed',
      'Medication taken late',
      'Prescription medication',
      'Supplement',
      'Prenatal vitamin',
      'Heating pad',
      'Massage',
      'Therapy',
      'Medical appointment',
    ],
  ),
];

/// Symptoms surfaced more prominently in perimenopause mode.
const List<String> periSymptoms = [
  'Hot flashes',
  'Night sweats',
  'Brain fog',
  'Joint pain',
  'Insomnia',
  'Mood swings',
];
