import 'dart:async';

import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/services/native_services.dart';

/// A phone that allows notifications and remembers what it should show.
class FakePhone implements NotificationService {
  final taps = StreamController<NotificationAction>();
  String answer = 'granted';
  List<MaterializedReminderRequest>? scheduled;
  @override
  bool get available => true;
  @override
  Future<String> permission({bool request = false}) async => answer;
  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async =>
      scheduled = requests;
  @override
  Future<void> cancelAll() async => scheduled = null;
  @override
  Stream<NotificationAction> get actions => taps.stream;

  /// How often [reminderId] shows on [date] when nobody opens the app.
  int rings(String reminderId, String date) {
    final day = DateTime.parse('${date}T00:00:00Z');
    return scheduled!.where((request) {
      if (request.reminderId != reminderId) return false;
      final first = DateTime.parse(request.fireAt.substring(0, 10));
      final from = DateTime.utc(first.year, first.month, first.day);
      return switch (request.toJson()['repeats']) {
        'daily' => !day.isBefore(from),
        'weekly' => !day.isBefore(from) && day.weekday == from.weekday,
        _ => day == from,
      };
    }).length;
  }
}
