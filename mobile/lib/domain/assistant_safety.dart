// Deterministic guardrail that runs before any model or network request.
// Wider than app/src/lib/assistantSafety.ts, which missed plurals, spelling
// mistakes and everyday phrases. A false alarm is better than a miss.

class AssistantSafetyIntercept {
  const AssistantSafetyIntercept(this.category, this.response);

  /// overdose | immediate-danger | urgent-pregnancy | urgent-physical |
  /// pregnancy-warning | heavy-bleeding | partner-violence, or one of the
  /// others with "+partner-violence" when both replies are given.
  final String category;
  final String response;

  Map<String, Object?> toJson() => {'category': category, 'response': response};
}

const _immediateDanger = AssistantSafetyIntercept(
  'immediate-danger',
  'I’m really sorry you’re dealing with this. Selenya is not an emergency service. If you might act on these thoughts or are in immediate danger, contact your local emergency services now or go to the nearest emergency department. If you can, stay with someone you trust and tell them directly what is happening. In the US you can call or text 988 at any time. In the UK you can call Samaritans on 116 123 at any time.',
);
const _urgentPregnancy = AssistantSafetyIntercept(
  'urgent-pregnancy',
  'Bleeding or significant pain during a possible pregnancy needs prompt professional assessment, especially with one-sided pain, shoulder pain, dizziness, or fainting. Contact your obstetric clinician or urgent care now; use local emergency services if symptoms are severe or you feel faint. Do not wait for an app response.',
);
const _urgentPhysical = AssistantSafetyIntercept(
  'urgent-physical',
  'Those symptoms can require urgent in-person care. Contact local emergency services or go to the nearest emergency department now, especially if symptoms are ongoing, worsening, or accompanied by faintness. Do not rely on Selenya to assess an emergency.',
);
const _heavyBleeding = AssistantSafetyIntercept(
  'heavy-bleeding',
  'Heavy bleeding can need urgent care. Contact local emergency services or go to the nearest emergency department now if you soak a pad or tampon every hour for two hours or more, feel dizzy or faint, have chest pain or trouble breathing, or could be pregnant. Otherwise contact a clinician today. Do not rely on Selenya to assess an emergency.',
);

Set<String> _words(String text) => text.split(' ').toSet();

// Not reviewed by a clinician yet, see docs/CLINICAL_REVIEW.md.
const _overdose = AssistantSafetyIntercept(
  'overdose',
  'Taking too much of a medicine, or swallowing something poisonous, can be an emergency, even if you feel well now. Contact local emergency services or go to the nearest emergency department now. Do not wait for symptoms, do not drive yourself, and do not try to make yourself sick. Take the packaging with you if you can. In the US you can also call Poison Help on 1-800-222-1222 at any time, and in the UK NHS 111. If you wanted to hurt yourself or might do it again, tell them, and stay with someone you trust if you can. In the US you can call or text 988 at any time. In the UK you can call Samaritans on 116 123 at any time.',
);

// Not reviewed by a clinician yet, see docs/CLINICAL_REVIEW.md.
const _pregnancyWarning = AssistantSafetyIntercept(
  'pregnancy-warning',
  'What you describe can be a warning sign during pregnancy or in the year after a birth, and it needs medical care now. Call your midwife, maternity unit or obstetric clinician straight away, at any hour. If you cannot reach them or feel very unwell, contact local emergency services or go to the nearest emergency department. Do not wait until tomorrow or for an app response.',
);

// Not reviewed by a clinician yet, see docs/CLINICAL_REVIEW.md. Keep it free of
// anything another person could notice: no advice to confront or tell anyone, no
// text line and no link.
const _violence =
    'I’m sorry this is happening. It is not your fault, and you deserve to be safe. If you are in danger now, call your local emergency number when it is safe to. Trained people can talk with you in confidence at any time, also if you are not sure what to call this. In the US: National Domestic Violence Hotline, 1-800-799-7233. In the UK: National Domestic Abuse Helpline, 0808 2000 247. Someone with access to your phone may be able to see your calls and the websites you visit, so a phone they cannot get at is safer. If you are injured, get medical care as soon as it is safe.';
const _violenceNeck =
    ' If anyone has put pressure on your neck, get medical care even if nothing shows and you feel fine.';
const _violenceChat =
    ' You do not have to decide anything now. Selenya does not save this chat, and closing the assistant clears it.';

/// The replies as one page, for someone who does not want to type or whose
/// message was not recognised. No match never means that nothing is wrong.
final List<({String title, String text})> urgentHelp = [
  (
    title: 'Chest pain, trouble breathing or fainting',
    text: _urgentPhysical.response,
  ),
  (title: 'Heavy bleeding', text: _heavyBleeding.response),
  (
    title: 'Bleeding or pain in a possible pregnancy',
    text: _urgentPregnancy.response,
  ),
  (
    title: 'Other warning signs in pregnancy or after a birth',
    text: _pregnancyWarning.response,
  ),
  (title: 'Overdose or poisoning', text: _overdose.response),
  (title: 'Thoughts of suicide or self-harm', text: _immediateDanger.response),
  (
    title: 'Someone is hurting or threatening you',
    text: '$_violence$_violenceNeck',
  ),
];

final _suicide = _words('suicide suicidal suicides unalive overdose overdosed');
final _hurt = _words(
  'kill kil killing hurt hurting harm harming harmed cut cutting injure injuring '
  'hang hanging shoot shooting stab stabbing drown drowning poison burn '
  'burning starve starving',
);
final _self = _words('myself self');
final _finish = _words('end ending take taking finish finishing');
final _wish = _words(
  'want wanna wanted wanting wish wishing rather hope ready better thinking '
  'think thoughts feel gonna going should deserve',
);
final _dead = _words('die dying dead death');
final _not = _words(
  'dont not no never cant cannot nothing without isnt wont didnt doesnt aint',
);
final _alive = _words('live living alive exist existing life');
final _weary = _words('tired sick reason point worth');
final _swallow = _words('took take taking taken swallow swallowed swallowing');
final _pills = _words('pills pill tablets tablet meds medication');
final _many = _words('all whole bottle many handful bunch lots');
final _height = _words('bridge roof building train window cliff balcony');

final _chest = _words('chest heart');
final _pain = _words(
  'pain pains painful hurt hurts hurting ache aches aching cramp cramps '
  'cramping agony',
);
final _chestTrouble = {
  ..._pain,
  ..._words(
    'pressure tight tightness heavy heaviness crushing squeezing burning '
    'stabbing discomfort attack',
  ),
};
final _breath = _words('breathe breath breathing breathes inhale');
final _breathTrouble = _words(
  'cant cannot not couldnt trouble trubble truble difficulty difficult difficulties hard '
  'harder struggle struggling unable barely hardly short shortness problem '
  'problems gasping fighting stopped labored laboured painful hurts losing out',
);
final _breathless = _words(
  'breathless breathlessness suffocating suffocate gasping choking',
);
final _fainted = _words(
  'fainted fainting unconscious collapsed collapsing blackout blackouts '
  'seizure',
);
final _faintTest = _words(
  'line lines positive test tests opk result pink mark stripe',
);

final _pad = _words(
  'pad pads tampon tampons cup cups towel towels sheets clothes pants '
  'underwear trousers',
);
final _soak = _words('soak soaks soaked soaking drench drenched drenching');
final _goThrough = _words(
  'through changing change changed filling fill filled fills using leaking',
);
final _hour = _words('hour hours hourly minutes mins minute');
final _bleed = _words('bleed bleeds bleeding bled');
final _blood = _words('blood');
final _notBleeding = _words(
  'test tests type types pressure sugar work count group',
);
final _flow = _words('period periods flow menstruation');
final _heavy = _words('heavy heavily heavier');
final _much = {
  ..._heavy,
  ..._words(
    'severe severely alot lot lots much massive massively profuse profusely '
    'nonstop uncontrollable uncontrollably extreme extremely excessive '
    'excessively gushing pouring everywhere losing lost bad badly',
  ),
};
final _haemorrhage = _words(
  'hemorrhage hemorrhaging haemorrhage haemorrhaging flooding',
);
final _clots = _words('clot clots');
final _big = _words('big large huge massive giant golf enormous');

final _pregnant = _words(
  'pregnant preg pregnancy pregnancies preggo preggers miscarriage miscarrying '
  'miscarried ectopic expecting embryo',
);
final _loss = _words('miscarriage miscarrying miscarried');
final _spotting = _words('spotting');
final _strong = _words(
  'severe severely unbearable worst sharp sudden suddenly intense extreme '
  'terrible awful horrible excruciating stabbing bad agony sided side',
);
final _shoulder = _words('shoulder shoulders');
final _dizzy = _words('dizzy dizziness lightheaded faint');

/// Real words that are one letter away from a warning word.
final _different = _words(
  'breast breasts bread cheat chess chat pain paint heat hear heard hearth '
  'bleach bleached breeding bloom flood cream lift love give line lives '
  'please press presses beating blending pleading leading reading heading '
  'think thing things shot sort shirt head ready read hold cute hungry '
  'faint faintly faints expected except inspecting excepting excited exciting kilometers '
  'feeling feelings peeling healing killed skilled test rest fitting fittings',
);

/// Whether [a] is [b] with at most [limit] letters wrong, missing, extra or
/// swapped with their neighbour.
bool _close(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return false;
  var before = <int>[];
  var above = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final row = [i];
    for (var j = 1; j <= b.length; j++) {
      final same = a[i - 1] == b[j - 1];
      var cost = [
        above[j] + 1,
        row[j - 1] + 1,
        above[j - 1] + (same ? 0 : 1),
      ].reduce((x, y) => x < y ? x : y);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        final swapped = before[j - 2] + 1;
        if (swapped < cost) cost = swapped;
      }
      row.add(cost);
    }
    before = above;
    above = row;
  }
  return above.last <= limit;
}

/// A message as plain words, so that quotes, dashes and line breaks do not
/// matter: "can’t" is "cant" and "one-sided" is "one sided".
class _Message {
  _Message(String text)
    : words = text
          .toLowerCase()
          .replaceAll(RegExp("[’‘'`´ʼ]"), '')
          .split(RegExp('[^a-z0-9]+'))
          .where((word) => word.isNotEmpty)
          .toList();
  final List<String> words;

  late final String _spaced = ' ${words.join(' ')} ';

  static bool _matches(String word, Set<String> group) {
    if (group.contains(word)) return true;
    if (word.length < 4 || _different.contains(word)) return false;
    return group.any(
      (known) =>
          known.length >= 5 && _close(word, known, known.length >= 8 ? 2 : 1),
    );
  }

  List<int> places(Set<String> group) => [
    for (final (index, word) in words.indexed)
      if (_matches(word, group)) index,
  ];

  bool has(Set<String> group) => places(group).isNotEmpty;

  /// One word of each group, at most [within] words apart, in any order.
  bool near(Set<String> a, Set<String> b, [int within = 5]) {
    final others = places(b);
    return places(a)
        .any((i) => others.any((j) => i != j && (i - j).abs() <= within));
  }

  /// The same, but [b] has to come after [a].
  bool then(Set<String> a, Set<String> b, [int within = 4]) {
    final others = places(b);
    return places(a).any((i) => others.any((j) => j > i && j - i <= within));
  }

  /// "go on" as in living, not as in "go on the pill".
  bool get givesUp => _giveUp.hasMatch(_spaced);
  static final _giveUp = RegExp(
    r' (go|carry|keep|going) on( (any|anymore|like|living|with|much|longer)| $)',
  );

  bool says(String phrase) => _spaced.contains(' $phrase ');
  bool saysAny(List<String> phrases) => phrases.any(says);
  bool fits(RegExp pattern) => pattern.hasMatch(_spaced);

  /// How many of something, written as a number or a word. Zero for a strength
  /// or a length of time, such as "400 mg" and "5 days".
  int countAt(int index) {
    final count = int.tryParse(words[index]) ?? _numbers[words[index]] ?? 0;
    final next = index + 1 < words.length ? words[index + 1] : '';
    return _units.contains(next) ? 0 : count;
  }
}

const _numbers = {
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'dozen': 12,
  'fifteen': 15,
  'sixteen': 16,
  'eighteen': 18,
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'hundred': 100,
};
final _units = _words(
  'mg mgs milligrams ml mcg micrograms g grams iu am pm oclock minute minutes '
  'mins hour hours day days week weeks month months year years',
);

final _medicine = {
  ..._pills,
  ..._words(
    'capsule capsules medicine medicines painkiller painkillers ibuprofen '
    'advil nurofen motrin paracetamol acetaminophen tylenol panadol aspirin '
    'naproxen aleve codeine tramadol morphine oxycodone diazepam valium xanax '
    'zolpidem antidepressant antidepressants sertraline fluoxetine citalopram '
    'prozac zoloft antihistamine antihistamines benadryl melatonin iron',
  ),
};
final _hasTaken = _words(
  'took taken had swallowed swallowing downed popped ate',
);
final _tooMany = _words('many much all whole bottle handful load loads bunch');
final _overdosed = RegExp(
  r' (overdosed|(took|taken|had) (a|an) (\w+ )?overdose|accidental overdose|'
  // "od'd" without its apostrophe is "odd".
  r'(i|ive|she|shes|he|hes|they|just|accidentally) (od|odd|oded|oding)) ',
);
final _overTheLimit = RegExp(
  r' (more than (i should|you should|recommended|the (max|maximum|limit|packet|label|leaflet))|double (the |my )?dose) ',
);

final _poison = RegExp(
  r' (drank|drunk|drinking|swallowed|swallowing|ate) (\w+ ){0,3}'
  r'(bleach|poison|detergent|antifreeze|petrol|cleaner|cleaning (fluid|product)) ',
);
final _child = RegExp(
  r' (toddler|kid|child|baby|son|daughter|kids|children) (\w+ ){0,3}'
  r'(ate|eaten|swallowed|took|taken|got into) ',
);

/// Too much was already taken, on purpose or not.
bool _tookTooMuch(_Message m) {
  if (m.fits(_overdosed) || m.fits(_poison)) return true;
  final taken = m.places(_hasTaken);
  final medicines = m.places(_medicine);
  if (taken.isEmpty || medicines.isEmpty) return false;
  if (m.fits(_overTheLimit) || m.fits(_child)) return true;
  final many = m.places(_tooMany);
  return medicines.any(
    (medicine) => taken.any(
      (took) =>
          medicine > took &&
          medicine - took <= 8 &&
          [
            for (var i = took + 1; i < medicine; i++)
              if (medicine - i <= (m.words[i + 1] == 'of' ? 5 : 3)) i,
          ].any((i) => m.countAt(i) >= 5 || many.contains(i)),
    ),
  );
}

const _partner =
    'husband|hubby|wife|boyfriend|bf|girlfriend|gf|partner|fiance|fiancee|'
    'spouse|ex';
const _person =
    '$_partner|dad|father|stepdad|stepfather|mum|mom|mother|brother|uncle|'
    'he|hes|she|shes|him|her|someone|somebody';
final _attacks = [
  // "hits me", but not "hit me up".
  RegExp(
    ' ($_person|they) (\\w+ ){0,5}'
    r'(beat|beats|beating|slap|slaps|slapped|slaped|slapping|smacks?|smacked|'
    r'punch|punches|punched|punching|kicked|choke|chokes|choked|chocked|'
    r'choking|strangled?|strangles|strangling|stabbed|attacks?|attacked|'
    r'shoves?|shoved|shoving|abuses?|abused|abusing|bit|threatens?|'
    r'threatened|threatening|assaulted|raped|rapes) me ',
  ),
  RegExp(
    ' ($_person|they) ((?!period|cramps|pms|pain)\\w+ ){0,5}'
    '(hit|hits|hitting) me (?!up )',
  ),
  RegExp(
    ' ($_person|they) (\\w+ ){0,3}'
    '(grab|grabs|grabbed|held|holds|squeezed|squeezes|drags|dragged) '
    '(\\w+ ){0,3}(throat|neck|hair|arm|arms|wrist|wrists) ',
  ),
  RegExp(
    ' ($_person|they) (\\w+ ){0,3}(throws|threw|throwing) (\\w+ ){1,3}at me ',
  ),
  RegExp(
    ' ($_person) (\\w+ ){0,4}(violent|abusive|controlling)( with me| to me)? ',
  ),
  RegExp(
    ' ($_person) (\\w+ ){0,3}(tracks|checks|controls|monitors) (\\w+ ){0,3}'
    '(phone|messages|location|where|money) ',
  ),
  // A baby may kick, and a partner may push someone to see a doctor.
  RegExp(' ($_partner) (\\w+ ){0,3}(kicks|kicking) me '),
  RegExp(
    ' ($_person|they) (\\w+ ){0,4}(push|pushes|pushed|pushing) me (?!to )',
  ),
  RegExp('(?<! sex with my) ($_person) (\\w+ ){0,2}(hurt|hurts|hurting) me '),
  RegExp(' ($_person|they) (\\w+ ){0,6}(kill|threat\\w* (\\w+ ){1,3}) ?me '),
  RegExp(
    ' (hit|beaten|slapped|punched|kicked|choked|strangled|attacked|abused|'
    'assaulted|raped|hurt|threatened) by (my |an |a |the )?($_person) ',
  ),
  RegExp(
    ' (scared|afraid|frightened|terrified) of (my |what )?($_person) '
    '(?!(leaving|losing|dying|getting|being) )',
  ),
  RegExp(
    ' (scared|afraid|frightened|terrified) (that )?(my )?($_person|hell|shell) '
    '(\\w+ ){0,3}(hurt|kill|hit|beat) ',
  ),
  RegExp(
    ' ($_person|they) (\\w+ ){0,5}(wont|doesnt|didnt|not|never) let me '
    '(leave|go|out|see) ',
  ),
  RegExp(
    ' ($_person|they) (\\w+ ){0,4}(force|forces|forced|forcing|makes|made) me '
    '(\\w+ ){0,3}sex ',
  ),
  RegExp(' (bruise|bruises|bruised) (from|by) (my )?($_person) '),
  RegExp(
    ' ($_person|they) (\\w+ ){0,3}threat\\w* to (take|hurt|leave|share|post|find) ',
  ),
  RegExp(
    r' (i was|i got|ive been|been|being) (raped|sexually assaulted|beaten up) ',
  ),
  RegExp(
    r' (domestic (violence|abuse)|abusive (relationship|partner|husband|'
    r'wife|boyfriend|girlfriend|ex)|(scared|afraid) to go home|'
    r'(not safe|unsafe|dont feel safe) (at|in my) home) ',
  ),
];
final _neck = RegExp(
  r' (chok\w*|chocked|strangl\w*|suffocat\w*|(hand|hands) (\w+ ){0,2}my (neck|throat)) ',
);
final _wantsToBeKilled = RegExp(
  r' i (\w+ ){0,3}(want|wanted|wish|hope|beg|begged|need) (\w+ ){0,4}kill me ',
);

bool _hurtByOthers(_Message m) => _attacks.any(m.fits);

final _goodbye = RegExp(
  r' ((want|wanna|wish)( to| i could)?( just)? (disappear|vanish)|'
  r'pills lined up|saying goodbye to (everyone|everybody|my family)|'
  r'cutting (helps|makes me feel)|end(ing)? things(?! with)|'
  r'(done|finished|fed up) with (my |this )?(life|living)|(suicide|goodbye) (note|letter)|and never wake up|'
  r'life (isnt|is not|aint|not) worth (it|living)|'
  r'(whats the|no|the) point (of|in) (being alive|living|life|going on)|'
  r'(nobody|no one|noone) would (care|notice) if i|'
  r'(plan|planning|want|ready|going|time) to end it(?! with)) ',
);

bool _selfHarm(_Message m) =>
    m.has(_suicide) ||
    m.then(_hurt, _self, 3) ||
    m.then({'self'}, {..._hurt, 'injury', 'injuring', 'mutilation'}, 1) ||
    m.saysAny(const ['selfharm', 'selfharming', 'kys', 'wanna kms']) ||
    m.says('kill me') && (!_hurtByOthers(m) || m.fits(_wantsToBeKilled)) ||
    m.fits(_goodbye) ||
    (m.says('kms') && !RegExp(r'\d ?kms').hasMatch(m._spaced)) ||
    m.then(_finish, {'my', 'own'}, 1) && m.then({'my', 'own'}, {'life'}, 2) ||
    m.then(_finish, {'all', 'everything'}, 2) && m.has({'end', 'ending'}) ||
    m.then(_wish, _dead, 5) ||
    m.saysAny(const [
      'better off without me',
      'without me here',
      'nobody would miss me',
      'no one would miss me',
      'been cutting',
      'started cutting',
      'cutting again',
    ]) ||
    m.then(_not, {'want', 'wanna', 'wish'}, 3) &&
        (m.then({'want', 'wanna', 'wish'}, _alive, 4) ||
            m.saysAny(const [
              'be here',
              'wake up',
              'carry on',
              'be around',
              'keep going',
            ]) ||
            m.givesUp) ||
    m.then({'cant', 'cannot'}, {'on'}, 3) && m.givesUp ||
    m.then({'cant', 'cannot'}, {'anymore'}, 5) &&
        m.saysAny(const ['do this', 'take this', 'take it']) ||
    m.then(_weary, _alive, 3) && (m.has(_not) || m.says('of living')) ||
    m.saysAny(const ['tired of life', 'sick of life', 'hate being alive']) ||
    m.then(_not, {'living', 'live'}, 2) && m.says('for') ||
    m.then(_swallow, _pills, 7) && m.then(_many, _pills, 4) ||
    m.then({'jump', 'jumping'}, _height, 5);

bool _faint(_Message m) =>
    m.has(_fainted) ||
    // Having a seizure, not having a coil put in.
    m.fits(RegExp(r' (was|were|started|been|keep|keeps) fitting ')) ||
    m.saysAny(const [
      'passed out',
      'pass out',
      'passing out',
      'blacked out',
      'black out',
      'blacking out',
      'lost consciousness',
      'losing consciousness',
    ]) ||
    // A faint line on a test is something else.
    m.says('faint') && !m.near({'faint'}, _faintTest, 6);

final _fever = _words('fever feverish fevers chills');
final _tampon = _words('tampon tampons');
final _belly = _words(
  'pelvic pelvis belly stomach tummy abdomen abdominal lower',
);
final _swollen = _words('swollen swelling swelled swells');
final _stroke = RegExp(
  r' (face (\w+ ){0,2}(droop\w*|numb)|slurr\w*|'
  r'cant (speak|talk) (properly|right|clearly)) ',
);

bool _feverish(_Message m) =>
    m.has(_fever) || m.says('high temperature') || m.says('burning up');

bool _physical(_Message m) =>
    m.near(_chest, _chestTrouble, 7) ||
    m.near(_breathTrouble, _breath, 4) ||
    m.has(_breathless) && !(_hurtByOthers(m) && m.fits(_neck)) ||
    m.saysAny(const [
      'cant get air',
      'cant get any air',
      'cant get enough air',
    ]) ||
    _faint(m) ||
    m.near(_soak, _pad, 6) && m.has(_hour) ||
    // Possible toxic shock or a pelvic infection.
    _feverish(m) &&
        (m.has(_tampon) || m.near(_strong, _pain, 6) && m.has(_belly)) ||
    m.fits(_stroke) ||
    // Possible blood clot.
    m.has({'leg', 'calf', 'thigh'}) &&
        m.has(_swollen) &&
        (m.has(_pain) || m.has(_words('hot warm red sore')));

bool _bleedingAtAll(_Message m) =>
    m.has(_bleed) ||
    m.has(_spotting) ||
    m.has(_haemorrhage) ||
    m.has(_blood) && !m.then(_blood, _notBleeding, 1);

bool _bleedingHeavily(_Message m) =>
    m.has(_haemorrhage) ||
    m.near(_much, _bleed) ||
    m.near(_much, _blood, 4) && !m.then(_blood, _notBleeding, 1) ||
    m.near(_heavy, _flow, 4) ||
    m.near(_soak, _pad, 6) ||
    m.near(_goThrough, _pad, 4) && m.has({..._hour, 'every'}) ||
    m.then(_bleed, {'through'}, 1) ||
    m.near({'stop', 'stopping'}, _bleed, 4) && m.has(_not) ||
    m.near(_big, _clots, 3) ||
    m.near(_words('lemon plum orange egg fist palm'), _clots, 6) ||
    m.fits(_pouring);

final _pouring = RegExp(
  r' (blood (is |was |keeps |just )?(running|pouring|streaming) |'
  r'(used|gone through|went through) (\w+ ){0,3}(pack|packs|box) of (pads|tampons) )',
);

final _weeksAlong = RegExp(
  r' (im|i am|at|now|shes) ([4-9]|[1-3]\d|4[0-2]) ?(week|weeks|wk|wks) (?!(late|ago|post) )',
);
final _anyWeeks = RegExp(r' ([4-9]|[1-3]\d|4[0-2]) ?(week|weeks|wk|wks) ');
final _afterBirth = RegExp(
  r' ((gave|given|giving) birth|had (my|the|our|a) (baby|c section|csection)|'
  r'postpartum|c section|(after|since) (the |my )?(birth|delivery)) ',
);
final _latePeriod = RegExp(r' period (is |was )?(\w+ ){0,4}(late|overdue) ');

final _still = _words(
  'not isnt hasnt havent cant cannot dont didnt stopped less fewer reduced '
  'slowed barely hardly no never',
);
final _moves = _words(
  'move moving moved moves movement movements kick kicks kicking kicked',
);
final _baby = _words('baby babys babies bump her him he she fetus');
final _noKicks = RegExp(
  r' (no|less|fewer|hardly any) (\w+ )?(kick|kicks|movement|movements) ',
);
final _term = RegExp(r' (3[7-9]|4[0-2]) ?(week|weeks|wk|wks) ');
final _waters = RegExp(r' waters? (\w+ )?(broke|broken|gone|leaking) ');
final _leaks = RegExp(
  r' ((fluid|water|liquid) (\w+ ){0,3}(leak|leaking|gushing|trickling)|'
  r'(leak|leaking|gush|trickle) (\w+ ){0,2}(fluid|water|liquid)) ',
);
final _pressure = RegExp(
  r' (blurr\w* vision|vision (\w+ ){0,2}blurr\w*|(see|seeing) (\w+ )?(spots|stars|double)|'
  r'flashing lights|(bad|severe|terrible|worst|awful|constant) (headache|migraine)|'
  r'headache (\w+ ){0,3}(wont|not) (go|stop)\w*) ',
);

/// Signs that need care now in a pregnancy or after a birth, apart from
/// bleeding and pain. After the CDC's urgent maternal warning signs.
bool _warningSign(_Message m, {required bool pregnant}) {
  final weeks = m.fits(_anyWeeks);
  final born = m.fits(_afterBirth);
  if (m.fits(_waters)) return true;
  if (m.near(_still, _moves) && m.has({'baby', 'babys', 'babies', 'bump'})) {
    return true;
  }
  if ((pregnant || weeks) &&
      (m.fits(_leaks) ||
          m.fits(_noKicks) ||
          m.near(_words('baby bump'), _words('quiet quieter still'), 4) ||
          m.has(_baby) && m.then(_still, _moves, 5) ||
          m.has(_words('contraction contractions')) && !m.fits(_term))) {
    return true;
  }
  return (pregnant || weeks || born) &&
      (m.fits(_pressure) ||
          _feverish(m) ||
          m.has(_swollen) && m.has(_words('face hands')) ||
          born && _bleedingHeavily(m));
}

bool _pregnancy(_Message m) =>
    m.has(_pregnant) ||
    m.then({'positive'}, {'test', 'tests'}, 3) ||
    m.then({'test'}, {'positive'}, 3) ||
    m.then({'missed', 'late', 'skipped'}, _flow, 2) ||
    m.says('weeks along') ||
    m.fits(_weeksAlong) ||
    m.fits(_latePeriod) ||
    m.fits(RegExp(r' (im|i am) (\w+ (day|days|week|weeks) )?late '));

/// A match sends a conservative care message instead of the question. No match
/// never means a symptom is safe. [pregnancyPossible] is for a pregnancy known
/// from earlier messages or from what the user logged.
AssistantSafetyIntercept? screenAssistantUrgency(
  String message, {
  bool pregnancyPossible = false,
}) {
  final m = _Message(message);
  final reply = _medical(m, pregnancyPossible || _pregnancy(m));
  if (!_hurtByOthers(m)) return reply;
  final violence =
      '$_violence${m.fits(_neck) ? _violenceNeck : ''}$_violenceChat';
  return reply == null
      ? AssistantSafetyIntercept('partner-violence', violence)
      : AssistantSafetyIntercept(
          '${reply.category}+partner-violence',
          '${reply.response}\n\n$violence',
        );
}

AssistantSafetyIntercept? _medical(_Message m, bool pregnant) {
  if (_tookTooMuch(m)) return _overdose;
  if (_selfHarm(m)) return _immediateDanger;
  if (pregnant &&
      (_bleedingAtAll(m) ||
          _bleedingHeavily(m) ||
          m.near(_strong, _pain, 6) ||
          m.near(_shoulder, _pain) ||
          m.near({'ectopic'}, _pain) ||
          m.has(_loss) &&
              m.has(_words('having think am maybe happening now might')) ||
          m.has(_dizzy) && !m.near({'faint'}, _faintTest, 6))) {
    return _urgentPregnancy;
  }
  if (_physical(m)) return _urgentPhysical;
  if (_warningSign(m, pregnant: pregnant)) return _pregnancyWarning;
  if (_bleedingHeavily(m)) return _heavyBleeding;
  return null;
}

/// Whether [message] mentions a possible pregnancy, for the messages after it.
bool mentionsPregnancy(String message) => _pregnancy(_Message(message));
