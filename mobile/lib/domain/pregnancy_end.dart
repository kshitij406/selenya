// The end of a pregnancy, as the user told it. Not in the original.
import 'engine/cycle.dart';
import 'health_profile.dart';

/// Whether the app offers it. Must stay false in every build until a clinician
/// has reviewed docs/CLINICAL_REVIEW.md and the owner has confirmed that.
const pregnancyEndReviewed = false;

/// How long the pregnancy safety questions stay after the end.
const daysAfterPregnancy = 365;

/// How the user said that a pregnancy ended. Only [loss] may be called a loss.
enum PregnancyEnd {
  born('My baby was born'),
  loss('I had a loss'),
  ended('The pregnancy ended'),
  notSaid('I’d rather not say');

  const PregnancyEnd(this.label);
  final String label;
}

/// Kept in the profile under `reproductive.pregnancyEnd`.
extension type const EndedPregnancy(Map<String, Object?> json) {
  PregnancyEnd get kind =>
      PregnancyEnd.values.asNameMap()[json['kind']] ?? PregnancyEnd.notSaid;

  /// The day the user said it. The app does not ask for more.
  ISODate get date => json['date']! as String;

  /// True until the user turns predictions back on.
  bool get paused => json['paused'] == true;
  bool get showsHistory => json['showsHistory'] == true;

  /// The stored date source of that pregnancy, moved here so that nothing goes
  /// on counting weeks and a mistake can be undone.
  Map<String, Object?>? get dating =>
      (json['dating'] as Map?)?.cast<String, Object?>();
  String? get lmp => json['lmp'] as String?;
}

/// Whether an imported [value] can be used.
bool isPregnancyEnd(Object? value) =>
    value is Map &&
    value['date'] is String &&
    isCalendarDate(value['date'] as String) &&
    (value['dating'] == null || value['dating'] is Map) &&
    (value['lmp'] == null || value['lmp'] is String);

/// The last pregnancy that ended, or null without one and in a new pregnancy.
EndedPregnancy? endedPregnancy(HealthProfile? profile) {
  if (profile == null || profile.json['primaryGoal'] == 'pregnancy') {
    return null;
  }
  final stored = profile.section('reproductive')['pregnancyEnd'];
  return isPregnancyEnd(stored)
      ? EndedPregnancy((stored! as Map).cast<String, Object?>())
      : null;
}
