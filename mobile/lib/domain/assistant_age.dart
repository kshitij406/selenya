// Who may use the AI assistant.
import 'age.dart';
import 'health_profile.dart';
import 'setting_keys.dart';

/// Only people who are certainly adults, by the same rule as setup. No year, or
/// one that cannot be right, is no.
///
/// A phone that shows a partner's data may hold the partner's year of birth,
/// because the original app stored it over the own one.
bool assistantAllowed({
  required int year,
  HealthProfile? profile,
  Map<String, String> settings = const {},
}) {
  if (settings[SK.partnerViewerMode] == 'true') return false;
  final written = settings[SK.birthYear]?.trim() ?? '';
  final born = [
    ?profile?.birthYear,
    if (written.isNotEmpty) num.tryParse(written) ?? 0,
  ];
  return born.isNotEmpty && born.every((value) => certainlyAdult(value, year));
}
