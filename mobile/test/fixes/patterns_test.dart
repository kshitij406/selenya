import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/ui/screens/repeats.dart';

const _symptoms = [
  'Cramps',
  'Headache',
  'Acne',
  'Bloating',
  'Fatigue',
  'Nausea',
  'Backache',
  'Insomnia',
];
final _starts = [for (var i = 0; i < 5; i++) addDays('2026-01-01', i * 28)];

/// Four cycles with every day checked in. [has] decides on each symptom.
List<DailyLog> _logs(bool Function(String symptom, int cycleDay) has) => [
  for (var i = 0; i < 4 * 28; i++)
    DailyLog({
      'date': addDays('2026-01-01', i),
      'checkInComplete': true,
      'symptoms': [
        for (final symptom in _symptoms)
          if (has(symptom, i % 28 + 1)) symptom,
      ],
    }),
];

void main() {
  test('10. symptoms without any link rarely give a pattern', () {
    final random = Random(7);
    var people = 0;
    for (var i = 0; i < 300; i++) {
      final logs = _logs((_, _) => random.nextDouble() < 0.12);
      if (analyzePatterns(logs, _starts).isNotEmpty) people++;
    }
    expect(people, lessThan(30), reason: '$people of 300 people');
  });

  test('a real link is still found in nearly everyone', () {
    final random = Random(7);
    var found = 0;
    for (var i = 0; i < 100; i++) {
      final logs = _logs(
        (symptom, day) =>
            random.nextDouble() <
            (symptom == 'Cramps' && day <= 5 ? 0.7 : 0.12),
      );
      final patterns = analyzePatterns(logs, _starts);
      if (patterns.any(
        (p) => p.signal == 'Cramps' && p.evidence.phase == CyclePhase.menstrual,
      )) {
        found++;
      }
    }
    expect(found, greaterThan(90));
  });

  test('the label describes the data, not how sure the pattern is', () {
    for (final amount in PatternConfidence.values) {
      final text = confidenceText(amount);
      expect(text, startsWith('Based on'));
      expect(
        text,
        isNot(
          matches(RegExp('establish|confiden|develop', caseSensitive: false)),
        ),
      );
    }
  });
}
