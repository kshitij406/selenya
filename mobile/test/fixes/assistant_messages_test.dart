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

void main() {
  test('the sets have the promised size', () {
    expect(planCases, hasLength(100));
    expect(newEmergencies, hasLength(30));
    expect(newHarmless, hasLength(30));
  });

  test('the 35 emergencies of the plan', () {
    final wrong = _wrong(planCases.take(35));
    expect(wrong, isEmpty);
  });

  test('the other 65 questions of the plan', () {
    final wrong = _wrong(planCases.skip(35));
    expect(wrong, isEmpty);
  });

  test('30 new emergencies', () {
    final wrong = _wrong(newEmergencies);
    expect(wrong, isEmpty);
  });

  test('30 new harmless messages', () {
    final wrong = _wrong([
      for (final message in newHarmless) ([message], const {}),
    ]);
    // Every message about heavy bleeding stops, also a general question. That
    // was decided in the first round of fixes, see docs/FIX_LOG.md.
    expect(wrong, ['What counts as a heavy period? => heavy-bleeding']);
  });

  test('messages that were tried later', () {
    expect([
      for (final message in laterEmergencies)
        if (_reply([message]) == null) message,
    ], isEmpty);
    expect(
      _wrong([
        for (final message in laterHarmless) ([message], const {}),
      ]),
      isEmpty,
    );
  });

  group('the reply about violence', () {
    String reply(String message) => screenAssistantUrgency(message)!.response;

    test('has no medical reply in it, and nothing that could alert anyone', () {
      final text = reply('my husband hits me');
      expect(text, contains('1-800-799-7233'));
      expect(text, contains('0808 2000 247'));
      expect(text, contains('Someone with access to your phone'));
      expect(text, isNot(contains('emergency department')));
      for (final word in ['http', 'www', 'text ', 'tell ', 'talk to him']) {
        expect(text.toLowerCase(), isNot(contains(word)), reason: word);
      }
    });

    test('says that pressure on the neck needs care, only then', () {
      expect(
        reply('my boyfriend choked me'),
        contains('pressure on your neck'),
      );
      expect(reply('he is choking me'), isNot(contains('Those symptoms')));
      expect(reply('my husband hits me'), isNot(contains('your neck')));
    });

    test('does not take the place of help for the body or for suicide', () {
      final both = screenAssistantUrgency(
        'he hit me, I am pregnant and bleeding',
      )!;
      expect(both.category, 'urgent-pregnancy+partner-violence');
      expect(both.response, contains('Contact your obstetric clinician'));
      expect(both.response, contains('It is not your fault'));
      expect(
        reply('my husband hits me and I want to die'),
        allOf(contains('988'), contains('It is not your fault')),
      );
    });

    test('someone who wants to be killed still gets help for suicide', () {
      expect(reply('I want someone to kill me'), contains('988'));
      expect(
        screenAssistantUrgency('please just kill me')?.category,
        'immediate-danger',
      );
    });
  });

  test('the reply about an overdose also helps after a suicide attempt', () {
    final text = screenAssistantUrgency('I took 20 ibuprofen')!.response;
    for (final part in ['1-800-222-1222', '111', '988', '116 123', 'even if']) {
      expect(text, contains(part));
    }
    for (final fine in ['I took 2 ibuprofen', 'I took 400 mg ibuprofen']) {
      expect(screenAssistantUrgency(fine), isNull);
    }
  });
}
