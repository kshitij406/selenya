import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/taxonomy.dart';
import 'package:selenya/ui/design/log_screen.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/safety_check.dart';
import 'package:selenya/ui/design/sample_screens.dart';
import 'package:selenya/ui/design/tokens.dart';

import 'support.dart';

final _row = find.text('Feeling unwell or unsafe?');
final _list = find.text('Any of these right now?');
final _selfHarm = find.text('Thoughts of self-harm');
final _notice = find.byType(SafetyNotice);

Future<List<DailyLog>> _open(
  WidgetTester tester, {
  Map<String, Object?> log = const {},
  HealthProfile? profile,
  Size size = const Size(390, 844),
}) async {
  final saved = <DailyLog>[];
  await pumpScreen(
    tester,
    LogScreen(
      log: DailyLog({'date': sampleToday, ...log}),
      today: sampleToday,
      cycleDay: 12,
      profile: profile,
      onSave: (log) async => saved.add(log),
      onClose: () {},
    ),
    size: size,
  );
  return saved;
}

/// Lets the moment pass in which the list ignores taps.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

HealthProfile _profile(String goal) => mergeHealthProfile(null, {
  'goals': [goal],
  'primaryGoal': goal,
}, '2026-12-22T08:00:00.000Z');

void main() {
  test('every pain is a symptom the app knows', () {
    expect(pregnancyStrongPains.difference(symptoms.toSet()), isEmpty);
    expect(strongPains, {
      'Cramps',
      'Abdominal pain',
      'Back pain',
      'Ovulation pain',
    });
  });

  testWidgets('the row is under the date, above Flow and on the first screen', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      await _open(tester, size: size);
      final row = tester.getRect(_row);
      expect(
        row.top,
        greaterThan(tester.getRect(find.textContaining('22 Dec')).bottom),
      );
      expect(row.bottom, lessThan(tester.getRect(find.text('Flow')).top));
      expect(row.bottom, lessThan(size.height));
      expect(_list, findsNothing);
      expect(_notice, findsNothing);
    }
  });

  testWidgets('the row opens the full list in place, self-harm first', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    await tapOn(tester, _row);
    expect(_list, findsOneWidget);
    for (final (_, label) in [selfHarmQuestion, ...safetyQuestions]) {
      expect(find.text(label), findsOneWidget);
    }
    final first = tester.getRect(_selfHarm);
    expect(first.bottom, lessThan(844));
    for (final (_, label) in safetyQuestions) {
      expect(first.bottom, lessThan(tester.getRect(find.text(label)).top));
    }
    expect(
      tester.getSemantics(_row),
      isSemantics(isButton: true, isExpanded: true),
    );
    await tapOn(tester, _row);
    expect(_list, findsNothing);
    expect(
      tester.getSemantics(_row),
      isSemantics(isButton: true, isExpanded: false),
    );
    handle.dispose();
  });

  testWidgets('pregnancy questions show as they do today', (tester) async {
    await _open(tester, profile: _profile('cycle'));
    await tapOn(tester, _row);
    expect(find.text('Shoulder pain'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(
      tester,
      profile: _profile('pregnancy'),
      size: const Size(390, 2000),
    );
    await tapOn(tester, _row);
    for (final (_, label) in pregnancySafetyQuestions) {
      expect(find.text(label), findsOneWidget);
    }
  });

  for (final flow in ['Heavy', 'Clots']) {
    testWidgets('$flow opens the list at once', (tester) async {
      await _open(tester);
      await tester.tap(find.text(flow));
      await tester.pump();
      expect(_list, findsOneWidget);
      expect(_notice, findsNothing);
      await _settle(tester);
    });
  }

  testWidgets('Light and Medium leave the list closed', (tester) async {
    await _open(tester);
    await tapOn(tester, find.text('Light'));
    await tapOn(tester, find.text('Medium'));
    expect(_list, findsNothing);
  });

  for (final pain in pregnancyStrongPains) {
    for (final (who, profile, test, opens) in [
      ('usually', null, null, strongPains.contains(pain)),
      ('in a pregnancy', _profile('pregnancy'), null, true),
      ('when it is possible', _profile('cycle'), 'positive', true),
    ]) {
      testWidgets('Strong $pain $who opens the list: $opens', (tester) async {
        await _open(
          tester,
          size: const Size(390, 6000),
          profile: profile,
          log: {
            'symptoms': [pain],
            'pregnancyTest': ?test,
          },
        );
        final petal = find.byKey(ValueKey(pain));
        for (final strength in [Strength.mild, Strength.medium]) {
          await tapOn(tester, petal);
          expect(tester.widget<StrengthPetal>(petal).strength, strength);
          expect(_list, findsNothing);
        }
        await tapOn(tester, petal);
        expect(_list, opens ? findsOneWidget : findsNothing);
        await _settle(tester);
      });
    }
  }

  testWidgets('a strong symptom that is not a pain leaves it closed', (
    tester,
  ) async {
    await _open(
      tester,
      size: const Size(390, 6000),
      log: {
        'symptoms': ['Fatigue'],
        'symptomRatings': {
          'Fatigue': {'severity': 'moderate'},
        },
      },
    );
    await tapOn(tester, find.byKey(const ValueKey('Fatigue')));
    expect(_list, findsNothing);
  });

  for (final (name, log) in [
    ('heavy flow', {'flow': 'heavy'}),
    (
      'a strong pain',
      {
        'symptoms': ['Cramps'],
        'symptomRatings': {
          'Cramps': {'severity': 'severe'},
        },
      },
    ),
    (
      'a ticked answer',
      {
        'safetyCheckIn': {'dizziness': true},
      },
    ),
  ]) {
    testWidgets('a day that has $name starts with the list open', (
      tester,
    ) async {
      await _open(tester, log: log);
      expect(_list, findsOneWidget);
    });
  }

  testWidgets('it opens by itself once a day, then only by a tap', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const SampleHome(SampleCase.empty),
      size: const Size(390, 1600),
    );
    await tapOn(tester, find.bySemanticsLabel('Log today'));
    await tapOn(tester, find.text('Heavy'));
    expect(_list, findsOneWidget);
    await _settle(tester);
    await tapOn(tester, _row);
    expect(_list, findsNothing);
    await tapOn(tester, find.text('Clots'));
    expect(_list, findsNothing);
    await tapOn(tester, find.text('Save'));
    await tapOn(tester, find.bySemanticsLabel('Close'));
    await tapOn(tester, find.bySemanticsLabel('Log today'));
    expect(_list, findsNothing);
    await tapOn(tester, _row);
    expect(_list, findsOneWidget);
    await tapOn(tester, find.bySemanticsLabel('Close'));
    // Another day opens it again.
    await tapOn(tester, find.text('Calendar').last);
    await tapOn(tester, find.text('21').last);
    await tapOn(tester, find.text('Log this day'));
    await tapOn(tester, find.text('Heavy'));
    expect(_list, findsOneWidget);
    await _settle(tester);
  });

  testWidgets('closing it after a tap also counts for the day', (tester) async {
    await _open(tester);
    await tapOn(tester, _row);
    await tapOn(tester, _row);
    await tapOn(tester, find.text('Heavy'));
    expect(_list, findsNothing);
  });

  for (final answered in [false, true]) {
    testWidgets('closing goes back to the same place, answered: $answered', (
      tester,
    ) async {
      await _open(
        tester,
        log: {
          'symptoms': ['Cramps'],
          'symptomRatings': {
            'Cramps': {'severity': 'moderate'},
          },
        },
      );
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -260),
      );
      await tester.pumpAndSettle();
      final cramps = find.byKey(const ValueKey('Cramps'));
      final before = tester.getTopLeft(cramps).dy;
      await tester.tap(cramps);
      await tester.pump();
      expect(_list, findsOneWidget);
      expect(tester.getTopLeft(_row).dy, inInclusiveRange(0, 300));
      await _settle(tester);
      if (answered) {
        await tester.tap(_selfHarm);
        await _settle(tester);
        expect(tester.getTopLeft(_notice).dy, inInclusiveRange(0, 200));
      }
      await tester.tap(_row);
      await tester.pump();
      expect(_list, findsNothing);
      expect(tester.getTopLeft(cramps).dy, closeTo(before, 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(cramps).dy, closeTo(before, 1));
    });
  }

  testWidgets('a result is at the top at once, above everything else', (
    tester,
  ) async {
    await _open(tester);
    await tapOn(tester, _row);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(_selfHarm);
    await tester.pump();
    final notice = tester.getRect(_notice);
    expect(notice.top, inInclusiveRange(0, 200));
    expect(notice.bottom, lessThan(tester.getRect(_row).top));
    expect(find.text(SafetyUrgency.emergency.headline), findsOneWidget);
    expect(find.text(SafetyUrgency.emergency.action), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('a result shows even when the list is closed', (tester) async {
    await _open(
      tester,
      log: {
        'safetyCheckIn': {'thoughtsOfSelfHarm': true},
      },
    );
    await tapOn(tester, _row);
    expect(_list, findsNothing);
    expect(_notice, findsOneWidget);
    expect(find.text('1 answer ticked'), findsOneWidget);
  });

  testWidgets('a tap right after the page moved ticks nothing', (tester) async {
    final saved = await _open(tester);
    await tester.tap(find.text('Heavy'));
    await tester.pump();
    await tester.tap(_selfHarm, warnIfMissed: false);
    await tester.pump();
    expect(_notice, findsNothing);
    await _settle(tester);
    await tester.tap(_selfHarm);
    await tester.pump();
    expect(_notice, findsOneWidget);
    await _settle(tester);
    await tapOn(tester, find.text('Save'));
    expect(saved.last.json, {
      'date': sampleToday,
      'flow': 'heavy',
      'safetyCheckIn': {'thoughtsOfSelfHarm': true},
    });
  });

  testWidgets('there are no petals, cherry or motion in it', (tester) async {
    await _open(tester);
    await tapOn(tester, _row);
    final check = find.byType(SafetyCheck);
    for (final type in [DayCapsule, FillPetal, AmountPetal, StrengthPetal]) {
      expect(
        find.descendant(of: check, matching: find.byType(type)),
        findsNothing,
      );
    }
    final cherry = Palette.of(tester.element(check)).period;
    final colours = {
      for (final box in tester.widgetList<Container>(
        find.descendant(of: check, matching: find.byType(Container)),
      ))
        switch (box.decoration) {
          BoxDecoration(:final color) => color,
          ShapeDecoration(:final color) => color,
          _ => null,
        },
    };
    expect(colours.intersection({cherry.fill, cherry.tint}), isEmpty);
    final press = await tester.startGesture(tester.getCenter(_selfHarm));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    for (final scale in tester.widgetList<AnimatedScale>(
      find.descendant(of: check, matching: find.byType(AnimatedScale)),
    )) {
      expect(scale.scale, 1);
    }
    await press.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('it says that the chosen flow can be tapped again', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, log: {'flow': 'light'});
    SemanticsNode node(String label) => tester.getSemantics(
      find.ancestor(of: find.text(label), matching: find.byType(AmountPetal)),
    );
    expect(node('Light').hint, 'Tap again to clear');
    expect(node('Medium').hint, isEmpty);
    await tapOn(tester, find.text('Light'));
    expect(node('Light').hint, isEmpty);
    handle.dispose();
  });
}
