// The parts of the settings and detail pages with made-up data, for the
// gallery.
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'card.dart';
import 'day_strip.dart';
import 'fields.dart';
import 'glyphs.dart';
import 'history_row.dart';
import 'line_chart.dart';
import 'petal.dart';
import 'petal_chart.dart';
import 'rows.dart';
import 'segments.dart';
import 'tokens.dart';
import 'week_ring.dart';

class SampleParts extends StatefulWidget {
  const SampleParts({super.key});
  @override
  State<SampleParts> createState() => _SamplePartsState();
}

class _SamplePartsState extends State<SampleParts> {
  static const _lengths = [29, 30, 27, 31, 28, 29];
  static const _months = ['Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov'];
  int _count = 6;
  int? _petal;
  bool _pin = true;
  bool _done = false;
  String _goal = 'My cycle';
  String _date = '2026-12-11';
  final _name = TextEditingController(text: 'Combined pill');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.gap,
    children: [
      Segments(
        label: 'How many cycles',
        values: const {6: '6 cycles', 12: '12 cycles'},
        selected: _count,
        onSelect: (value) => setState(() => _count = value),
      ),
      DesignCard(
        title: 'Petal chart',
        child: Column(
          spacing: Space.s12,
          children: [
            PetalChart(
              tone: Tone.period,
              band: const (27, 31),
              selected: _petal,
              onSelect: (value) => setState(() => _petal = value),
              petals: [
                for (final (index, days) in _lengths.indexed)
                  ChartPetal(
                    value: days,
                    label: _months[index],
                    description: '${_months[index]}, $days days',
                  ),
              ],
            ),
            const BandLegend('From 27 to 31 days'),
          ],
        ),
      ),
      DesignCard(
        title: 'Choices',
        child: Row(
          spacing: Space.s8,
          children: [
            for (final (label, glyph) in const [
              ('My cycle', Glyphs.flow),
              ('Pregnancy', Glyphs.bump),
            ])
              Expanded(
                child: GlyphChoice(
                  label,
                  glyph: glyph,
                  selected: label == _goal,
                  onTap: () => setState(() => _goal = label),
                ),
              ),
          ],
        ),
      ),
      DarkCard(
        title: 'Private to you',
        text: 'PIN on',
        glyph: Glyphs.lock,
        onTap: () {},
      ),
      RowsCard(
        rows: [
          SwitchRow(
            title: 'PIN',
            text: 'Asked every time you open Selenya',
            glyph: Glyphs.lock,
            on: _pin,
            onChanged: (value) => setState(() => _pin = value),
          ),
          const SwitchRow(
            title: 'Fingerprint',
            text: 'Not available on this phone',
            glyph: Glyphs.good,
            on: false,
            onChanged: null,
          ),
          const PetalRow(
            title: 'Assistant',
            text: 'Only what you choose to share',
            filled: true,
            state: 'On',
            tone: Tone.period,
          ),
          const PetalRow(title: 'Partner sharing', filled: false, state: 'Off'),
          PetalRow(
            title: 'Book your first scan',
            filled: _done,
            toggles: true,
            onTap: () => setState(() => _done = !_done),
          ),
          const TextRow(title: 'Your body', text: 'You may feel tired.'),
        ],
      ),
      const DesignCard(
        title: 'Weeks',
        child: WeekRing(
          weeks: 12,
          centre: WeekRingCentre(
            value: '12',
            unit: 'weeks, 2 days',
            note: 'Due 4 July',
          ),
        ),
      ),
      RowsCard(
        title: 'Form',
        rows: [
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
            child: LabelField(
              label: 'Name',
              controller: _name,
              help: 'As it is written on the packet.',
            ),
          ),
          DateRow(
            title: 'Started',
            value: _date,
            today: '2026-12-22',
            first: '2020-01-01',
            last: '2026-12-22',
            onChanged: (value) => setState(() => _date = value),
          ),
          LinkRow('Read source', text: 'nhs.uk', onTap: () {}),
        ],
      ),
      PillButton(
        'Share as PDF',
        glyph: Glyphs.report,
        look: ButtonLook.dark,
        onTap: () {},
      ),
      const DesignCard(
        title: 'Temperature',
        trailing: '36.25°',
        child: LineChart([
          36.3,
          36.2,
          36.4,
          36.3,
          36.2,
          36.4,
          36.25,
        ], description: 'Seven readings from 36.2 to 36.4 degrees'),
      ),
      DesignCard(
        title: 'Days logged',
        trailing: '11 of 14',
        child: DayStrip([for (var i = 0; i < 14; i++) i % 5 != 3]),
      ),
      DesignCard(
        title: 'History',
        child: HistoryRow(
          name: '12 June',
          length: '29 days',
          slots: 29,
          days: [
            for (var i = 0; i < 29; i++)
              i < 5 ? const DayMark.period() : const DayMark.ordinary(),
          ],
        ),
      ),
      const DesignCard(
        title: 'Steps',
        child: Column(
          spacing: Space.s12,
          children: [
            StepPetals(step: 3, of: 5),
            StepPetals(step: 7, of: 20),
            CodePetals(filled: 2, of: 4),
          ],
        ),
      ),
    ],
  );
}
