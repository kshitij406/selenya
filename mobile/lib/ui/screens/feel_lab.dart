// The Feel lab: every movement and every vibration to try on a real phone, with
// sliders. Only in test builds, see Lab.on. All of it is made up, and nothing
// is stored.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/opening.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/haptics.dart';
import '../design/lab.dart';
import '../design/note.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'feel_examples.dart';

class FeelLab extends ConsumerStatefulWidget {
  const FeelLab({super.key});
  @override
  ConsumerState<FeelLab> createState() => _FeelLabState();
}

class _FeelLabState extends ConsumerState<FeelLab> {
  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: Lab.describe()));
    if (mounted) showNote(context, 'Copied');
  }

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Feel lab',
    note: 'Only in test builds. Everything here is made up.',
    children: [
      RowsCard(
        rows: [
          SwitchRow(
            title: 'Slow motion',
            text: 'Everything 5 times slower',
            glyph: Glyphs.calendar,
            on: Lab.slow,
            onChanged: (on) => setState(() => Lab.slow = on),
          ),
          SwitchRow(
            title: 'Show spacing',
            text: 'The 4 pt grid and card padding, on every screen',
            glyph: Glyphs.settings,
            on: Lab.spacing.value,
            onChanged: (on) => setState(() => Lab.spacing.value = on),
          ),
        ],
      ),
      PillButton(
        'Play the opening',
        onTap: ref.read(openingProvider.notifier).replay,
      ),
      Row(
        spacing: Space.s12,
        children: [
          Expanded(
            child: PillButton(
              'Copy my settings',
              small: true,
              look: ButtonLook.plain,
              onTap: () => unawaited(_copy()),
            ),
          ),
          Expanded(
            child: PillButton(
              'Reset',
              small: true,
              look: ButtonLook.plain,
              onTap: () => setState(Lab.reset),
            ),
          ),
        ],
      ),
      const SectionTitle('Interactions'),
      for (final example in feelExamples)
        DesignCard(
          title: '${example.number}. ${example.name}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s12,
            children: [
              Text(
                example.how,
                style: TypeScale.small.copyWith(
                  color: Palette.of(context).soft,
                ),
              ),
              example.build(context),
            ],
          ),
        ),
      const SectionTitle('Springs'),
      for (final spring in Motion.springs)
        DesignCard(
          title: spring.name,
          child: Column(
            children: [
              _Slide(
                'Duration',
                '${spring.ms} ms',
                value: spring.ms.toDouble(),
                least: 50,
                most: 1000,
                onChanged: (value) =>
                    setState(() => spring.ms = (value / 10).round() * 10),
              ),
              _Slide(
                'Bounce',
                spring.bounce.toStringAsFixed(2),
                value: spring.bounce,
                least: 0,
                most: 0.6,
                onChanged: (value) => setState(() => spring.bounce = value),
              ),
            ],
          ),
        ),
      const SectionTitle('Feelings'),
      for (final effect in HapticEffect.all) _feeling(effect),
    ],
  );

  Widget _feeling(HapticEffect effect) {
    final (strength, sharpness) = Haptics.tuning[effect.name] ?? (1.0, 1.0);
    void tune(double strength, double sharpness) =>
        setState(() => Haptics.tuning[effect.name] = (strength, sharpness));
    return DesignCard(
      title: effect.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (effect.system != null)
            const Text('Uses the phone’s own effect where it has one.'),
          _Slide(
            'Strength',
            '${(strength * 100).round()}%',
            value: strength,
            least: 0,
            most: 2,
            onChanged: (value) => tune(value, sharpness),
          ),
          _Slide(
            'Sharpness',
            '${(sharpness * 100).round()}%',
            value: sharpness,
            least: 0,
            most: 2,
            onChanged: (value) => tune(strength, value),
          ),
          const SizedBox(height: Space.s8),
          PillButton(
            'Play',
            small: true,
            look: ButtonLook.plain,
            onTap: () => Haptics.play(effect),
          ),
        ],
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide(
    this.name,
    this.shown, {
    required this.value,
    required this.least,
    required this.most,
    required this.onChanged,
  });
  final String name;
  final String shown;
  final double value;
  final double least;
  final double most;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(name, style: TypeScale.small),
          Text(shown, style: TypeScale.smallStrong),
        ],
      ),
      Slider(
        value: value.clamp(least, most),
        min: least,
        max: most,
        padding: const EdgeInsets.symmetric(vertical: Space.s12),
        semanticFormatterCallback: (_) => '$name $shown',
        onChanged: onChanged,
      ),
    ],
  );
}
