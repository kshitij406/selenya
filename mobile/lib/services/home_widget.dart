import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/widget_snapshot.dart';
import 'native_services.dart';

/// The home screen widget, through LunaraCycleWidgetProvider.kt.
class PlatformWidgets implements WidgetService {
  const PlatformWidgets();
  static const _channel = MethodChannel('app.lunara.mobile/widget');

  @override
  Future<bool> available() async => true;
  @override
  Future<void> publish(CycleWidgetSnapshot snapshot) => _channel.invokeMethod(
    'publish',
    {'snapshot': jsonEncode(snapshot.toJson())},
  );
  @override
  Future<void> clear() => _channel.invokeMethod('clear');
}
