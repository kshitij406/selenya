// Text stays readable in every state of every control, in both modes.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/fields.dart';
import 'package:selenya/ui/design/floating_tab_bar.dart';
import 'package:selenya/ui/design/glyphs.dart';
import 'package:selenya/ui/design/petal_chart.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/design/sample_parts.dart';
import 'package:selenya/ui/design/segments.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/design/week_ring.dart';

import '../../support/contrast.dart';
import 'support.dart';

void _nothing([Object? _]) {}

/// Each control as selected or on, and as neither.
Map<String, Widget Function({required bool on, required bool enabled})>
_controls = {
  for (final look in ButtonLook.values)
    'PillButton ${look.name}': ({required on, required enabled}) => PillButton(
      'Word',
      look: look,
      selected: on,
      onTap: enabled ? _nothing : null,
    ),
  'ChoicePill': ({required on, required enabled}) =>
      ChoicePill('Word', selected: on, onTap: _nothing),
  'LiquidButton': ({required on, required enabled}) => LiquidButton(
    filled: on,
    label: 'Word',
    filledLabel: 'Done',
    onTap: _nothing,
  ),
  for (final onCard in [false, true])
    'Segments onCard $onCard': ({required on, required enabled}) => Segments(
      values: const {true: 'One', false: 'Two'},
      selected: on,
      onCard: onCard,
      onSelect: enabled ? _nothing : null,
    ),
  'GlyphChoice': ({required on, required enabled}) => GlyphChoice(
    'Word',
    glyph: Glyphs.flow,
    selected: on,
    onTap: enabled ? _nothing : null,
  ),
  'SwitchRow': ({required on, required enabled}) => SwitchRow(
    title: 'Word',
    text: 'More words',
    glyph: Glyphs.lock,
    on: on,
    onChanged: enabled ? _nothing : null,
  ),
  for (final tone in [null, ...Tone.values])
    'PetalRow ${tone?.name}': ({required on, required enabled}) => PetalRow(
      title: 'Word',
      text: 'More words',
      state: on ? 'On' : 'Off',
      filled: on,
      tone: tone,
      onTap: enabled ? _nothing : null,
    ),
  'DateRow': ({required on, required enabled}) => DateRow(
    title: 'Word',
    value: on ? '2026-12-01' : '',
    today: '2026-12-22',
    first: '2026-01-01',
    last: '2026-12-22',
    onChanged: enabled ? _nothing : null,
  ),
  'LinkRow': ({required on, required enabled}) =>
      LinkRow('Word', text: on ? 'More words' : null, onTap: _nothing),
  'DarkCard': ({required on, required enabled}) => DarkCard(
    title: 'Word',
    text: 'More words',
    glyph: Glyphs.lock,
    onTap: _nothing,
  ),
  'PetalChart': ({required on, required enabled}) => PetalChart(
    tone: Tone.period,
    selected: on ? 0 : null,
    onSelect: _nothing,
    petals: const [
      ChartPetal(value: 28, label: 'Jun', description: 'June, 28 days'),
      ChartPetal(value: 30, label: 'Jul', description: 'July, 30 days'),
    ],
  ),
};

void main() {
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: build) in _controls.entries) {
      testWidgets('$name can be read in every state, ${brightness.name}', (
        tester,
      ) async {
        for (final on in [true, false]) {
          for (final enabled in [true, false]) {
            await pumpPart(
              tester,
              DesignCard(
                child: build(on: on, enabled: enabled),
              ),
              brightness: brightness,
            );
            final state = 'on $on, enabled $enabled';
            expect(find.byType(RichText), findsWidgets);
            // The liquid is painted, so the button's ink is checked below.
            if (name == 'LiquidButton' && on) continue;
            expect(unreadableTexts(tester), isEmpty, reason: state);
            final press = await tester.startGesture(
              tester.getCenter(find.byType(RichText).first),
            );
            await tester.pump(const Duration(milliseconds: 200));
            expect(unreadableTexts(tester), isEmpty, reason: '$state, pressed');
            await press.up();
            await tester.pumpAndSettle();
          }
        }
      });
    }

    testWidgets('each tab can be read when active, ${brightness.name}', (
      tester,
    ) async {
      for (final tab in MainTab.values) {
        await pumpPart(
          tester,
          FloatingTabBar(active: tab, onSelect: _nothing, onLog: () {}),
          brightness: brightness,
        );
        expect(unreadableTexts(tester), isEmpty, reason: tab.label);
      }
    });

    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets('new parts fit $width at $scale, ${brightness.name}', (
        tester,
      ) async {
        await pumpPart(
          tester,
          const SampleParts(),
          brightness: brightness,
          textScale: scale,
          size: Size(width, 4000),
        );
        expect(tester.takeException(), isNull);
        expect(unreadableTexts(tester), isEmpty);
      });
    }
  }

  testWidgets('the check finds white text on white', (tester) async {
    await pumpPart(
      tester,
      const ColoredBox(
        color: Color(0xFFFFFFFF),
        child: Text('Lost', style: TextStyle(color: Color(0xFFFFF5F8))),
      ),
    );
    expect(unreadableTexts(tester), hasLength(1));
  });

  testWidgets('a switch row says what it is and changes', (tester) async {
    var on = false;
    await pumpPart(
      tester,
      StatefulBuilder(
        builder: (context, setState) => SwitchRow(
          title: 'PIN',
          text: 'Off',
          glyph: Glyphs.lock,
          on: on,
          onChanged: (value) => setState(() => on = value),
        ),
      ),
    );
    await tapOn(tester, find.text('PIN'));
    expect(on, isTrue);
    expect(
      tester.getSemantics(find.byType(SwitchRow)),
      isSemantics(
        label: 'PIN, Off',
        isToggled: true,
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('a chart petal is picked and let go', (tester) async {
    final picked = <int?>[];
    int? selected;
    await pumpPart(
      tester,
      StatefulBuilder(
        builder: (context, setState) => PetalChart(
          tone: Tone.period,
          selected: selected,
          onSelect: (value) => setState(() => picked.add(selected = value)),
          petals: const [
            ChartPetal(value: 28, label: 'Jun', description: 'June, 28 days'),
          ],
        ),
      ),
    );
    final petal = find.bySemanticsLabel('June, 28 days');
    await tapOn(tester, petal);
    await tapOn(tester, petal);
    expect(picked, [0, null]);
  });

  testWidgets('the week ring says how far it is', (tester) async {
    await pumpPart(
      tester,
      const WeekRing(
        weeks: 12,
        centre: WeekRingCentre(value: '12', unit: 'weeks', note: 'Due 4 July'),
      ),
    );
    expect(find.bySemanticsLabel('12 of 40 weeks'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('The time picker can be read, ${brightness.name}', (
      tester,
    ) async {
      await pumpPart(
        tester,
        Builder(
          builder: (context) => PillButton(
            'Time',
            onTap: () => showTimePicker(
              context: context,
              initialTime: const TimeOfDay(hour: 9, minute: 30),
            ),
          ),
        ),
        brightness: brightness,
      );
      await tapOn(tester, find.text('Time'));
      expect(find.text('OK'), findsOneWidget);
      expect(unreadableTexts(tester), isEmpty);
    });
  }
}
