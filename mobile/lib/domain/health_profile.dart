// Versioned onboarding profile. Port of the HealthProfile part of
// app/src/db/schema.ts. Backed by raw JSON so unknown fields survive.
import 'daily_log.dart';

extension type HealthProfile(JsonMap json) {
  String get createdAt => json['createdAt'] as String;
  String get updatedAt => json['updatedAt'] as String;
  String? get displayName => json['displayName'] as String?;
  num? get birthYear => json['birthYear'] as num?;

  /// cycle | ttc | pregnancy | peri
  List<String> get goals => stringList(json['goals']) ?? const [];
  String get primaryGoal => json['primaryGoal'] as String;
  List<String> get conditions => stringList(json['conditions']) ?? const [];

  JsonMap section(String name) =>
      (json[name] as Map?)?.cast<String, Object?>() ?? const {};

  ProfileCycle get cycle => ProfileCycle(section('cycle'));
  ProfileReproductive get reproductive =>
      ProfileReproductive(section('reproductive'));
  ProfileWellbeing get wellbeing => ProfileWellbeing(section('wellbeing'));
  ProfilePrivacy get privacy => ProfilePrivacy(section('privacy'));
  num? get heightCm => section('biometrics')['heightCm'] as num?;
  num? get weightKg => section('biometrics')['weightKg'] as num?;
}

extension type const ProfileCycle(JsonMap json) {
  /// regular | irregular | unsure
  String get regularity => json['regularity'] as String;
  String? get lastPeriodStart => json['lastPeriodStart'] as String?;
  num? get typicalCycleLength => json['typicalCycleLength'] as num?;
  num? get typicalPeriodLength => json['typicalPeriodLength'] as num?;
  String get dateConfidence => json['dateConfidence'] as String;
  List<String> get abnormalities =>
      stringList(json['abnormalities']) ?? const [];
  List<String> get baselineSymptoms =>
      stringList(json['baselineSymptoms']) ?? const [];
  List<String> get hormonalSignals =>
      stringList(json['hormonalSignals']) ?? const [];
}

extension type const ProfileReproductive(JsonMap json) {
  String get contraception => json['contraception'] as String;
  String? get pregnancyLmp => json['pregnancyLmp'] as String?;
  JsonMap? get pregnancyDating =>
      (json['pregnancyDating'] as Map?)?.cast<String, Object?>();
  num? get numberOfBabies => json['numberOfBabies'] as num?;
  String? get tryingSince => json['tryingSince'] as String?;
}

extension type const ProfileWellbeing(JsonMap json) {
  String? get sleepImpact => json['sleepImpact'] as String?;
  List<String> get sleepGoals => stringList(json['sleepGoals']) ?? const [];
  String? get skinImpact => json['skinImpact'] as String?;
  String? get activityImpact => json['activityImpact'] as String?;
  String get activityLevel => json['activityLevel'] as String;
  String get wearable => json['wearable'] as String;
  List<String> get mentalHealthSignals =>
      stringList(json['mentalHealthSignals']) ?? const [];
  List<String> get sexualWellnessGoals =>
      stringList(json['sexualWellnessGoals']) ?? const [];
}

extension type const ProfilePrivacy(JsonMap json) {
  /// unknown | 13-15 | 16-17 | adult
  String get ageBand => json['ageBand'] as String;
  bool get minimumAgeConfirmed => json['minimumAgeConfirmed'] == true;
  List<JsonMap> get consentLedger => [
    for (final item in json['consentLedger'] as List? ?? const [])
      (item as Map).cast<String, Object?>(),
  ];
}

HealthProfile createDefaultHealthProfile(String now) => HealthProfile({
  'id': 'primary',
  'schemaVersion': 2,
  'createdAt': now,
  'updatedAt': now,
  'goals': ['cycle'],
  'primaryGoal': 'cycle',
  'cycle': <String, Object?>{
    'regularity': 'unsure',
    'dateConfidence': 'unknown',
    'abnormalities': <String>[],
    'baselineSymptoms': <String>[],
    'hormonalSignals': <String>[],
  },
  'reproductive': <String, Object?>{'contraception': 'unknown'},
  'conditions': <String>[],
  'wellbeing': <String, Object?>{
    'sleepGoals': <String>[],
    'activityLevel': 'unknown',
    'wearable': 'unknown',
    'mentalHealthSignals': <String>[],
    'sexualWellnessGoals': <String>[],
  },
  'biometrics': <String, Object?>{},
  'permissions': <String, Object?>{
    'motionFitness': 'not-requested',
    'healthData': 'not-requested',
    'notifications': 'not-requested',
  },
  'privacy': <String, Object?>{
    'ageBand': 'unknown',
    'minimumAgeConfirmed': false,
    'localOnly': true,
    'onboardingVersion': 2,
    'consentLedger': <Object?>[],
  },
});

const List<String> _sections = [
  'cycle',
  'reproductive',
  'wellbeing',
  'biometrics',
  'permissions',
  'privacy',
];

JsonMap _withoutNulls(Map<Object?, Object?>? value) => {
  for (final entry in (value ?? const {}).entries)
    if (entry.value != null) entry.key as String: entry.value,
};

/// Merges a partial profile with every current default, so older stored
/// versions stay readable when new optional fields ship.
HealthProfile normalizeHealthProfile(JsonMap profile, String now) {
  final defaults = createDefaultHealthProfile(now).json;
  final patch = _withoutNulls(profile);
  final goals = (stringList(patch['goals']) ?? ['cycle']).toSet().toList();
  final primaryGoal =
      patch['primaryGoal'] as String? ?? goals.firstOrNull ?? 'cycle';
  if (!goals.contains(primaryGoal)) goals.insert(0, primaryGoal);

  return HealthProfile({
    ...defaults,
    ...patch,
    'id': 'primary',
    'schemaVersion': 2,
    'goals': goals,
    'primaryGoal': primaryGoal,
    for (final section in _sections)
      section: <String, Object?>{
        ...defaults[section] as JsonMap,
        ..._withoutNulls(patch[section] as Map?),
      },
  });
}

/// Applies a partial edit on top of [existing] the way `putHealthProfile`
/// does: nested sections merge, everything else replaces.
HealthProfile mergeHealthProfile(
  HealthProfile? existing,
  JsonMap patch,
  String now,
) => normalizeHealthProfile({
  ...?existing?.json,
  ...patch,
  for (final section in _sections)
    section: <String, Object?>{
      ...?existing?.section(section),
      ...?(patch[section] as Map?)?.cast<String, Object?>(),
    },
  'createdAt': patch['createdAt'] ?? existing?.createdAt,
  'updatedAt': now,
}, now);

num? _optionalFiniteNumber(String? value) {
  if (value == null || value.isEmpty) return null;
  final text = value.trim();
  final parsed = text.isEmpty ? 0 : num.tryParse(text);
  return parsed != null && parsed.isFinite ? parsed : null;
}

const Set<String> goalIds = {'cycle', 'ttc', 'pregnancy', 'peri'};

/// Profile for installs that predate the profile record.
HealthProfile healthProfileFromLegacySettings(
  Map<String, String> legacy,
  String now,
) {
  final rawGoal = legacy['goal'];
  final goal = goalIds.contains(rawGoal) ? rawGoal! : 'cycle';
  final lmp = legacy['pregnancyLMP'];
  return normalizeHealthProfile({
    'birthYear': _optionalFiniteNumber(legacy['birthYear']),
    'goals': [goal],
    'primaryGoal': goal,
    'cycle': {
      'lastPeriodStart': lmp,
      'typicalCycleLength': _optionalFiniteNumber(legacy['cycleLength']),
      'dateConfidence': lmp != null && lmp.isNotEmpty ? 'known' : 'unknown',
    },
    'reproductive': {'pregnancyLmp': lmp},
    'createdAt': now,
    'updatedAt': now,
  }, now);
}
