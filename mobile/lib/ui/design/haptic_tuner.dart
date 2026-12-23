// Every effect with sliders, to find the right values on a real phone. Only in
// test builds: see hapticTunerOn.
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'card.dart';
import 'haptics.dart';
import 'rows.dart';
import 'tokens.dart';

class HapticTuner extends StatefulWidget {
  const HapticTuner({super.key});
  @override
  State<HapticTuner> createState() => _HapticTunerState();
}

class _HapticTunerState extends State<HapticTuner> {
  /// Factors on each effect's own values: 1 is what the app plays now.
  final _intensity = <String, double>{};
  final _sharpness = <String, double>{};

  HapticEffect _tuned(HapticEffect effect) => effect.tuned(
    intensity: _intensity[effect.name] ?? 1,
    sharpness: _sharpness[effect.name] ?? 1,
  );

  /// The values as they would be written down: "0.40, 0.50 at 90 ms".
  String _values(HapticEffect effect) {
    final tuned = _tuned(effect);
    String two(double value) => value.toStringAsFixed(2);
    return [
      for (final touch in tuned.touches)
        '${two(touch.intensity)}, ${two(touch.sharpness)}'
            '${touch.at > 0 ? ' at ${touch.at} ms' : ''}'
            '${touch.length > 0 ? ' for ${touch.length} ms' : ''}',
      'Android: ${[for (final beat in tuned.beats) '${beat.primitive} ${two(beat.scale)}'].join(', ')}',
    ].join('\n');
  }

  Widget _slider(String name, String what, Map<String, double> values) => Row(
    children: [
      SizedBox(width: 88, child: Text(what, style: TypeScale.small)),
      Expanded(
        child: Slider(
          value: values[name] ?? 1,
          max: 2,
          divisions: 40,
          semanticFormatterCallback: (value) =>
              '$what ${(value * 100).round()}%',
          onChanged: (value) => setState(() => values[name] = value),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Try every effect',
    note: 'The numbers are intensity and sharpness. Write down the ones you like.',
    children: [
      for (final effect in HapticEffect.all)
        DesignCard(
          title: effect.name,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s8,
            children: [
              Text(
                _values(effect),
                style: TypeScale.small.copyWith(
                  color: Palette.of(context).soft,
                ),
              ),
              if (effect.system != null)
                const Text('Uses the phone’s own effect where it has one.'),
              _slider(effect.name, 'Intensity', _intensity),
              _slider(effect.name, 'Sharpness', _sharpness),
              PillButton(
                'Play',
                small: true,
                look: ButtonLook.plain,
                onTap: () => Haptics.play(_tuned(effect)),
              ),
            ],
          ),
        ),
    ],
  );
}
