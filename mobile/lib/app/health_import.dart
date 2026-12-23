import '../data/health_store.dart';
import '../domain/daily_log.dart';
import '../domain/engine/cycle.dart';
import '../domain/health_import.dart';
import '../services/native_services.dart';

/// Reads up to two years of period records from Apple Health. The result is
/// null when nothing could be read; the status says why.
Future<(HealthPlatformStatus, HealthImportResult?)> importApplePeriods(
  HealthDataService health,
  HealthStore store,
  ISODate today,
) async {
  const types = ['menstrualFlow'];
  var status = await health.status();
  if (!status.available) return (status, null);
  status = await health.requestAccess(types);
  if (const {'unavailable', 'denied'}.contains(status.authorization)) {
    return (status, null);
  }
  final samples = await health.importSamples(
    types: types,
    startDate: addDays(today, -730),
    endDate: today,
  );
  return (status, await store.applyHealthSamples(samples, 'apple-health'));
}

/// The permission state kept in the profile.
String healthPermissionState(String authorization) => switch (authorization) {
  'granted' || 'partial' => 'granted',
  'requested' => 'requested',
  'denied' => 'denied',
  _ => 'not-requested',
};

/// Replaces the user's decision about [purpose] in the consent list.
List<JsonMap> withConsent(
  List<JsonMap> ledger,
  String purpose,
  String state,
  String decidedAt,
) => [
  for (final item in ledger)
    if (item['purpose'] != purpose) item,
  {'purpose': purpose, 'state': state, 'version': 1, 'decidedAt': decidedAt},
];
