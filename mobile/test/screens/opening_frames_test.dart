// Pictures of the opening, frame by frame, to look at. Only with SHOTS set.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/opening.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

const _folder = String.fromEnvironment('SHOTS');

void main() {
  for (final (name, settings) in [
    ('ring', onboarded),
    ('lock', {...onboarded, SK.pinHash: 'x', SK.pinSalt: 'y'}),
    ('setup', <String, String>{}),
  ]) {
    testApp('opening $name', (app) async {
      if (_folder.isEmpty) return;
      recordHaptics(app.tester);
      app.opening = true;
      if (settings.isNotEmpty) {
        await app.seed(settings: settings, logs: periodLogs);
      }
      await app.start();
      var at = 0;
      Future<void> shoot() async {
        final view = app.tester.binding.renderViews.first;
        final layer = view.debugLayer! as OffsetLayer;
        final image = await layer.toImage(view.paintBounds, pixelRatio: 0.7);
        await expectLater(
          image,
          matchesGoldenFile(
            '$_folder/$name-${at.toString().padLeft(4, '0')}.png',
          ),
        );
        image.dispose();
      }

      Future<void> run() async {
        var after = 0;
        while (after < 8) {
          await shoot();
          await app.tester.pump(const Duration(milliseconds: 50));
          at += 50;
          final phase = app.container.read(openingProvider).phase;
          if (phase == OpeningPhase.waiting || phase == OpeningPhase.done) {
            after += 4;
          }
        }
      }

      await run();
      if (name == 'lock') {
        app.container.read(sessionProvider.notifier).unlock();
        await app.tester.pump();
        await run();
      }
      await app.settle();
    });
  }
}
