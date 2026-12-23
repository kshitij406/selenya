import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/relay.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/ui/screens/settings_actions.dart';

import '../support/memory_vault.dart';

class _Notifications implements NotificationService {
  _Notifications(this.answer);
  final String answer;
  List<MaterializedReminderRequest>? scheduled;
  var cancelled = 0;
  @override
  bool get available => true;
  @override
  Future<String> permission({bool request = false}) async => answer;
  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async =>
      scheduled = requests;
  @override
  Future<void> cancelAll() async => cancelled++;
  @override
  Stream<NotificationAction> get actions => const Stream.empty();
}

void main() {
  final now = DateTime(2026, 7, 15, 10);
  late HealthStore store;
  setUp(
    () => store = HealthStore(
      AppDatabase(NativeDatabase.memory()),
      MemoryVault(),
    ),
  );
  tearDown(() => store.close());

  Future<ReminderPreferences> stored() async => storedReminders(
    await store.settings(),
    await store.healthProfile(),
    timeZone: 'Europe/London',
    today: '2026-07-15',
  );

  group('reminders', () {
    test('are scheduled when allowed, and the answer is recorded', () async {
      final service = _Notifications('granted');
      final id = reminderDefinitions.first.id;
      final message = await saveReminders(
        store,
        service,
        updateReminderPlan(await stored(), id, enabled: true),
        now,
        periodDate: null,
        askPermission: true,
      );
      expect(message, 'Private reminder schedule updated on this device.');
      expect(service.scheduled, isNotEmpty);
      expect((await stored()).plan(id).enabled, isTrue);
      final profile = await store.healthProfile();
      expect(profile.section('permissions')['notifications'], 'granted');
      expect(profile.privacy.consentLedger.last['state'], 'granted');
    });

    test('are kept but not scheduled when blocked', () async {
      final service = _Notifications('denied');
      final message = await saveReminders(
        store,
        service,
        updateReminderPlan(
          await stored(),
          reminderDefinitions.first.id,
          enabled: true,
        ),
        now,
        periodDate: null,
      );
      expect(message, contains('blocked in your device settings'));
      expect(service.scheduled, isNull);
      expect(service.cancelled, 1);
    });

    test('never claim to work without a notification service', () async {
      final message = await saveReminders(
        store,
        const UnavailableNotifications(),
        updateReminderPlan(
          await stored(),
          reminderDefinitions.first.id,
          enabled: true,
        ),
        now,
        periodDate: null,
      );
      expect(message, contains('cannot be delivered'));
    });
  });

  test('a PIN must be four digits and is stored only as a hash', () async {
    for (final bad in [null, '', '123', '12345', 'abcd']) {
      expect(await setPin(store, bad), 'PIN must be 4 digits.');
    }
    expect(await store.setting(SK.pinHash), isNull);
    await setPin(store, '4821');
    final settings = await store.settings();
    expect(settings.values, isNot(contains('4821')));
    expect(settings[SK.pinHash], await hashPin('4821', settings[SK.pinSalt]!));
    await removePin(store);
    expect(await store.setting(SK.pinHash), isNull);
  });

  test('a new pregnancy date replaces the old source', () async {
    await setPregnancyDate(store, 'lmp', '2026-05-01', now);
    expect(await store.setting(SK.pregnancyLMP), '2026-05-01');
    await setPregnancyDate(store, 'clinician-edd', '2027-02-10', now);
    expect(await store.setting(SK.pregnancyLMP), isNull);
    var reproductive = (await store.healthProfile()).reproductive;
    expect(reproductive.pregnancyDating!['method'], 'clinician-edd');
    expect(reproductive.pregnancyLmp, isNull);
    await setPregnancyDate(store, 'clinician-edd', '', now);
    reproductive = (await store.healthProfile()).reproductive;
    expect(reproductive.pregnancyDating, isNull);
  });

  test('the delete warning names what is left', () {
    expect(eraseWarning(const []), isNull);
    expect(eraseWarning([RemoteCopy.partner]), contains('partner'));
    expect(
      eraseWarning(RemoteCopy.values),
      allOf(contains('cloud backup'), contains('partner')),
    );
  });
}
