// Platform features that stage 2 connects: biometrics, Apple Health,
// notifications, home screen widgets and report printing. Until then the app uses the
// `Unavailable…` versions, which report themselves as unavailable.
import '../domain/engine/reminders.dart';
import '../domain/health_import.dart';
import '../domain/widget_snapshot.dart';

class BiometricStatus {
  const BiometricStatus({
    required this.available,
    required this.enrolled,
    required this.kind,
    this.reason,
  });
  final bool available;
  final bool enrolled;

  /// face | fingerprint | iris | device-credential | none
  final String kind;
  final String? reason;
  bool get usable => available && enrolled;
}

/// Outcome of a biometric prompt. [errorCode] is null on success.
typedef BiometricResult = ({bool authenticated, String? errorCode});

abstract interface class BiometricService {
  Future<BiometricStatus> status();
  Future<BiometricResult> authenticate(String reason);
}

const List<String> healthDataTypes = [
  'menstrualFlow',
  'basalBodyTemperature',
  'ovulationTest',
  'weight',
  'sleep',
  'steps',
];

class HealthPlatformStatus {
  const HealthPlatformStatus({
    required this.available,
    required this.authorization,
    this.supportedTypes = const [],
    this.grantedTypes = const [],
    this.reason,
  });
  final bool available;

  /// not-determined | requested | granted | partial | denied | unavailable
  final String authorization;
  final List<String> supportedTypes;
  final List<String> grantedTypes;
  final String? reason;
}

/// Read-only import from Apple Health. Android has no health import.
abstract interface class HealthDataService {
  Future<HealthPlatformStatus> status();
  Future<HealthPlatformStatus> requestAccess(List<String> types);
  Future<List<HealthSample>> importSamples({
    required List<String> types,
    required String startDate,
    required String endDate,
  });
}

class NotificationAction {
  const NotificationAction({
    required this.action,
    required this.reminderId,
    required this.occurrenceKey,
    required this.route,
  });

  /// open | complete | snooze
  final String action;
  final String reminderId;
  final String occurrenceKey;
  final String route;
}

abstract interface class NotificationService {
  bool get available;

  /// not-requested | granted | denied
  Future<String> permission({bool request = false});

  /// Replaces every reminder scheduled earlier.
  Future<void> schedule(List<MaterializedReminderRequest> requests);
  Future<void> cancelAll();
  Stream<NotificationAction> get actions;
}

abstract interface class WidgetService {
  Future<bool> available();
  Future<void> publish(CycleWidgetSnapshot snapshot);

  /// Removes the summary, so the widget shows nothing about the user.
  Future<void> clear();
}

/// Prints a report or shares it as a PDF, through the system's own screens.
abstract interface class ReportService {
  bool get available;
  Future<void> print(String title);
  Future<void> share(String title);
}

class UnavailableReports implements ReportService {
  const UnavailableReports();
  @override
  bool get available => false;
  @override
  Future<void> print(String title) =>
      throw UnsupportedError('Reports cannot be printed in this version.');
  @override
  Future<void> share(String title) =>
      throw UnsupportedError('Reports cannot be shared in this version.');
}

class UnavailableBiometrics implements BiometricService {
  const UnavailableBiometrics();
  @override
  Future<BiometricStatus> status() async => const BiometricStatus(
    available: false,
    enrolled: false,
    kind: 'none',
    reason: 'Biometric unlock is not available in this version.',
  );
  @override
  Future<BiometricResult> authenticate(String reason) async =>
      (authenticated: false, errorCode: 'UNAVAILABLE');
}

class UnavailableHealthData implements HealthDataService {
  const UnavailableHealthData();
  static const _status = HealthPlatformStatus(
    available: false,
    authorization: 'unavailable',
    reason: 'Apple Health import is not available in this version.',
  );
  @override
  Future<HealthPlatformStatus> status() async => _status;
  @override
  Future<HealthPlatformStatus> requestAccess(List<String> types) async =>
      _status;
  @override
  Future<List<HealthSample>> importSamples({
    required List<String> types,
    required String startDate,
    required String endDate,
  }) async => const [];
}

class UnavailableNotifications implements NotificationService {
  const UnavailableNotifications();
  @override
  bool get available => false;
  @override
  Future<String> permission({bool request = false}) async => 'not-requested';
  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Stream<NotificationAction> get actions => const Stream.empty();
}

class UnavailableWidgets implements WidgetService {
  const UnavailableWidgets();
  @override
  Future<bool> available() async => false;
  @override
  Future<void> publish(CycleWidgetSnapshot snapshot) async {}
  @override
  Future<void> clear() async {}
}
