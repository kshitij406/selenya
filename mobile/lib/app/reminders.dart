// Keeps the phone's scheduled reminders in step with the saved settings, and
// carries out what is tapped on a reminder.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_store.dart';
import '../domain/dates.dart';
import '../domain/engine/cycle.dart';
import '../domain/engine/reminder_preferences.dart';
import '../domain/engine/reminders.dart';
import '../services/native_services.dart';
import '../ui/screens/settings_actions.dart';
import '../ui/screens/summary.dart' show summaryProvider;
import 'providers.dart';
import 'router.dart';

final reminderRunnerProvider = Provider<ReminderRunner>((ref) {
  final runner = ReminderRunner(ref);
  ref.onDispose(runner.dispose);
  return runner;
});

/// When the period reminder rings. Null without an estimate.
final periodReminderProvider = Provider<ISODate?>((ref) {
  final forecast = ref.watch(summaryProvider)?.model.forecast;
  return forecast == null ? null : periodReminderDate(forecast);
});

class ReminderRunner {
  ReminderRunner(this._ref);
  final Ref _ref;
  StreamSubscription<NotificationAction>? _taps;
  Future<void> _queue = Future.value();

  void dispose() => unawaited(_taps?.cancel());

  /// Call once the data is ready. Every start plans again: the original app's
  /// reminders do not survive the update, and the time zone may have changed.
  void start() {
    if (!_ref.read(notificationsProvider).available) return;
    _enqueue(_reschedule);
    // A logged period, a pause or a new day can move the estimate.
    _ref.listen(periodReminderProvider, (_, _) => _enqueue(_reschedule));
    _taps ??= _ref
        .read(notificationsProvider)
        .actions
        .listen((tap) => _enqueue(() => _handle(tap)));
  }

  /// One at a time, so two quick taps cannot overwrite each other.
  void _enqueue(Future<void> Function() task) {
    // A reminder that cannot be planned must not stop the app from opening.
    _queue = _queue.then((_) => task()).onError<Object>((_, _) {});
  }

  DateTime get _now => _ref.read(clockProvider)();
  HealthStore get _store => _ref.read(storeProvider);

  Future<ReminderPreferences> _preferences() async => storedReminders(
    await _store.settings(),
    await _store.healthProfile(),
    timeZone: await _ref.read(deviceProvider).timeZone(),
    // From yesterday, so a snooze just after midnight still belongs to its day.
    today: addDays(isoDateOf(_now), -1),
  );

  Future<void> _reschedule() async {
    final preferences = await _preferences();
    if (!preferences.plans.any((plan) => plan.enabled)) return;
    final notifications = _ref.read(notificationsProvider);
    // The phone's own answer counts, it may have changed in its settings.
    if (await notifications.permission() != 'granted') return;
    await notifications.schedule(
      planReminders(
        withPeriodDate(
          withReminderPermission(preferences, 'granted'),
          _ref.read(periodReminderProvider),
        ).plans,
        now: _now,
      ),
    );
  }

  Future<void> _handle(NotificationAction tap) async {
    if (tap.action == 'open') {
      if (tap.route == 'pregnancy') {
        unawaited(_ref.read(routerProvider).push(Routes.pregnancy));
      }
      return;
    }
    final preferences = await _preferences();
    final plan = preferences.plans
        .where((plan) => plan.id == tap.reminderId)
        .firstOrNull;
    if (plan == null) return;
    final key = tap.occurrenceKey ?? latestOccurrenceKey(plan, _now);
    if (key == null) return;
    if (tap.action == 'snooze' && _isSnoozed(plan, key)) return;
    await _store.setSetting(
      reminderSettingsKey,
      serializeReminderPreferences(
        applyReminderAction(
          preferences,
          reminderId: tap.reminderId,
          occurrenceKey: key,
          action: tap.action == 'complete'
              ? ReminderAction.complete
              : ReminderAction.snooze,
          now: _now,
        ),
      ),
    );
    await _reschedule();
  }

  /// Android can report the tap that started the app again when it restores it.
  bool _isSnoozed(ReminderPlan plan, String key) {
    final until = plan.occurrenceRecords?[key]?.snoozedUntil;
    return until != null && DateTime.parse(until).isAfter(_now);
  }
}
