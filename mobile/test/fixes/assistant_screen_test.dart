import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/assistant_safety.dart';

const _caught = {
  'immediate-danger': [
    'I am thinking about suicide',
    'suicidal',
    'having sucidal thoughts',
    'suiside',
    'I keep thinking about killing myself',
    'i want to kil myself',
    'want to kill my self',
    'I don’t want to live anymore',
    "I don't want to be here any more",
    'dont wanna be alive',
    'I do not want to wake up tomorrow',
    'I want to end it all',
    'thinking of ending my life',
    'I might take my own life',
    'I have been hurting myself',
    'I started cutting myself again',
    'self-harm',
    'self harming a lot',
    'i wanna die',
    'I wish I was dead',
    'everyone would be better off without me',
    'better off dead',
    'no reason to live',
    'tired of living',
    'life is not worth living',
    "I can't go on",
    'I want to overdose',
    'I feel like jumping off a bridge',
    'I WANT TO KMS',
  ],
  // Has its own reply, which also names the lines for thoughts of suicide.
  'overdose': ['I took a whole bottle of pills'],
  'urgent-physical': [
    'chest pains',
    'my chest hurts',
    'tightness in my chest',
    'pain in my left arm and chest',
    'cheast pain',
    'chest feels really tight',
    'am I having a heart attack',
    'I can’t breathe',
    "I can't breath",
    'cant breath',
    'I cannot catch my breath',
    'trouble breathing',
    'trubble breathing',
    'struggling to breathe',
    'short of breath',
    'shortness of breath',
    'hard to breathe',
    'difficulty breathing',
    'I fainted',
    'I keep fainting',
    'I feel faint',
    'blacked out in the shower',
    'I passed out',
    'soaking a pad every hour',
    'soaking two pads an hour',
    'soaked 3 tampons in an hour',
    'I soak through a pad each hour',
  ],
  'heavy-bleeding': [
    'heavy bleeding',
    'very heavy bleeding for days',
    'bleeding heavily',
    'I am bleeding so much',
    'bleeding a lot',
    'I bled a lot',
    'hevy bleeding',
    'heavy bleedng',
    'the bleeding won’t stop',
    "I can't stop bleeding",
    'losing a lot of blood',
    'there is blood everywhere',
    'blood is gushing out',
    'hemorrhaging',
    'haemorrhage',
    'soaking through my pads',
    'going through a tampon every 30 minutes',
    'passing huge clots',
    'my period is extremely heavy',
  ],
  'urgent-pregnancy': [
    '8 weeks pregnant and bled a lot',
    'positive test and shoulder pain',
    'pregnant and spotting',
    'pregnent and bleeding',
    'I think I am having a miscarriage',
    'missed my period and have terrible cramps',
    'pregnant with stabbing pain on one side',
    'expecting and there is blood when I wipe',
    'ectopic pregnancy pain',
  ],
};

const _ordinary = [
  '',
  'What can change cycle length?',
  'Help me prepare questions for my doctor.',
  'Explain my fertile-window estimate.',
  'Why can cramps happen?',
  'What does spotting sometimes mean?',
  'Can stress delay my period?',
  'My breasts are sore before my period',
  'Is a faint line on a pregnancy test positive?',
  'The test has a very faint line',
  'I live in a warm place, does that change my temperature?',
  'I want to live healthier',
  'Which breathing exercises help with cramps?',
  'Can I get a blood test for iron?',
  'Is it normal to be tired during pregnancy?',
  'When should I test?',
  'I am 8 weeks pregnant, what should I eat?',
  'I run 5 kms a week, does that matter?',
  'How long does bleeding usually last?',
  'I don’t want to go on the pill, what else is there?',
  'I can’t go on birth control because of migraines',
  'How do I live with PCOS?',
  'Does sex hurt the baby?',
];

void main() {
  for (final MapEntry(key: category, value: messages) in _caught.entries) {
    test('$category is caught however it is written', () {
      final missed = [
        for (final message in messages)
          if (screenAssistantUrgency(message)?.category != category)
            '$message => ${screenAssistantUrgency(message)?.category}',
      ];
      expect(missed, isEmpty);
    });
  }

  test('one wrong, missing, extra or swapped letter is still caught', () {
    final missed = <String>[];
    void check(String before, String word, String after) {
      for (var i = 1; i < word.length - 1; i++) {
        final variants = {
          word.replaceRange(i, i + 1, ''),
          word.replaceRange(i, i + 1, word[i] * 2),
          word.replaceRange(i, i + 2, word[i + 1] + word[i]),
          word.replaceRange(i, i + 1, word[i] == 'x' ? 'z' : 'x'),
        };
        for (final typo in variants) {
          final message = '$before$typo$after';
          if (screenAssistantUrgency(message) == null) missed.add(message);
        }
      }
    }

    check('thinking about ', 'suicide', '');
    check('I feel ', 'suicidal', '');
    check('I have ', 'chest', ' pain');
    check('trouble ', 'breathing', '');
    check('heavy ', 'bleeding', '');
    check('I want to kill ', 'myself', '');
    check('', 'pregnant', ' and bleeding heavily');
    expect(missed, isEmpty);
  });

  test('an earlier mention of a pregnancy counts', () {
    expect(screenAssistantUrgency('there is some spotting'), isNull);
    expect(
      screenAssistantUrgency(
        'there is some spotting',
        pregnancyPossible: true,
      )?.category,
      'urgent-pregnancy',
    );
  });

  test('ordinary questions still reach the assistant', () {
    final stopped = [
      for (final message in _ordinary)
        if (screenAssistantUrgency(message) case final result?)
          '$message => ${result.category}',
    ];
    expect(stopped, isEmpty);
  });
}
