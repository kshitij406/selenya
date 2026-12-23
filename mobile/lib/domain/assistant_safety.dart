// Deterministic guardrail that runs before any model or network request.
// Wider than app/src/lib/assistantSafety.ts, which missed plurals, spelling
// mistakes and everyday phrases. A false alarm is better than a miss.

class AssistantSafetyIntercept {
  const AssistantSafetyIntercept(this.category, this.response);

  /// immediate-danger | urgent-pregnancy | urgent-physical | heavy-bleeding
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
  'pregnant pregnancy pregnancies preggo preggers miscarriage miscarrying '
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
  'feeling feelings peeling healing killed skilled test rest',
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
}

bool _selfHarm(_Message m) =>
    m.has(_suicide) ||
    m.then(_hurt, _self, 3) ||
    m.then({'self'}, {..._hurt, 'injury', 'injuring', 'mutilation'}, 1) ||
    m.saysAny(const [
      'selfharm',
      'selfharming',
      'kill me',
      'kys',
      'wanna kms',
    ]) ||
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

bool _physical(_Message m) =>
    m.near(_chest, _chestTrouble, 7) ||
    m.near(_breathTrouble, _breath, 4) ||
    m.has(_breathless) ||
    m.saysAny(const [
      'cant get air',
      'cant get any air',
      'cant get enough air',
    ]) ||
    _faint(m) ||
    m.near(_soak, _pad, 6) && m.has(_hour);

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
    m.near(_big, _clots, 3);

bool _pregnancy(_Message m) =>
    m.has(_pregnant) ||
    m.then({'positive'}, {'test', 'tests'}, 3) ||
    m.then({'test'}, {'positive'}, 3) ||
    m.then({'missed', 'late', 'skipped'}, _flow, 2) ||
    m.says('weeks along');

/// A match sends a conservative care message instead of the question. No match
/// never means a symptom is safe. [pregnancyPossible] is for a pregnancy known
/// from earlier messages or from what the user logged.
AssistantSafetyIntercept? screenAssistantUrgency(
  String message, {
  bool pregnancyPossible = false,
}) {
  final m = _Message(message);
  if (_selfHarm(m)) return _immediateDanger;
  if ((pregnancyPossible || _pregnancy(m)) &&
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
  if (_bleedingHeavily(m)) return _heavyBleeding;
  return null;
}

/// Whether [message] mentions a possible pregnancy, for the messages after it.
bool mentionsPregnancy(String message) => _pregnancy(_Message(message));
