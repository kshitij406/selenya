// Port of app/src/screens/Settings.test.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/health_import.dart';

HealthSample _sample(
  String type,
  Object value, {
  String? id,
  String start = '2026-07-25T10:00:00.000Z',
  JsonMap more = const {},
}) => HealthSample({
  'id': id ?? '$type-$value',
  'type': type,
  'startDate': start,
  'endDate': '2026-07-25T11:00:00.000Z',
  'value': value,
  'unit': '',
  ...more,
});

Map<String, JsonMap> _import(List<HealthSample> samples) => {
  for (final log in importHealthSamples(
    samples: samples,
    stored: const {},
    provider: 'apple-health',
    importedAt: '2026-07-26T00:00:00.000Z',
  ).changedLogs)
    log.date: log.json,
};

void main() {
  test('samples are added up by day', () {
    final day = _import([
      _sample('menstrualFlow', 'heavy'),
      _sample('basalBodyTemperature', 36.72),
      _sample('ovulationTest', 'positive'),
      _sample('weight', 64.36),
      _sample('sleep', 180),
      _sample('sleep', 245),
      _sample('steps', 4200),
      _sample('steps', 3100),
    ])['2026-07-25']!;
    expect({...day}..remove('healthImports'), {
      'date': '2026-07-25',
      'flow': 'heavy',
      'bbt': 3672,
      'opk': 'positive',
      'weightKg': 64.4,
      'sleepMinutes': 425,
      'steps': 7300,
    });
  });

  test('raw platform numbers for categories are not guessed', () {
    expect(
      _import([_sample('menstrualFlow', 3), _sample('ovulationTest', 1)]),
      isEmpty,
    );
  });

  test('a repeated sample counts once', () {
    final sample = _sample('steps', 4200, id: 'same-uuid');
    expect(_import([sample, sample])['2026-07-25']!['steps'], 4200);
  });

  test('the device\'s own calendar day is used', () {
    final days = _import([
      _sample(
        'menstrualFlow',
        'medium',
        start: '2026-07-26T01:30:00.000Z',
        more: {'localDate': '2026-07-25'},
      ),
    ]);
    expect(days.keys, ['2026-07-25']);
    expect(days['2026-07-25']!['flow'], 'medium');
  });

  test('the source and cycle start are kept with an imported flow', () {
    final day = _import([
      _sample(
        'menstrualFlow',
        'light',
        id: 'flow-uuid',
        more: {
          'source': 'Health',
          'sourceBundleIdentifier': 'com.apple.Health',
          'metadata': {'menstrualCycleStart': true, 'wasUserEntered': true},
        },
      ),
    ])['2026-07-25']!;
    expect(
      (day['healthImports']! as Map)['flow'],
      allOf(
        containsPair('provider', 'apple-health'),
        containsPair('sampleIds', ['flow-uuid']),
        containsPair('sourceNames', ['Health']),
        containsPair('menstrualCycleStart', true),
      ),
    );
  });
}
