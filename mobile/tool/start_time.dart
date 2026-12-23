// Measures how long the app takes to open: until the first page or the PIN pad
// can be used, and how long each frame took until then. Prints only times.
//   flutter build apk --profile --target tool/start_time.dart
//   adb logcat -s flutter | grep START
import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:selenya/main.dart' as app;

final _clock = Stopwatch();
final _frames = <FrameTiming>[];

bool _usable() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return false;
  var found = false;
  void look(Element element) {
    if (found) return;
    final widget = element.widget;
    if (widget is RichText) {
      final text = widget.text.toPlainText();
      if (text == 'Enter your PIN' || text == 'Cycles') found = true;
    }
    element.debugVisitOnstageChildren(look);
  }

  look(root);
  return found;
}

String _spread(Iterable<Duration> times) {
  final sorted = [for (final time in times) time.inMicroseconds / 1000]..sort();
  if (sorted.isEmpty) return 'none';
  String at(double part) =>
      sorted[((sorted.length - 1) * part).round()].toStringAsFixed(1);
  return 'median ${at(0.5)} p90 ${at(0.9)} worst ${at(1)}';
}

void main() {
  _clock.start();
  app.main();
  WidgetsBinding.instance.addTimingsCallback(_frames.addAll);
  Timer.periodic(const Duration(milliseconds: 20), (timer) {
    if (!_usable()) return;
    timer.cancel();
    final ready = _clock.elapsedMilliseconds;
    Timer(const Duration(milliseconds: 1500), () {
      debugPrint(
        'START usable $ready ms, ${_frames.length} frames, '
        'build ${_spread(_frames.map((frame) => frame.buildDuration))}, '
        'raster ${_spread(_frames.map((frame) => frame.rasterDuration))}',
      );
    });
  });
}
