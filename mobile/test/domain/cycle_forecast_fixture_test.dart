import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/cycle_forecast.dart';

import 'fixture_support.dart';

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
        expectJsonMatches(got, v['out'], path: v['label'] as String);
      }
    });
  }
}
