// The design test screen: every shared part with made-up data. For
// development only, see lib/gallery_main.dart. It opens no database.
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'card.dart';
import 'cycle_ring.dart';
import 'floating_tab_bar.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'petal.dart';
import 'sample_parts.dart';
import 'sample_screens.dart';
import 'tappable.dart';
import 'tokens.dart';

class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.mode = ThemeMode.system});
  final ThemeMode mode;
  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late var _mode = widget.mode;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Selenya design',
    debugShowCheckedModeBanner: false,
    theme: designTheme(Brightness.light),
    darkTheme: designTheme(Brightness.dark),
    themeMode: _mode,
    // The reference pictures write dates this way.
    locale: const Locale('en', 'GB'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('en', 'GB')],
    home: GalleryScreen(
      mode: _mode,
      onMode: (mode) => setState(() => _mode = mode),
    ),
  );
}

const _today = 11;

/// A made-up cycle of [length] days, seen on day 12.
List<DayMark> sampleCycle(int length) {
  const flow = [0.62, 1.0, 0.9, 0.62, 0.42];
  final fertileFrom = length - 22;
  return [
    for (var i = 0; i < length; i++)
      if (i < flow.length)
        DayMark.period(level: flow[i])
      else if (i >= length - 5)
        const DayMark.expectedPeriod()
      else if (i >= fertileFrom && i < fertileFrom + 7)
        const DayMark.fertile()
      else if (i <= _today)
        DayMark.ordinary(noted: i == 8 || i == 9)
      else
        const DayMark.upcoming(),
  ];
}

DateTime _dateOf(int day) => DateTime(2026, 12, 11 + day);

const _months = {12: 'December', 1: 'January', 2: 'February'};
String _dateText(int day) {
  final date = _dateOf(day);
  return '${date.day} ${_months[date.month]}';
}

String _shortDate(int day) {
  final date = _dateOf(day);
  return '${date.day} ${_months[date.month]!.substring(0, 3)}';
}

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.mode, required this.onMode});
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onMode;
  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  /// Null is a cycle whose length is not known.
  int? _length = 32;
  int _day = _today;
  bool _logged = false;
  bool _blur = true;
  bool _largeText = false;
  MainTab _tab = MainTab.summary;
  String _flow = 'None';
  final Map<String, Strength> _body = {
    'Fatigue': Strength.medium,
    'Cramps': Strength.mild,
  };
  String? _mood = 'Calm';

  List<DayMark> get _days {
    final days = switch (_length) {
      final length? => sampleCycle(length),
      null => [...sampleCycle(60).take(_today), const DayMark.ordinary()],
    };
    if (_logged) days[_today] = const DayMark.period();
    return days;
  }

  RingCentre _centre(List<DayMark> days) {
    final day = days[_day];
    if (_day == _today && _logged) {
      return const RingCentre(
        top: 'Period',
        value: 'Day 1',
        unit: 'logged today',
      );
    }
    if (_day == _today && _length != null) {
      final from = _length! - 5 - _today;
      return RingCentre(
        top: 'Period in',
        value: '$from–${from + 4}',
        unit: 'days',
        note: day.tone == Tone.fertile ? 'May be fertile' : 'Estimate',
        tone: day.tone,
      );
    }
    return switch ((day.tone, day.estimate)) {
      (Tone.period, false) => RingCentre(
        top: 'Period',
        value: 'Day ${_day + 1}',
        unit: _shortDate(_day),
        note: 'Logged',
        tone: Tone.period,
      ),
      (Tone.period, true) => RingCentre(
        top: 'Period may',
        value: 'start',
        unit: _shortDate(_day),
        note: 'Estimate',
        tone: Tone.period,
      ),
      _ => RingCentre(
        top: 'Day',
        value: '${_day + 1}',
        unit: 'of your cycle',
        note: day.tone == Tone.fertile
            ? 'May be fertile'
            : day.noted
            ? 'Felt tired'
            : null,
        tone: day.tone ?? (day.noted ? Tone.body : null),
      ),
    };
  }

  void _setLength(int? length) => setState(() {
    _length = length;
    _day = _today;
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = Palette.of(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DesignPage(
              children: [
                PageHeader(
                  above: 'Test screen, made-up data',
                  title: 'Design',
                  trailing: RoundButton(
                    glyph: dark ? Glyphs.good : Glyphs.tired,
                    label: dark ? 'Light mode' : 'Dark mode',
                    color: p.card,
                    onTap: () =>
                        widget.onMode(dark ? ThemeMode.light : ThemeMode.dark),
                  ),
                ),
                _screensCard(),
                _cycleCard(),
                const SampleParts(),
                const CardPair(
                  DesignCard(
                    title: 'Fertile days',
                    glyph: Glyphs.fertile,
                    tone: Tone.fertile,
                    child: BigNumber(
                      '21–27',
                      unit: 'Dec',
                      note: 'Estimate only',
                    ),
                  ),
                  DesignCard(
                    title: 'Last period',
                    glyph: Glyphs.flow,
                    tone: Tone.period,
                    child: BigNumber('5', unit: 'days', note: '11 to 15 Dec'),
                  ),
                ),
                const SectionTitle('Ring lengths'),
                _lengthsCard(),
                const SectionTitle('Petals'),
                _flowCard(),
                _bodyCard(),
                _moodCard(),
                _smallPetalsCard(),
                const SectionTitle('Buttons'),
                _buttonsCard(),
                const SectionTitle('Icons'),
                _iconsCard('Symptoms', Glyphs.symptoms),
                _iconsCard('Moods', Glyphs.moods),
                _iconsCard('Everything else', Glyphs.others),
                const SectionTitle('Colours and type'),
                _coloursCard(p),
                _typeCard(),
                const SectionTitle('Haptics'),
                _hapticsCard(),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingTabBar(
              active: _tab,
              blur: _blur,
              onSelect: (tab) => setState(() => _tab = tab),
              onLog: () {},
            ),
          ),
        ],
      ),
    );
  }

  Widget _screensCard() => DesignCard(
    title: 'Screens',
    child: Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final sample in SampleCase.values)
          PillButton(
            sample.label,
            small: true,
            look: ButtonLook.tinted,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    SampleHome(sample, textScale: _largeText ? 2 : null),
              ),
            ),
          ),
        ChoicePill(
          'Large text',
          selected: _largeText,
          onTap: () => setState(() => _largeText = !_largeText),
        ),
      ],
    ),
  );

  Widget _cycleCard() {
    final days = _days;
    final monday = _day - (_dateOf(_day).weekday - 1);
    return DesignCard(
      title: 'Cycle',
      glyph: Glyphs.flow,
      tone: Tone.period,
      trailing: _day == _today ? 'Day 12' : _shortDate(_day),
      child: Column(
        spacing: Space.s12,
        children: [
          Row(
            children: [
              for (var i = monday; i < monday + 7; i++)
                Expanded(child: _weekDay(days, i)),
            ],
          ),
          CycleRing(
            days: days,
            slots: _length ?? 35,
            selected: _day,
            onSelected: (day) => setState(() => _day = day),
            dateOf: _dateText,
            centre: _centre(days),
          ),
          LiquidButton(
            filled: _logged,
            label: 'Log period',
            filledLabel: 'Period logged',
            onTap: () => setState(() {
              _logged = !_logged;
              _day = _today;
            }),
          ),
        ],
      ),
    );
  }

  Widget _weekDay(List<DayMark> days, int day) {
    final p = Palette.of(context);
    final known = day >= 0 && day < days.length;
    final mark = known ? days[day] : const DayMark.upcoming();
    final number = '${_dateOf(day).day}';
    return Tappable(
      label: known ? '${_dateText(day)}, ${mark.description}' : _dateText(day),
      selected: day == _day,
      onTap: known ? () => setState(() => _day = day) : null,
      focusRadius: Corner.round,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s4,
        children: [
          Text(
            'MTWTFSS'[_dateOf(day).weekday - 1],
            style: TypeScale.label.copyWith(color: p.soft),
          ),
          if (day == _day)
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
              padding: const EdgeInsets.symmetric(horizontal: Space.s8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  number,
                  style: TypeScale.number(20).copyWith(color: p.card),
                ),
              ),
            )
          else
            DayCapsule(mark, width: 36, height: 36, label: number),
        ],
      ),
    );
  }

  Widget _lengthsCard() => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s12,
      children: [
        const Text('Changes the ring at the top.'),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            for (final length in [20, 28, 32, 35, 60, null])
              PillButton(
                length == null ? 'Not known' : '$length days',
                small: true,
                look: length == _length ? ButtonLook.tinted : ButtonLook.plain,
                selected: length == _length,
                onTap: () => _setLength(length),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _flowCard() => DesignCard(
    title: 'Flow',
    glyph: Glyphs.flow,
    tone: Tone.period,
    child: ChoiceGrid(
      columns: 5,
      children: [
        for (final (label, level) in const [
          ('None', 0.0),
          ('Spotting', 0.18),
          ('Light', 0.4),
          ('Medium', 0.68),
          ('Heavy', 1.0),
        ])
          AmountPetal(
            label: label,
            level: level,
            selected: _flow == label,
            onTap: () {
              Haptics.fill1();
              setState(() => _flow = label);
            },
          ),
      ],
    ),
  );

  Widget _bodyCard() => DesignCard(
    title: 'Body',
    glyph: Glyphs.cramps,
    tone: Tone.body,
    trailing: 'Tap again for stronger',
    child: ChoiceGrid(
      columns: 4,
      minWidth: 64,
      children: [
        for (final name in const [
          'Cramps',
          'Headache',
          'Fatigue',
          'Bloating',
          'Tender breasts',
          'Cravings',
          'Acne',
          'Nausea',
        ])
          StrengthPetal(
            label: name,
            glyph: Glyphs.symptoms[name]!,
            strength: _body[name] ?? Strength.off,
            onChanged: (value) => setState(() => _body[name] = value),
          ),
      ],
    ),
  );

  Widget _moodCard() => DesignCard(
    title: 'Mood',
    glyph: Glyphs.good,
    tone: Tone.mood,
    child: ChoiceGrid(
      columns: 5,
      children: [
        for (final name in const [
          'Happy',
          'Calm',
          'Sad',
          'Irritable',
          'Anxious',
        ])
          FaceChoice(
            label: name,
            glyph: Glyphs.moods[name]!,
            selected: _mood == name,
            onTap: () => setState(() => _mood = _mood == name ? null : name),
          ),
      ],
    ),
  );

  Widget _smallPetalsCard() => DesignCard(
    title: 'Small petals',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s16,
      children: [
        const Wrap(
          spacing: Space.s12,
          runSpacing: Space.s12,
          children: [
            DayCapsule(DayMark.period(), label: '11'),
            DayCapsule(DayMark.period(noted: true), label: '12'),
            DayCapsule(DayMark.ordinary(), label: '16'),
            DayCapsule(DayMark.ordinary(noted: true), label: '19'),
            DayCapsule(
              DayMark.fertile(noted: true),
              label: '22',
              selected: true,
            ),
            DayCapsule(DayMark.expectedPeriod(), label: '7'),
          ],
        ),
        ExcludeSemantics(
          child: Row(
            spacing: Space.s4,
            children: [
              for (final day in sampleCycle(29))
                Expanded(
                  child: DayCapsule(
                    day,
                    width: double.infinity,
                    height: 24,
                    radius: 4,
                    outline: 1.5,
                    showIdle: true,
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: Space.s16,
          runSpacing: Space.s8,
          children: [
            for (final (mark, label) in const [
              (DayMark.period(), 'Period'),
              (DayMark.expectedPeriod(), 'Expected'),
              (DayMark.fertile(), 'May be fertile'),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Space.s8,
                children: [
                  DayCapsule(mark, width: 10, height: 18),
                  Flexible(child: Text(label, style: TypeScale.label)),
                ],
              ),
          ],
        ),
        const Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            LoggedTag(label: 'Tired', glyph: Glyphs.tired, tone: Tone.body),
            LoggedTag(label: 'Calm', glyph: Glyphs.calm, tone: Tone.mood),
          ],
        ),
      ],
    ),
  );

  Widget _buttonsCard() => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s12,
      children: [
        PillButton('Main action', glyph: Glyphs.check, onTap: () {}),
        PillButton('Quiet action', look: ButtonLook.tinted, onTap: () {}),
        PillButton('Other action', look: ButtonLook.plain, onTap: () {}),
        const PillButton('Not available', onTap: null),
        Wrap(
          spacing: Space.s12,
          runSpacing: Space.s12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PillButton('Save', small: true, onTap: () {}),
            RoundButton(glyph: Glyphs.close, label: 'Close', onTap: () {}),
            RoundButton(glyph: Glyphs.back, label: 'Back', onTap: () {}),
            RoundButton(
              glyph: Glyphs.drop,
              label: 'Log period on this day',
              size: 52,
              iconSize: 26,
              look: ButtonLook.tinted,
              onTap: () {},
            ),
          ],
        ),
        PillButton(
          _blur ? 'Tab bar: glass' : 'Tab bar: solid',
          look: ButtonLook.plain,
          onTap: () => setState(() => _blur = !_blur),
        ),
      ],
    ),
  );

  Widget _iconsCard(String title, Map<String, Glyph> glyphs) => DesignCard(
    title: title,
    child: ChoiceGrid(
      columns: 3,
      minWidth: 95,
      children: [
        for (final MapEntry(:key, :value) in glyphs.entries)
          Column(
            spacing: Space.s4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Space.s8,
                children: [
                  GlyphIcon(value, size: 34),
                  GlyphIcon(value, size: 20),
                ],
              ),
              Text(
                key,
                textAlign: TextAlign.center,
                style: TypeScale.caption.copyWith(
                  color: Palette.of(context).soft,
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _coloursCard(Palette p) => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s8,
      children: [
        for (final tone in Tone.values)
          Row(
            spacing: Space.s8,
            children: [
              for (final (fill, ink, name) in [
                (p.tone(tone).fill, p.tone(tone).onFill, 'Fill'),
                (p.tone(tone).tint, p.tone(tone).text, 'Tint'),
                (p.card, p.tone(tone).text, tone.name),
              ])
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(Corner.card),
                    ),
                    child: Text(
                      name,
                      style: TypeScale.label.copyWith(color: ink),
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
  );

  Widget _typeCard() => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s8,
      children: [
        Text('Large title', style: TypeScale.largeTitle),
        Text('Section title', style: TypeScale.section),
        Text('Card title', style: TypeScale.cardTitle),
        Text('Card heading', style: TypeScale.heading),
        Text('Body text', style: TypeScale.body),
        Text('Small text', style: TypeScale.small),
        Text('0123456789', style: TypeScale.number(44)),
      ],
    ),
  );

  Widget _hapticsCard() => DesignCard(
    child: Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final (name, play) in const [
          ('tick', Haptics.tick),
          ('edge', Haptics.edge),
          ('press', Haptics.press),
          ('fill1', Haptics.fill1),
          ('fill2', Haptics.fill2),
          ('fill3', Haptics.fill3),
          ('empty', Haptics.empty),
          ('periodLogged', Haptics.periodLogged),
          ('saved', Haptics.saved),
          ('warning', Haptics.warning),
          ('wrongPin', Haptics.wrongPin),
          ('opening', Haptics.opening),
        ])
          PillButton(name, small: true, look: ButtonLook.plain, onTap: play),
      ],
    ),
  );
}
