import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/cycle_forecast.dart';

import 'fixture_support.dart';

/// Approved difference from the original, which cut a usual cycle to 60 days:
/// the recorded answer with the real [length], so every coming date moves.
Object? _notCutTo60(Object? recorded, int length, String today) =>
    switch (recorded) {
      final Map map => {
        for (final MapEntry(:key, :value) in map.entries)
          key: key == 'averageCycleLength' || key == 'robustCycleLengthDays'
              ? length
              : _notCutTo60(value, length, today),
      },
      final List list => [
        for (final item in list) _notCutTo60(item, length, today),
      ],
      final String text
          when RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(text) &&
              text.compareTo(today) > 0 =>
        addDays(text, length - 60),
      _ => recorded,
    };

void main() {
  for (final c in loadFixtureCases('cycleForecast')) {
    test('${c['name']} seed=${c['seed']}', () {
      final i = c['input'] as Map<String, dynamic>;
      final input = EngineInput(
        periodStarts: (i['periodStarts'] as List).cast<String>(),
        ovulations: (i['ovulations'] as List).cast<String>(),
        today: i['today'] as String,
      );
      for (final v in c['variants'] as List) {
        final o = v['opts'] as Map<String, dynamic>;
        final got = buildCycleForecast(
          input,
          CycleForecastOptions(
            baselineCycleLength: o['baselineCycleLength'] as num?,
            historyLimit: o['historyLimit'] as num?,
            positiveOpkDates: (o['positiveOpkDates'] as List?)?.cast<String>(),
            bbtShiftDates: (o['bbtShiftDates'] as List?)?.cast<String>(),
          ),
        ).toJson();
        final usual = o['baselineCycleLength'] as num? ?? 0;
        expectJsonMatches(
          got,
          usual > 60 && usual <= 90
              ? _notCutTo60(v['out'], usual.toInt(), input.today)
              : v['out'],
          path: v['label'] as String,
        );
      }
    });
  }
}
