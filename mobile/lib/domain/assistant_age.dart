// Who may use the AI assistant.
import 'health_profile.dart';
import 'setting_keys.dart';

/// Only people who are certainly 18 or over. Selenya knows the year of birth and
/// not the day, so someone who turns 18 in [year] may still be 17 and has to
/// wait for the next year. No year, or one that cannot be right, is no.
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
  return born.isNotEmpty &&
      born.every((value) => year - value >= 19 && year - value <= 120);
}
