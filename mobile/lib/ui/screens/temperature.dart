// Temperature readings and ovulation tests, as they were logged.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/engine/stats.dart';
import '../../domain/js_math.dart';
import '../../domain/js_text.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/line_chart.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'cycle_details.dart';

const _observations =
    'Temperature and ovulation test entries are shown as observations. Neither '
    'series identifies an exact ovulation moment or confirms pregnancy.';

/// The latest readings within the latest days that have either signal.
List<FertilitySignalPoint> _readings(CycleDetails data) => takeLast(
  takeLast(
    data.report.fertilitySignals,
    60,
  ).where((point) => point.bbtCelsius != null).toList(),
  30,
);

class TemperatureScreen extends StatelessWidget {
  const TemperatureScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Temperature',
    counted: (data) =>
        'Basal body temperature (BBT). The line shows up to the last 30 '
        'readings. $_observations',
    content: (context, data) {
      final readings = _readings(data);
      final total = data.report.fertilitySignals
          .where((point) => point.bbtCelsius != null)
          .length;
      final locale = Localizations.localeOf(context).toString();
      final format = NumberFormat('0.00', locale);
      String degrees(num value) => format.format(value);
      final values = [
        for (final point in readings) point.bbtCelsius!.toDouble(),
      ];
      String day(FertilitySignalPoint point) =>
          dayText(context, point.date, data.summary.today);
      return [
        if (readings.isNotEmpty)
          DesignCard(
            title: 'Latest reading',
            glyph: Glyphs.temperature,
            tone: Tone.fertile,
            trailing: counted(total, 'reading'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                BigNumber(
                  degrees(values.last),
                  size: 44,
                  unit: '°C',
                  note: day(readings.last),
                ),
                if (readings.length >= 3) ...[
                  LineChart(
                    values,
                    read: (index) =>
                        '${degrees(values[index])} °C, ${day(readings[index])}',
                    below: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: Space.s12,
                      children: [
                        for (final point in [readings.first, readings.last])
                          Text(
                            day(point),
                            style: TypeScale.small.copyWith(
                              color: Palette.of(context).soft,
                            ),
                          ),
                      ],
                    ),
                    description:
                        'Basal temperature readings from '
                        '${degrees(values.first)} to ${degrees(values.last)} '
                        'degrees Celsius. Lowest '
                        '${degrees(values.reduce((a, b) => a < b ? a : b))}, '
                        'highest '
                        '${degrees(values.reduce((a, b) => a > b ? a : b))}.',
                  ),
                ],
              ],
            ),
          ),
        if (readings.length < 3)
          const NoticeCard(
            title: 'Three readings unlock the line',
            text:
                'Measure after waking, before getting up, for a more readable '
                'pattern.',
            glyph: Glyphs.temperature,
          ),
      ];
    },
    plain: (context, data) => [
      RowsCard(
        rows: [
          if (_readings(data).isEmpty)
            const TextRow(title: 'No readings', text: 'No temperature logged.'),
          for (final point in _readings(data).reversed)
            TextRow(
              title: dayText(context, point.date, data.summary.today),
              text: '${jsNumberText(point.bbtCelsius!)} °C',
            ),
        ],
      ),
    ],
  );
}

class OvulationTestsScreen extends StatelessWidget {
  const OvulationTestsScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Ovulation tests',
    counted: (data) => 'Ovulation test (OPK). $_observations',
    content: (context, data) {
      final tests = _tests(data);
      final positive = tests.where((point) => point.opk == 'positive').length;
      return [
        DesignCard(
          title: 'Positive results',
          glyph: Glyphs.test,
          tone: Tone.fertile,
          child: BigNumber(
            '$positive',
            size: 44,
            note: 'positive ovulation tests logged',
          ),
        ),
        if (tests.isEmpty)
          const NoticeCard(
            title: 'No ovulation tests logged yet',
            text: 'Results you log will appear here.',
            glyph: Glyphs.test,
          )
        else
          _results(context, data),
      ];
    },
    plain: (context, data) => [_results(context, data)],
  );

  static List<FertilitySignalPoint> _tests(CycleDetails data) => [
    for (final point in data.report.fertilitySignals)
      if (point.opk != null) point,
  ];

  /// The latest first.
  static Widget _results(BuildContext context, CycleDetails data) => RowsCard(
    title: 'Latest results',
    rows: [
      if (_tests(data).isEmpty)
        const TextRow(title: 'No results', text: 'No ovulation test logged.'),
      for (final point in _tests(data).reversed.take(30))
        PetalRow(
          title: dayText(context, point.date, data.summary.today),
          filled: point.opk == 'positive',
          state: '${point.opk![0].toUpperCase()}${point.opk!.substring(1)}',
          tone: Tone.fertile,
        ),
    ],
  );
}
