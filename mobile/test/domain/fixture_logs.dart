import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';

import 'fixture_support.dart';

/// One history from logs.json. Other fixtures refer to these by index.
class LogScenario {
  LogScenario(Map<String, dynamic> json)
    : name = '${json['name']} seed=${json['seed']}',
      today = json['today'] as String,
      periodStarts = (json['periodStarts'] as List).cast<String>(),
      ovulations = (json['ovulations'] as List).cast<String>(),
      baselineCycleLength = json['baselineCycleLength'] as num?,
      logs = [
        for (final log in json['logs'] as List)
          DailyLog((log as Map).cast<String, Object?>()),
      ];
  final String name;
  final String today;
  final List<String> periodStarts;
  final List<String> ovulations;
  final num? baselineCycleLength;
  final List<DailyLog> logs;

  EngineInput get input => EngineInput(
    periodStarts: periodStarts,
    ovulations: ovulations,
    today: today,
  );
}

List<LogScenario> loadLogScenarios() =>
    loadFixtureCases('logs').map(LogScenario.new).toList();

Prediction predictionFromJson(Map<String, dynamic> json) {
  final window = json['fertileWindow'] as Map?;
  return Prediction(
    nextPeriodStart: json['nextPeriodStart'] as String?,
    ovulationDate: json['ovulationDate'] as String?,
    fertileWindow: window == null
        ? null
        : DateWindow(
            start: window['start'] as String,
            end: window['end'] as String,
          ),
    uncertaintyDays: json['uncertaintyDays'] as int,
    cycleDay: json['cycleDay'] as int?,
    averageCycleLength: json['averageCycleLength'] as num,
    source: PredictionSource.values.firstWhere((s) => s.id == json['source']),
  );
}
