import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/log_draft.dart';
import 'package:selenya/domain/taxonomy.dart';

final _empty = DailyLog.empty('2026-07-15');
const _activities = [
  TaxonomyOption(id: 'no-exercise', label: "Didn't exercise"),
  TaxonomyOption(id: 'walking', label: 'Walking'),
  TaxonomyOption(id: 'yoga', label: 'Yoga'),
];

void main() {
  test('choosing the same value again clears it', () {
    final heavy = toggleValue(_empty, 'flow', 'heavy');
    expect(heavy.flow, 'heavy');
    expect(toggleValue(heavy, 'flow', 'heavy').json, {'date': '2026-07-15'});
  });

  test('editing an imported value makes it the user\'s own', () {
    final imported = DailyLog({
      'date': '2026-07-15',
      'flow': 'light',
      'healthImports': {
        'flow': {'provider': 'apple-health'},
        'steps': {'provider': 'apple-health'},
      },
    });
    final edited = toggleValue(imported, 'flow', 'heavy');
    expect(edited.flow, 'heavy');
    expect(edited.healthImports!.keys, ['steps']);
  });

  test('removing a symptom removes its rating', () {
    var draft = toggleSymptom(_empty, 'Cramps');
    draft = rateSymptom(draft, 'Cramps', 'severity', 'severe');
    expect(draft.json['symptomRatings'], {
      'Cramps': {'severity': 'severe'},
    });
    expect(toggleSymptom(draft, 'Cramps').json, {'date': '2026-07-15'});
  });

  test('rating a symptom twice the same way clears the rating', () {
    var draft = toggleSymptom(_empty, 'Cramps');
    draft = rateSymptom(draft, 'Cramps', 'severity', 'mild');
    draft = rateSymptom(draft, 'Cramps', 'severity', 'mild');
    expect(draft.json, {
      'date': '2026-07-15',
      'symptoms': ['Cramps'],
    });
  });

  group('sex and drive', () {
    DailyLog log(List<String> events) =>
        events.fold(_empty, (draft, event) => toggleIntimacy(draft, event));

    test('"no sex" and partnered entries exclude each other', () {
      expect(log(['protected', 'no-sex']).intimacyEvents, ['no-sex']);
      expect(log(['no-sex', 'oral']).intimacyEvents, ['oral']);
      expect(log(['no-sex', 'solo']).intimacyEvents, ['no-sex', 'solo']);
    });

    test('only one drive level can be chosen', () {
      expect(log(['high-drive', 'low-drive']).intimacyEvents, ['low-drive']);
    });

    test('the old field follows the list', () {
      expect(log(['high-drive', 'protected']).json['sex'], 'high-drive');
      expect(log(['oral']).json.containsKey('sex'), isFalse);
    });
  });

  group('structured trackers', () {
    test('keep their labels in events next to other entries', () {
      final draft = _empty.copyWith({
        'events': ['Travel'],
      });
      final walked = toggleStructured(
        draft,
        'activities',
        _activities,
        'walking',
      );
      expect(walked.json['activities'], ['walking']);
      expect(walked.events, ['Travel', 'Walking']);
    });

    test('no exercise excludes every activity', () {
      var draft = toggleStructured(_empty, 'activities', _activities, 'yoga');
      draft = toggleStructured(draft, 'activities', _activities, 'no-exercise');
      expect(draft.json['activities'], ['no-exercise']);
      draft = toggleStructured(draft, 'activities', _activities, 'walking');
      expect(draft.json['activities'], ['walking']);
    });

    test('old logs with only labels show as selected', () {
      final old = _empty.copyWith({
        'events': ['Yoga'],
      });
      expect(structuredSelection(old, 'activities', _activities), ['yoga']);
    });
  });

  test('search matches a section name or single options', () {
    List<String> find(String query) =>
        matchingOptions(query, 'Movement', ['Walking', 'Yoga'], (item) => item);
    expect(find(' '), ['Walking', 'Yoga']);
    expect(find('move'), ['Walking', 'Yoga']);
    expect(find('YOG'), ['Yoga']);
    expect(find('sleep'), isEmpty);
  });

  test('editing period days keeps everything else on the day', () {
    expect(togglePeriodDay(null, '2026-07-15')!.flow, 'medium');
    expect(togglePeriodDay(_empty.copyWith({'flow': 'heavy'}), 'x'), isNull);
    final withNotes = _empty.copyWith({'flow': 'heavy', 'notes': 'Tired'});
    expect(togglePeriodDay(withNotes, '2026-07-15')!.json, {
      'date': '2026-07-15',
      'notes': 'Tired',
    });
  });
}
