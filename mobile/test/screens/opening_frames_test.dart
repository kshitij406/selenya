// Pictures of the opening, frame by frame, to look at. Only with SHOTS set.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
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

  testApp('growing', (app) async {
    if (_folder.isEmpty) return;
    recordHaptics(app.tester);
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    Future<void> frames(String name) async {
      for (var i = 0; i < 9; i++) {
        final view = app.tester.binding.renderViews.first;
        final image = await (view.debugLayer! as OffsetLayer).toImage(
          view.paintBounds,
          pixelRatio: 0.7,
        );
        await expectLater(image, matchesGoldenFile('$_folder/$name-$i.png'));
        image.dispose();
        await app.tester.pump(const Duration(milliseconds: 45));
      }
      await app.settle();
    }

    await app.tester.tap(find.bySemanticsLabel('Log today'));
    await app.tester.pump();
    await app.tester.pump(const Duration(milliseconds: 10));
    await frames('a-sheet');
    await app.tester.tap(find.bySemanticsLabel('Close').last);
    await app.tester.pump();
    await frames('b-sheet-close');
    final row = find.textContaining('Period estimate');
    await app.tester.ensureVisible(row);
    await app.tester.pump();
    await app.tester.tap(row);
    await app.tester.pump();
    await app.tester.pump(const Duration(milliseconds: 10));
    await frames('c-card');
    await app.tester.tap(find.bySemanticsLabel('Back'));
    await app.tester.pump();
    await frames('d-card-back');
  });

  testApp('month', (app) async {
    if (_folder.isEmpty) return;
    recordHaptics(app.tester);
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    Future<void> frame(String name) async {
      final view = app.tester.binding.renderViews.first;
      final image = await (view.debugLayer! as OffsetLayer).toImage(
        view.paintBounds,
        pixelRatio: 0.7,
      );
      await expectLater(image, matchesGoldenFile('$_folder/$name.png'));
      image.dispose();
    }

    await frame('m-0');
    final finger = await app.tester.startGesture(const Offset(200, 120));
    for (var i = 1; i <= 4; i++) {
      await finger.moveBy(const Offset(0, 50));
      await app.tester.pump(const Duration(milliseconds: 40));
      await frame('m-$i');
    }
    await finger.up();
    await app.settle();
    await frame('m-5');
    await app.openLog();
    await app.tap(find.byKey(const ValueKey('Cramps')));
    await app.settle();
    await frame('m-6');
    await app.tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -260),
    );
    await app.settle();
    await frame('m-7');
  });
}
