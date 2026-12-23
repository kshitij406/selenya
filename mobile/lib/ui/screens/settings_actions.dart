// What the Settings buttons do, without any widgets. Each returns the message
// to show. Port of the functions in app/src/screens/Settings.tsx.
import '../../app/health_import.dart';
import '../../data/crypto.dart';
import '../../data/health_store.dart';
import '../../data/relay.dart';
import '../../data/transfer.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/reminder_preferences.dart';
import '../../domain/engine/reminders.dart';
import '../../domain/health_profile.dart';
import '../../domain/js_text.dart';
import '../../domain/pregnancy_end.dart';
import '../../domain/setting_keys.dart';
import '../../services/native_services.dart';

typedef DatingOption = ({String method, String label, String dateLabel});

const List<DatingOption> datingSources = [
  (
    method: 'clinician-edd',
    label: 'Due date assigned by my clinician',
    dateLabel: 'Clinician-assigned due date',
  ),
  (
    method: 'lmp',
    label: 'First day of last period',
    dateLabel: 'First day of last period',
  ),
  (
    method: 'conception',
    label: 'Conception date',
    dateLabel: 'Conception date',
  ),
  (
    method: 'ivf-day-3',
    label: 'IVF day-3 embryo transfer',
    dateLabel: 'Day-3 embryo-transfer date',
  ),
  (
    method: 'ivf-day-5',
    label: 'IVF day-5 embryo transfer',
    dateLabel: 'Day-5 embryo-transfer date',
  ),
];

({ISODate first, ISODate last}) datingBounds(String method, ISODate today) =>
    method == 'clinician-edd'
    ? (first: addDays(today, -21), last: addDays(today, 300))
    : (first: addDays(today, -300), last: today);

/// Returns a message only when something is still missing.
Future<String?> setGoal(
  HealthStore store,
  HealthProfile profile,
  String goal, {
  required bool hasPregnancyDate,
}) async {
  await store.setSetting(SK.goal, goal);
  await store.putHealthProfile({
    'primaryGoal': goal,
    'goals': [
      goal,
      for (final other in profile.goals)
        if (other != goal) other,
    ],
  });
  return goal == 'pregnancy' && !hasPregnancyDate
      ? 'Add a pregnancy date to see your week.'
      : null;
}

/// Ends the pregnancy: no weeks, countdown or estimates from here on. Reminders
/// go off too, except the two that someone may depend on.
Future<void> endPregnancy(
  HealthStore store,
  NotificationService notifications,
  ReminderPreferences reminders,
  PregnancyEnd kind, {
  required bool showsHistory,
  required ISODate today,
  required DateTime now,
}) async {
  await store.transaction(() async {
    final profile = await store.healthProfile();
    final lmp = await store.setting(SK.pregnancyLMP);
    await setGoal(store, profile, 'cycle', hasPregnancyDate: true);
    await store.putHealthProfile({
      'reproductive': {
        'pregnancyEnd': {
          'kind': kind.name,
          'date': today,
          'paused': true,
          'showsHistory': showsHistory,
          'dating': ?profile.reproductive.pregnancyDating,
          'lmp': ?(profile.reproductive.pregnancyLmp ?? lmp),
        },
        'pregnancyDating': null,
        'pregnancyLmp': null,
      },
    });
    await store.removeSetting(SK.pregnancyLMP);
  });
  // First, so that one already waiting cannot ring if the rest fails.
  if (notifications.available) await notifications.cancelAll();
  await saveReminders(
    store,
    notifications,
    ReminderPreferences(
      privatePreviews: reminders.privatePreviews,
      quietHours: reminders.quietHours,
      plans: [
        for (final plan in reminders.plans)
          _keptAfterPregnancy.contains(plan.id)
              ? plan
              : plan.copyWith(enabled: false),
      ],
    ),
    now,
    periodDate: null,
  );
}

const _keptAfterPregnancy = {'settings-medication', 'settings-contraception'};

/// Changes what was chosen when the pregnancy ended.
Future<void> changeEndedPregnancy(
  HealthStore store,
  EndedPregnancy ended, {
  bool? paused,
  bool? showsHistory,
}) => store.putHealthProfile({
  'reproductive': {
    'pregnancyEnd': {
      ...ended.json,
      'paused': ?paused,
      'showsHistory': ?showsHistory,
    },
  },
});

/// Puts the pregnancy back as it was. Reminders stay off.
Future<void> undoPregnancyEnd(HealthStore store, EndedPregnancy ended) =>
    store.transaction(() async {
      await setGoal(
        store,
        await store.healthProfile(),
        'pregnancy',
        hasPregnancyDate: true,
      );
      await store.putHealthProfile({
        'reproductive': {
          'pregnancyEnd': null,
          'pregnancyDating': ended.dating,
          'pregnancyLmp': ended.lmp,
        },
      });
      if (ended.lmp case final lmp?) {
        await store.setSetting(SK.pregnancyLMP, lmp);
      }
    });

/// An empty [date] clears the pregnancy timeline.
Future<String> setPregnancyDate(
  HealthStore store,
  String method,
  ISODate date,
  DateTime now,
) async {
  if (date.isEmpty) {
    await store.removeSetting(SK.pregnancyLMP);
    await store.putHealthProfile({
      'reproductive': {'pregnancyDating': null, 'pregnancyLmp': null},
    });
    return 'Pregnancy dating source cleared.';
  }
  final dating = resolvePregnancyDating(
    PregnancyDatingInput(
      method: method,
      date: date,
      clinicianConfirmed: method == 'clinician-edd',
    ),
  );
  await store.putHealthProfile({
    'reproductive': {
      'pregnancyDating': {...dating.toJson(), 'updatedAt': jsIsoString(now)},
      'pregnancyLmp': method == 'lmp' ? date : null,
    },
  });
  method == 'lmp'
      ? await store.setSetting(SK.pregnancyLMP, date)
      : await store.removeSetting(SK.pregnancyLMP);
  return dating.provisional
      ? 'Pregnancy timeline updated with a provisional estimate.'
      : 'Pregnancy timeline updated with the clinician-assigned due date.';
}

Future<String> setPin(HealthStore store, String? pin) async {
  if (pin == null || !RegExp(r'^\d{4}$').hasMatch(pin)) {
    return 'PIN must be 4 digits.';
  }
  final salt = newSalt();
  final hash = await hashPin(pin, salt);
  await store.transaction(() async {
    await store.setSetting(SK.pinSalt, salt);
    await store.setSetting(SK.pinHash, hash);
  });
  return 'PIN lock enabled.';
}

Future<String> removePin(HealthStore store) async {
  await store.removeSetting(SK.pinHash);
  await store.removeSetting(SK.pinSalt);
  await store.removeSetting(SK.biometricLock);
  return 'PIN lock removed.';
}

Future<String> restoreCloudBackup(
  HealthStore store,
  RelayClient relay,
  String endpoint,
  String code, {
  ConfirmImport? confirm,
}) async {
  final normalized = normalizeRecoveryCode(code);
  final days = await relay.restoreBackup(
    store,
    endpoint,
    normalized,
    confirm: confirm,
  );
  await store.setSetting(SK.recoveryCode, normalized);
  await store.setSetting(SK.backupEndpoint, endpoint);
  return 'Restored $days days.';
}

/// What to tell the user after everything on the device is gone.
String? eraseWarning(List<RemoteCopy> failed) {
  if (failed.isEmpty) return null;
  final names = [
    for (final copy in failed)
      copy == RemoteCopy.backup
          ? 'your encrypted cloud backup'
          : 'the encrypted copy shared with your partner',
  ].join(' and ');
  return 'Everything on this device was deleted, but $names could not be '
      'removed from the backup server. ${failed.length == 1 ? 'It' : 'They'} '
      'may still be stored there. The server cannot read encrypted copies. '
      'Contact whoever runs that server to have them removed.';
}

/// The device's saved reminders, or the defaults.
ReminderPreferences storedReminders(
  Map<String, String> settings,
  HealthProfile profile, {
  required String timeZone,
  required ISODate today,
}) {
  final permission = profile.section('permissions')['notifications'];
  return parseReminderPreferences(
    settings[reminderSettingsKey],
    timeZone: timeZone,
    startDate: today,
    permission: permission is String && permission != 'requested'
        ? permission
        : 'not-requested',
    legacyTime: settings[SK.reminderTime],
  );
}

/// Saves reminder settings and replaces the scheduled notifications.
Future<String> saveReminders(
  HealthStore store,
  NotificationService notifications,
  ReminderPreferences preferences,
  DateTime now, {
  required ISODate? periodDate,
  bool askPermission = false,
}) async {
  final anyEnabled = preferences.plans.any((plan) => plan.enabled);
  final profile = await store.healthProfile();
  final stored = profile.section('permissions')['notifications'];
  var permission = stored == 'granted' || stored == 'denied'
      ? stored as String
      : 'not-requested';
  var next = preferences;
  if (!notifications.available) {
    permission = 'not-requested';
    next = withReminderPermission(preferences, permission);
  } else if (anyEnabled) {
    permission = await notifications.permission(request: askPermission);
    next = withReminderPermission(preferences, permission);
  }
  await store.setSetting(
    reminderSettingsKey,
    serializeReminderPreferences(next),
  );
  // The old single reminder has been turned into a plan by now.
  await store.removeSetting(SK.reminderEmail);
  await store.removeSetting(SK.reminderTime);

  if (!notifications.available) {
    return anyEnabled
        ? 'Saved on this device. Reminders cannot be delivered in this version, so nothing will be shown yet.'
        : 'All local reminders are off.';
  }
  anyEnabled && permission == 'granted'
      ? await notifications.schedule(
          planReminders(withPeriodDate(next, periodDate).plans, now: now),
        )
      : await notifications.cancelAll();
  if (permission != 'not-requested') {
    await store.putHealthProfile({
      'permissions': {'notifications': permission},
      'privacy': {
        'consentLedger': withConsent(
          profile.privacy.consentLedger,
          'notifications',
          permission == 'granted' ? 'granted' : 'declined',
          jsIsoString(now),
        ),
      },
    });
  }
  if (!anyEnabled) return 'All local reminders are off.';
  return permission == 'denied'
      ? 'Saved locally, but notifications are blocked in your device settings.'
      : 'Private reminder schedule updated on this device.';
}

/// Records the answer to the health permission question.
Future<void> recordHealthDecision(
  HealthStore store,
  String authorization,
  DateTime now,
) async {
  final profile = await store.healthProfile();
  await store.putHealthProfile({
    'permissions': {'healthData': healthPermissionState(authorization)},
    'privacy': {
      'consentLedger': withConsent(
        profile.privacy.consentLedger,
        'health-import',
        switch (authorization) {
          'denied' => 'declined',
          'granted' || 'partial' || 'requested' => 'granted',
          _ => 'not-requested',
        },
        jsIsoString(now),
      ),
    },
  });
}
