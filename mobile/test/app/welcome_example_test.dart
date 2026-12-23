// The made-up example on the first page of setup.
import 'package:flutter/rendering.dart' show RendererBinding, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/opening.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/mark.dart';
import 'package:selenya/ui/design/opening.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

const _consent = 'Store my selected health information locally';
const _goal = 'What should Selenya follow?';

/// While [frozen], settling lets no time pass, so the example stays where it is.
class _App extends TestApp {
  _App(super.tester);
  var frozen = true;

  @override
  Future<void> settle() async {
    if (!frozen) return super.settle();
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump();
    }
  }
}

void _test(String name, Future<void> Function(_App app) body) =>
    testWidgets(name, (tester) async {
      final app = _App(tester);
      try {
        await body(app);
      } finally {
        app.frozen = false;
        await app.stop();
      }
    });

Future<void> _pass(_App app, int ms) =>
    app.tester.pump(Duration(milliseconds: ms));

/// Logged days, expected days and fertile days in the ring.
(int, int, int) _ring(_App app) {
  final days = app.tester.widget<CycleRing>(find.byType(CycleRing)).days;
  return (
    days.where((d) => d.tone == Tone.period && !d.estimate).length,
    days.where((d) => d.tone == Tone.period && d.estimate).length,
    days.where((d) => d.tone == Tone.fertile).length,
  );
}

void _expectEnd(_App app) {
  expect(_ring(app), (4, 5, 0));
  expect(find.text('23–27'), findsOneWidget);
  expect(find.text('Estimate'), findsOneWidget);
}

/// The profile is in this too. The app writes a default one at every first
/// start (`ensureHealthProfile`), so it has to stay as it was then.
Future<(Map<String, String>, int, String)> _saved(_App app) async =>
    (await app.tester.runAsync(
      () async => (
        await app.store.settings(),
        (await app.store.dailyLogs()).length,
        '${await app.store.record(RecordKind.healthProfiles, 'primary')}',
      ),
    ))!;

List<String> _labels() {
  final labels = <String>[];
  bool visit(SemanticsNode node) {
    labels.add(node.label);
    node.visitChildren(visit);
    return true;
  }

  for (final view in RendererBinding.instance.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return labels;
}

void main() {
  _test('consent is still required, even while the example plays', (app) async {
    await app.start();
    expect(_ring(app), (0, 0, 0));
    await app.tester.tap(find.text('Get started'));
    await app.tester.pump();
    expect(find.text(_goal), findsNothing);
    await app.tester.tap(find.text(_consent));
    await app.tester.pump();
    await app.tester.tap(find.text('Get started'));
    await app.tester.pump();
    expect(find.text(_goal), findsOneWidget);
  });

  _test('nothing of the example is saved', (app) async {
    await app.start();
    final before = await _saved(app);
    expect(before.$2, 0);
    app.frozen = false;
    await _pass(app, 4200);
    await app.settle();
    _expectEnd(app);
    Future<void> unchanged() async {
      final after = await _saved(app);
      expect(after.$1, before.$1);
      expect((after.$2, after.$3), (before.$2, before.$3));
    }

    await unchanged();
    await app.tap(find.text(_consent));
    await app.tap(find.text('Get started'));
    expect(find.text(_goal), findsOneWidget);
    await unchanged();
  });

  _test('plays once, then stands still', (app) async {
    await app.start();
    expect(_ring(app), (0, 0, 0));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    await _pass(app, 2200);
    expect(_ring(app), (4, 0, 0));
    expect(find.text('Estimate'), findsNothing);
    await _pass(app, 2100);
    await _pass(app, 1000);
    _expectEnd(app);
    expect(app.tester.binding.hasScheduledFrame, isFalse);
  });

  _test('never shows a fertile day', (app) async {
    await app.start();
    for (var i = 0; i < 50; i++) {
      expect(_ring(app).$3, 0, reason: 'at ${i * 100} ms');
      await _pass(app, 100);
    }
    _expectEnd(app);
  });

  _test('coming back shows the end without playing again', (app) async {
    await app.start();
    await app.tester.tap(find.text(_consent));
    await app.tester.pump();
    await app.tester.tap(find.text('Get started'));
    app.frozen = false;
    await app.settle();
    expect(find.byType(CycleRing), findsNothing);
    await app.tester.tap(find.bySemanticsLabel('Back'));
    await app.tester.pump();
    expect(_ring(app), (4, 5, 0));
    await app.settle();
    _expectEnd(app);
    expect(app.tester.binding.hasScheduledFrame, isFalse);
  });

  _test('with reduced motion the end is there at once', (app) async {
    final platform = app.tester.platformDispatcher;
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    await app.start();
    _expectEnd(app);
  });

  for (final size in const [Size(412, 915), Size(320, 568)]) {
    _test('large text leaves only the logo at $size', (app) async {
      app.frozen = false;
      await app.start(textScale: 2);
      app.tester.view.physicalSize = size;
      await app.settle();
      expect(find.byType(CycleRing), findsNothing);
      expect(find.bySemanticsLabel('Selenya'), findsOneWidget);
      await app.tester.ensureVisible(find.byType(SwitchRow));
      await app.settle();
      expect(find.text(_consent).hitTestable(), findsOneWidget);
      expect(app.tester.takeException(), isNull);
    });
  }

  for (final (size, bar) in const [
    (Size(320, 568), 0.0),
    (Size(320, 568), 20.0),
    (Size(375, 667), 0.0),
    (Size(412, 915), 0.0),
  ]) {
    _test('consent fits without scrolling at $size, bar $bar', (app) async {
      app.frozen = false;
      await app.start();
      app.tester.view.physicalSize = size;
      app.tester.view.padding = FakeViewPadding(top: bar);
      await app.settle();
      expect(find.byType(CycleRing), findsOneWidget);
      final row = find.byType(SwitchRow);
      final button = find.widgetWithText(PillButton, 'Get started');
      expect(
        app.tester.getRect(row).bottom,
        lessThanOrEqualTo(app.tester.getRect(button).top),
      );
      expect(row.hitTestable(), findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
      expect(app.tester.takeException(), isNull);
    });
  }

  for (final size in const [Size(412, 915), Size(375, 667), Size(320, 568)]) {
    _test('screen readers hear one short sentence at $size', (app) async {
      await app.start();
      app.tester.view.physicalSize = size;
      await app.settle();
      for (final ms in [0, 1200, 3200]) {
        await _pass(app, ms);
        await app.tester.pump();
        final labels = _labels();
        expect(
          labels.where((l) => l.startsWith('Example with made-up days')),
          hasLength(1),
        );
        expect(
          labels.where(
            (l) => l.contains('of your cycle') || l.contains('Period in'),
          ),
          isEmpty,
        );
        expect(find.bySemanticsLabel('Selenya'), findsOneWidget);
      }
    });
  }

  _test('the example makes no haptics', (app) async {
    final haptics = recordHaptics(app.tester);
    await app.start();
    for (var i = 0; i < 50; i++) {
      await _pass(app, 100);
    }
    _expectEnd(app);
    expect(haptics, isEmpty);
  });

  _test('waits for the opening, which finds its logo', (app) async {
    recordHaptics(app.tester);
    app.opening = true;
    await app.start();
    OpeningPhase phase() => app.container.read(openingProvider).phase;
    final ring = find.byType(CycleRing, skipOffstage: false);
    var looked = 0;
    for (var i = 0; i < 300 && phase() == OpeningPhase.playing; i++) {
      for (final found in app.tester.widgetList<CycleRing>(ring)) {
        expect(found.days.where((d) => d.tone != null), isEmpty);
        looked++;
      }
      await _pass(app, 16);
    }
    expect(phase(), isNot(OpeningPhase.playing));
    expect(looked, greaterThan(0));
    await app.tester.pump();
    await _pass(app, 2200);
    expect(_ring(app), (4, 0, 0));
    app.frozen = false;
    await _pass(app, 2100);
    await app.settle();
    _expectEnd(app);
    expect(
      OpeningPlace.find(ring: false),
      app.tester.getRect(find.byType(SelenyaMark)),
    );
  });

  _test('keeps the consent and privacy words', (app) async {
    await app.start();
    for (final words in const [
      _consent,
      'I understand Selenya provides educational estimates, not diagnosis or contraception.',
      'Your records stay on this phone unless you choose to share or export them.',
      'Read the full privacy policy',
    ]) {
      expect(find.text(words), findsOneWidget);
    }
  });
}
