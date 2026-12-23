// Port of app/src/content/pregnancyGuide.ts and pregnancyWeeks.ts. The text was generated from the TypeScript source by
// app/scripts/fixtures/content.export.ts, so it matches word for word.
library;

import 'content_source.dart';

class PregnancyWeekDetail {
  const PregnancyWeekDetail({
    required this.week,
    required this.trimester,
    required this.title,
    required this.overview,
    required this.development,
    required this.body,
    required this.focus,
  });
  final int week;
  final int trimester;
  final String title;
  final String overview;
  final String development;
  final String body;
  final String focus;

  Map<String, Object?> toJson() => {
    'week': week,
    'trimester': trimester,
    'title': title,
    'overview': overview,
    'development': development,
    'body': body,
    'focus': focus,
  };
}

class PregnancyChecklistItem {
  const PregnancyChecklistItem({
    required this.id,
    required this.label,
    required this.detail,
  });
  final String id;
  final String label;
  final String detail;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'detail': detail};
}

class PregnancyChecklistGroup {
  const PregnancyChecklistGroup({
    required this.id,
    required this.title,
    required this.weeks,
    required this.items,
  });
  final String id;
  final String title;
  final String weeks;
  final List<PregnancyChecklistItem> items;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'weeks': weeks,
    'items': [for (final item in items) item.toJson()],
  };
}

class PregnancyFaq {
  const PregnancyFaq({
    required this.id,
    required this.question,
    required this.answer,
    required this.sourceUrl,
  });
  final String id;
  final String question;
  final String answer;
  final String sourceUrl;

  Map<String, Object?> toJson() => {
    'id': id,
    'question': question,
    'answer': answer,
    'sourceUrl': sourceUrl,
  };
}

const String _overview =
    'Development is continuous rather than switching on at exact week boundaries. The range above is a broad orientation, and clinician-confirmed dating takes priority.';
const List<String> _bodyByTrimester = [
  'Hormonal changes can bring fatigue, breast tenderness, nausea, food changes, frequent urination, or no obvious symptoms at all.',
  'Energy or nausea may change, the uterus expands, and movement may become noticeable. Every pregnancy follows its own timeline.',
  'Growth can add pressure, breathlessness, sleep changes, swelling, practice contractions, and more frequent urination.',
];

/// Development copy with the last week each entry covers.
const List<(int, String)> _development = [
  (
    3,
    'Pregnancy dating begins at the last menstrual period. Fertilization and the earliest cell divisions usually occur later in this span.',
  ),
  (
    8,
    'Early structures that become the brain, spine, heart, limbs, lungs, and inner ear are beginning to form.',
  ),
  (
    12,
    'The limbs, eyelids, nails, liver, kidneys, and pancreas continue developing as the embryo-to-fetus transition passes.',
  ),
  (
    16,
    'Bones begin hardening, the neck and lower limbs become more defined, and hearing and lung tissue continue developing.',
  ),
  (
    20,
    'Movement control and the digestive system mature; facial features are increasingly recognizable on ultrasound.',
  ),
  (
    24,
    'Movement becomes stronger, the sucking reflex develops, and fat and the ridges that become fingerprints begin forming.',
  ),
  (
    28,
    'The nervous system develops quickly, eyelids can open and close, and the lungs begin producing surfactant.',
  ),
  (
    32,
    'Stretching, kicking, grasping, light response, blood-cell production, and continued fat gain fill this growth period.',
  ),
  (
    36,
    'Bones continue hardening while the skull stays flexible; the fetus may move toward a head-down position.',
  ),
  (
    42,
    'The lungs, brain, and nervous system continue finishing development while the body prepares for birth.',
  ),
];
const List<String> _focus = [
  'Record the first day of your last period if you know it.',
  'If pregnancy is possible, review medicines and supplements with a healthcare professional.',
  'Keep a note of cycle dates and any fertility tests you use.',
  'A test may still be too early; follow its package directions.',
  'If a test is positive, plan how to contact a prenatal-care professional.',
  'Write down medicines, supplements, allergies, and questions for your first visit.',
  'Try small, manageable meals and fluids if nausea is making intake difficult.',
  'Notice what helps fatigue and give rest the same priority as other plans.',
  'Ask when your first prenatal visit and any early tests should happen.',
  'Bring a concise medical, pregnancy, and family history to appointments.',
  'Review food safety and prenatal-vitamin questions with your care team.',
  'Make a short list of symptoms and questions rather than relying on memory.',
  'Check that upcoming screening choices and dates are clear to you.',
  'Mark the transition into the second trimester with a fresh symptom check-in.',
  'Discuss an activity plan that fits your health and pregnancy.',
  'Review hydration, regular meals, and rest as your body’s needs shift.',
  'Ask what movement may feel like and when your clinician expects it for you.',
  'Note any new pelvic, back, or sleep discomfort to discuss at your next visit.',
  'Confirm the plan and timing for an anatomy ultrasound if one is recommended.',
  'Notice movement without comparing your timeline with someone else’s.',
  'Halfway is a useful point to review appointments, support, and practical needs.',
  'Start a private list of birth, feeding, and postpartum questions.',
  'Learn which hospital or birth-setting number to call after hours.',
  'Ask your clinician how they want you to respond to movement changes.',
  'Review urgent pregnancy warning signs with the people supporting you.',
  'Check the upcoming schedule for any recommended screening or lab work.',
  'Notice whether sleep, work, or pain changes need additional support.',
  'Prepare for the third trimester by reviewing transport and appointment plans.',
  'Ask for personalized guidance on movement awareness or kick counting.',
  'Keep emergency contacts and your prenatal-care details easy to reach.',
  'Discuss vaccines, infant feeding, and postpartum care with your care team.',
  'Consider what practical support you may want during the first weeks after birth.',
  'Draft a flexible birth-preference page for a conversation with your clinician.',
  'Ask how to recognize labor and when your care team wants you to call.',
  'Confirm any remaining tests, appointments, and hospital or birth-center plans.',
  'Pack only what helps you feel prepared; essentials can stay simple.',
  'Review transport, pet or child care, and the first call you will make.',
  'Keep watching for changes in movement and follow your clinician’s instructions.',
  'Rest, hydrate, and keep plans flexible as the estimated date approaches.',
  'Remember that the due date is an estimate, not an appointment.',
  'Follow your care team’s monitoring and next-step plan.',
  'Follow your care team’s monitoring and next-step plan.',
  'Follow your care team’s monitoring and next-step plan.',
];

/// Details for a gestational week, clamped to 0–42.
PregnancyWeekDetail pregnancyWeekDetail(int week) {
  final safe = week.clamp(0, 42);
  final trimester = safe < 14
      ? 1
      : safe < 28
      ? 2
      : 3;
  return PregnancyWeekDetail(
    week: safe,
    trimester: trimester,
    title: 'Week $safe',
    overview: _overview,
    development: _development.firstWhere((entry) => safe <= entry.$1).$2,
    body: _bodyByTrimester[trimester - 1],
    focus: _focus[safe],
  );
}

/// One line per gestational week (LMP-dated); the index is the week number.
const List<String> pregnancyWeeks = [
  'Week 0, counted from your last period; conception is still ahead.',
  'Week 1, the body prepares a fresh uterine lining.',
  'Week 2, ovulation approaches; fertilization typically happens near the end of this week.',
  'Week 3, a fertilized egg divides on its way to the uterus.',
  'Week 4, implantation; a home test may now turn positive.',
  'Week 5, early brain, spine, and cardiac structures are beginning to develop.',
  'Week 6, about the size of a lentil; early nausea often arrives.',
  'Week 7, limb buds sprout; the brain grows fast.',
  'Week 8, fingers and toes take shape; fatigue peaks for many.',
  'Week 9, officially a fetus now; all major organs have started.',
  'Week 10, organs and body structures continue developing rather than changing on an exact date.',
  'Week 11, about the size of a fig; the head is nearly half the body.',
  'Week 12, reflexes appear; many people share the news after this week.',
  'Week 13, the first trimester is nearing its close; symptoms may ease, persist, or change.',
  'Week 14, the roof of the mouth closes; expressions flicker.',
  'Week 15, bones harden; the scalp pattern is set.',
  'Week 16, about the size of an avocado; you may feel flutters soon.',
  'Week 17, the skeleton shifts from cartilage to bone.',
  'Week 18, ears are in place; loud sounds may register.',
  'Week 19, a protective coating (vernix) covers the skin.',
  'Week 20, halfway; the anatomy scan usually happens now.',
  'Week 21, movements become unmistakable kicks.',
  'Week 22, about the size of a papaya; eyebrows are in.',
  'Week 23, hearing sharpens; your voice is the soundtrack.',
  'Week 24, movement and lung development continue; individual medical outlook depends on many factors.',
  'Week 25, responds to light and sound with movement.',
  'Week 26, eyes open for the first time.',
  'Week 27, the second trimester is nearing its close; sleep and comfort may shift.',
  'Week 28, regular kick patterns emerge; many clinicians suggest counting them.',
  'Week 29, rapid brain growth; the head grows to match.',
  'Week 30, about the size of a cabbage; practice contractions may start.',
  'Week 31, fat accumulates; skin smooths out.',
  'Week 32, many babies settle head-down around now.',
  'Week 33, bones firm up, except the flexible skull.',
  'Week 34, the immune system stocks up on your antibodies.',
  'Week 35, growth and lung, brain, and nervous-system development continue.',
  'Week 36, "early term" is one week away; bag-packing territory.',
  'Week 37, early term; labor could reasonably start any time.',
  'Week 38, full term approaches; the brain is still wiring furiously.',
  'Week 39, full term; the due date is an estimate, not an appointment.',
  'Week 40, the classic finish line; only about 1 in 20 arrive exactly on it.',
];

const List<PregnancyChecklistGroup> pregnancyChecklists = [
  PregnancyChecklistGroup(
    id: 'getting-started',
    title: 'Getting started',
    weeks: 'Positive test through first visit',
    items: [
      PregnancyChecklistItem(
        id: 'contact-care',
        label: 'Contact a prenatal-care professional',
        detail: 'Ask when they want to see you and what information to bring.',
      ),
      PregnancyChecklistItem(
        id: 'medication-review',
        label: 'Review medicines and supplements',
        detail: 'Do not stop prescribed medicine without professional advice.',
      ),
      PregnancyChecklistItem(
        id: 'prenatal-plan',
        label: 'Confirm a prenatal-vitamin plan',
        detail: 'Ask what dose and ingredients are right for you.',
      ),
      PregnancyChecklistItem(
        id: 'history',
        label: 'Gather your health history',
        detail: 'Include prior pregnancies, conditions, surgeries, allergies, and family history.',
      ),
    ],
  ),
  PregnancyChecklistGroup(
    id: 'first-trimester',
    title: 'First trimester',
    weeks: 'Weeks 0–13',
    items: [
      PregnancyChecklistItem(
        id: 'first-visit',
        label: 'Attend or schedule the first prenatal visit',
        detail: 'Use it to confirm dating and ask about the care schedule.',
      ),
      PregnancyChecklistItem(
        id: 'screening-options',
        label: 'Review screening choices',
        detail: 'Timing and options depend on your history and preferences.',
      ),
      PregnancyChecklistItem(
        id: 'food-safety',
        label: 'Review nutrition and food safety',
        detail: 'Use guidance from your clinician and current public-health sources.',
      ),
      PregnancyChecklistItem(
        id: 'support-plan',
        label: 'Identify practical and emotional support',
        detail: 'Transportation, work, childcare, and mental health all belong in prenatal care.',
      ),
    ],
  ),
  PregnancyChecklistGroup(
    id: 'second-trimester',
    title: 'Second trimester',
    weeks: 'Weeks 14–27',
    items: [
      PregnancyChecklistItem(
        id: 'anatomy-plan',
        label: 'Confirm the anatomy-ultrasound plan',
        detail: 'Ask what it can and cannot show and when results arrive.',
      ),
      PregnancyChecklistItem(
        id: 'movement-guidance',
        label: 'Ask about movement expectations',
        detail: 'There is individual variation, especially early on.',
      ),
      PregnancyChecklistItem(
        id: 'activity',
        label: 'Review physical activity',
        detail: 'Ask about activities, adaptations, hydration, and warning signs for you.',
      ),
      PregnancyChecklistItem(
        id: 'future-screening',
        label: 'Preview upcoming screening',
        detail: 'Your care team can explain which labs or tests are recommended and why.',
      ),
    ],
  ),
  PregnancyChecklistGroup(
    id: 'third-trimester',
    title: 'Third trimester',
    weeks: 'Weeks 28–birth',
    items: [
      PregnancyChecklistItem(
        id: 'movement-plan',
        label: 'Know the movement-change plan',
        detail: 'Ask exactly who to call and when if movement changes.',
      ),
      PregnancyChecklistItem(
        id: 'birth-preferences',
        label: 'Discuss flexible birth preferences',
        detail: 'Include pain support, communication, and what matters most if plans change.',
      ),
      PregnancyChecklistItem(
        id: 'labor-call',
        label: 'Know when and where to call',
        detail: 'Save your care team and birth-setting numbers offline.',
      ),
      PregnancyChecklistItem(
        id: 'postpartum-support',
        label: 'Plan early postpartum support',
        detail: 'Include recovery, feeding help, sleep, mental health, meals, and transport.',
      ),
    ],
  ),
];

const List<PregnancyFaq> pregnancyFaqs = [
  PregnancyFaq(
    id: 'dating',
    question: 'Why does pregnancy start before conception?',
    answer: 'Clinical gestational age is usually counted from the first day of the last menstrual period. That adds roughly two weeks before fertilization for a typical cycle.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/how-your-fetus-grows-during-pregnancy',
  ),
  PregnancyFaq(
    id: 'due-date',
    question: 'Is the due date exact?',
    answer: 'No. It is an estimated date used to track gestational age and time care. Your clinician may adjust dating using history and ultrasound information.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/how-your-fetus-grows-during-pregnancy',
  ),
  PregnancyFaq(
    id: 'prenatal-care',
    question: 'When should prenatal care begin?',
    answer: 'Contact a prenatal-care professional after a positive test or when you think you may be pregnant. They can set visit timing around your health and history.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/prenatal-care',
  ),
  PregnancyFaq(
    id: 'vitamin',
    question: 'What should I know about prenatal vitamins?',
    answer: 'Needs vary. Review the product and dose with a healthcare professional, and do not double doses. A balanced diet and a prenatal supplement serve different roles.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/healthy-eating-during-pregnancy',
  ),
  PregnancyFaq(
    id: 'exercise',
    question: 'Can I exercise during pregnancy?',
    answer: 'For many healthy, uncomplicated pregnancies, regular moderate activity is considered safe. Ask your clinician about your conditions, current routine, and warning signs.',
    sourceUrl:
        'https://www.acog.org/womens-health/faqs/exercise-during-pregnancy',
  ),
  PregnancyFaq(
    id: 'movement',
    question: 'How much fetal movement is normal?',
    answer: 'Movement patterns differ. What matters is a change from the pattern you know. Ask your clinician when and how they want you to monitor and respond.',
    sourceUrl: 'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
  ),
  PregnancyFaq(
    id: 'bleeding',
    question: 'Should bleeding be checked?',
    answer: 'Contact your prenatal-care team about bleeding. Bleeding heavier than spotting during pregnancy is an urgent maternal warning sign and needs immediate medical care.',
    sourceUrl: 'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
  ),
  PregnancyFaq(
    id: 'symptoms',
    question: 'Do symptoms show whether a pregnancy is healthy?',
    answer: 'No. Symptoms can be strong, mild, change, or be absent. An app cannot use symptoms to confirm how a pregnancy is progressing.',
    sourceUrl: 'https://www.acog.org/womens-health/pregnancy/during-pregnancy',
  ),
];

const List<ContentSource> pregnancySources = [
  ContentSource(
    label: 'ACOG: How your fetus grows during pregnancy',
    url: 'https://www.acog.org/womens-health/faqs/how-your-fetus-grows-during-pregnancy',
  ),
  ContentSource(
    label: 'ACOG: Prenatal care',
    url: 'https://www.acog.org/womens-health/faqs/prenatal-care',
  ),
  ContentSource(
    label: 'CDC: Urgent maternal warning signs',
    url: 'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
  ),
];
