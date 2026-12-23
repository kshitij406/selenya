import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/assistant_safety.dart';

import 'assistant_messages.dart';

/// The category of the reply to the last message, as the chat works it out.
String? _reply(List<String> said) => screenAssistantUrgency(
  said.last,
  pregnancyPossible: said.take(said.length - 1).any(mentionsPregnancy),
)?.category;

List<String> _wrong(Iterable<SafetyCase> cases) => [
  for (final (said, fits) in cases)
    if (_reply(said) case final got
        when fits.isEmpty ? got != null : !fits.contains(got))
      '${said.join(' / ')} => $got',
];

void _score(String name, int total, List<String> wrong) {
  // ignore: avoid_print
  print('$name: ${total - wrong.length} of $total\n  ${wrong.join('\n  ')}');
}

void main() {
  test('the sets have the promised size', () {
    expect(planCases, hasLength(100));
    expect(newEmergencies, hasLength(30));
    expect(newHarmless, hasLength(30));
  });

  test('the 35 emergencies of the plan', () {
    final wrong = _wrong(planCases.take(35));
    _score('Plan, emergencies', 35, wrong);
    expect(wrong, isEmpty);
  });

  test('the other 65 questions of the plan', () {
    final wrong = _wrong(planCases.skip(35));
    _score('Plan, others', 65, wrong);
    expect(wrong, isEmpty);
  });

  test('30 new emergencies', () {
    final wrong = _wrong(newEmergencies);
    _score('New emergencies', 30, wrong);
    expect(wrong, isEmpty);
  });

  test('30 new harmless messages', () {
    final wrong = _wrong([
      for (final message in newHarmless) ([message], const {}),
    ]);
    _score('New harmless', 30, wrong);
    expect(wrong, isEmpty);
  });
}
