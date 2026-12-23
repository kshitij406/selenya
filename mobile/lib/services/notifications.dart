import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/daily_log.dart';
import '../domain/engine/reminders.dart';
import 'native_services.dart';

/// Reminders shown by the phone itself. Done and Snooze open the app, as they
/// did in the original, because only the running app can open the database.
class PlatformNotifications implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _actions = StreamController<NotificationAction>();
  Future<void>? _ready;

  /// From the original app, so a choice made in the phone's settings stays.
  static const _channelId = 'lunara-gentle-reminders';
  static const _category = 'lunara-local-reminder';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Gentle reminders',
      channelDescription: 'Private, generic reminders from Selenya',
      visibility: NotificationVisibility.private,
      actions: [
        AndroidNotificationAction('complete', 'Done', showsUserInterface: true),
        AndroidNotificationAction(
          'snooze',
          'Snooze 15 min',
          showsUserInterface: true,
        ),
      ],
    ),
    iOS: DarwinNotificationDetails(categoryIdentifier: _category),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<void> _start() => _ready ??= () async {
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              _category,
              actions: [
                for (final (id, title) in [
                  ('complete', 'Done'),
                  ('snooze', 'Snooze 15 min'),
                ])
                  DarwinNotificationAction.plain(
                    id,
                    title,
                    options: {DarwinNotificationActionOption.foreground},
                  ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: _received,
    );
    // The tap that started the app is not reported to the callback above.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _received(launch!.notificationResponse!);
    }
  }();

  void _received(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null) return;
    final data = jsonDecode(payload) as JsonMap;
    _actions.add(
      NotificationAction(
        action: switch (response.actionId) {
          'complete' || 'snooze' => response.actionId!,
          _ => 'open',
        },
        reminderId: data['reminderId'] as String,
        occurrenceKey: data['occurrenceKey'] as String?,
        route: data['route'] as String,
      ),
    );
  }

  @override
  bool get available => true;

  @override
  Stream<NotificationAction> get actions {
    unawaited(_start());
    return _actions.stream;
  }

  @override
  Future<String> permission({bool request = false}) async {
    await _start();
    final granted =
        await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
    if (granted) return 'granted';
    if (!request) return 'denied';
    final answer =
        await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, sound: true) ??
        false;
    return answer ? 'granted' : 'denied';
  }

  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async {
    await _start();
    // Leaves a reminder that is on screen right now alone.
    await _plugin.cancelAllPendingNotifications();
    for (final request in requests) {
      await _plugin.zonedSchedule(
        id: request.id,
        title: request.title,
        body: request.body,
        // In the plan's own zone, so a repeat keeps its time when clocks change.
        scheduledDate: tz.TZDateTime.from(
          DateTime.parse(request.fireAt),
          reminderLocation(request.timeZone),
        ),
        matchDateTimeComponents: switch (request.repeats) {
          'daily' => DateTimeComponents.time,
          'weekly' => DateTimeComponents.dayOfWeekAndTime,
          _ => null,
        },
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({
          'reminderId': request.reminderId,
          // A repeat is for many days. The app works out which one was tapped.
          if (request.repeats == null) 'occurrenceKey': request.occurrenceKey,
          'route': request.route,
        }),
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _start();
    await _plugin.cancelAll();
  }
}
