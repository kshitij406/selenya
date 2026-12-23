import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/opening.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/ui/design/haptics.dart';
import 'package:selenya/ui/design/lab.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/screens/feel_examples.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

Future<void> _open(TestApp app) async {
  addTearDown(Lab.reset);
  await app.seed(settings: onboarded, logs: periodLogs);
  await app.start();
  await app.open(Routes.haptics);
  await app.tap(find.text('Feel lab'));
}

void main() {
  testApp('has every example, and stores and shows nothing about the user', (
    app,
  ) async {
    recordHaptics(app.tester);
    await _open(app);
    final before = await app.tester.runAsync(app.store.settings);
    final list = find.byType(Scrollable).first;
    for (final example in feelExamples) {
      await app.tester.scrollUntilVisible(
        find.text('${example.number}. ${example.name}'),
        200,
        scrollable: list,
      );
    }
    await app.settle();
    expect(app.tester.takeException(), isNull);
    expect(await app.tester.runAsync(app.store.settings), before);
  });

  testApp('the sliders reach the app, and Reset takes them back', (app) async {
    recordHaptics(app.tester);
    await _open(app);
    String? copied;
    app.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    Motion.quick.ms = 500;
    Haptics.tuning['tick'] = (0.5, 1);
    await app.tap(find.text('Copy my settings'));
    expect(copied, contains('* quick: 500 ms'));
    expect(copied, contains('* tick: strength 50%'));
    expect(copied, isNot(contains('* press')));

    await app.tap(find.text('Slow motion'));
    expect(timeDilation, 5);
    Lab.slow = false;
    await app.tap(find.text('Show spacing'));
    await app.tester.pump();
    expect(app.tester.takeException(), isNull);
    await app.tap(find.text('Reset'));
    expect(Motion.quick.ms, Motion.quick.usualMs);
    expect(Haptics.tuning, isEmpty);
    expect(Lab.spacing.value, isFalse);
  });

  testApp('plays the opening again', (app) async {
    final haptics = recordHaptics(app.tester);
    await _open(app);
    haptics.clear();
    await app.tap(find.text('Play the opening'));
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }
    expect(app.container.read(openingProvider).phase, OpeningPhase.done);
    expect(haptics, contains('opening'));
    expect(find.text('Feel lab'), findsWidgets);
  });

  test('a store build leaves it out', () {
    final source = File('lib/ui/design/lab.dart').readAsStringSync();
    expect(
      source,
      contains(
        "static const on = kDebugMode || bool.fromEnvironment('FEEL_LAB')",
      ),
    );
    // Only builds for trying it out set the switch, never the store bundle.
    for (final file in Directory('../.github/workflows').listSync()) {
      final text = File(file.path).readAsStringSync();
      if (text.contains('FEEL_LAB')) expect(file.path, contains('ios.yml'));
    }
    final ios = File('../.github/workflows/ios.yml').readAsStringSync();
    final set = RegExp(r'FEEL_LAB=(.*)').allMatches(ios).single.group(1);
    expect(
      set!.trim(),
      r"""${{ contains(fromJSON('["feel", "fixes", "polish", "ready"]'), github.ref_name) }}""",
    );
  });
}
