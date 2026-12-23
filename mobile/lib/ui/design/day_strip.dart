import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'tokens.dart';

/// Days side by side, the oldest first: solid where something was logged. Give
/// the count in words beside it, because a screen reader skips the petals.
class DayStrip extends StatelessWidget {
  const DayStrip(this.days, {super.key, this.tone, this.perRow = 14});
  final List<bool> days;

  /// Null draws the petals in the text colour.
  final Tone? tone;
  final int perRow;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final fill = tone == null ? p.ink : p.tone(tone!).fill;
    final narrow = perRow > 20;
    return ExcludeSemantics(
      child: Column(
        spacing: narrow ? Space.s4 : Space.s8,
        children: [
          for (var start = 0; start < days.length; start += perRow)
            Row(
              children: [
                for (var i = start; i < start + perRow; i++)
                  Expanded(
                    child: i >= days.length
                        ? const SizedBox()
                        : Container(
                            height: narrow ? 14 : 34,
                            margin: EdgeInsets.symmetric(
                              horizontal: narrow ? 1.5 : 3,
                            ),
                            decoration: BoxDecoration(
                              color: days[i] ? fill : p.idle,
                              borderRadius: BorderRadius.circular(Corner.round),
                            ),
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// How far along a short path is. The current step is a little taller.
class StepPetals extends StatelessWidget {
  const StepPetals({super.key, required this.step, required this.of});

  /// Counts from 1.
  final int step;
  final int of;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    // Many steps get thinner petals, so they fit beside a button.
    final width = of > 14
        ? 5.0
        : of > 8
        ? 8.0
        : 13.0;
    return Semantics(
      label: 'Step $step of $of',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: of > Space.s8 ? Space.s4 : Space.s8,
          children: [
            for (var i = 1; i <= of; i++)
              AnimatedContainer(
                duration: Motion.time(context, Motion.standard),
                curve: Motion.easeOut,
                width: width,
                height: i == step ? 34 : 26,
                decoration: BoxDecoration(
                  color: i <= step ? p.period.fill : p.idle,
                  borderRadius: BorderRadius.circular(width / 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How many digits of a code were typed. The digits themselves never show.
class CodePetals extends StatelessWidget {
  const CodePetals({super.key, required this.filled, required this.of});
  final int filled;
  final int of;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      label: '$filled of $of digits entered',
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s12,
        children: [
          for (var i = 0; i < of; i++)
            Bounce(
              on: i < filled,
              child: AnimatedContainer(
                duration: Motion.time(context, Motion.quick),
                width: 20,
                height: 46,
                decoration: BoxDecoration(
                  color: i < filled ? p.ink : p.ink.withValues(alpha: 0),
                  border: Border.all(
                    color: i < filled ? p.ink : p.idle,
                    width: 2.5,
                  ),
                  borderRadius: BorderRadius.circular(Corner.round),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
