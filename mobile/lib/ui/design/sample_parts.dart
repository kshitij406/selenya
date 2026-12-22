// The parts of the settings and detail pages with made-up data, for the
// gallery.
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'glyphs.dart';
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
          spacing: 12,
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
          spacing: 8,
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
    ],
  );
}
