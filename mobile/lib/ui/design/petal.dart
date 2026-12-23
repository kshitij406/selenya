// The petal: a rounded capsule for one day or one amount. Solid is logged,
// ribbed or outlined is an estimate.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'haptics.dart';
import 'motion.dart';
import 'tappable.dart';
import 'tokens.dart';

/// What is known about one day. The constructors keep facts and estimates
/// apart: only a logged period has a level, and fertile days are always an
/// estimate.
@immutable
class DayMark {
  /// A logged period day. [level] is how much flow, from 0 to 1.
  const DayMark.period({this.level = 1, this.noted = false})
    : tone = Tone.period,
      estimate = false,
      state = 'period logged';
  const DayMark.expectedPeriod({this.noted = false})
    : tone = Tone.period,
      estimate = true,
      level = 0,
      state = 'period may start, estimate';
  const DayMark.fertile({this.noted = false})
    : tone = Tone.fertile,
      estimate = true,
      level = 0,
      state = 'may be fertile, estimate';

  /// A day that has passed with no period logged.
  const DayMark.ordinary({this.noted = false})
    : tone = null,
      estimate = false,
      level = 0,
      state = 'no period logged';

  /// A day to come without an estimate. It says nothing about the day.
  const DayMark.upcoming()
    : tone = null,
      estimate = true,
      level = 0,
      noted = false,
      state = 'no estimate';

  final Tone? tone;
  final bool estimate;
  final double level;

  /// A symptom is logged. Shown as a small dot.
  final bool noted;

  /// The state in words, for a screen reader.
  final String state;

  String get description => noted ? '$state, symptoms logged' : state;

  @override
  bool operator ==(Object other) =>
      other is DayMark &&
      other.tone == tone &&
      other.estimate == estimate &&
      other.level == level &&
      other.noted == noted;
  @override
  int get hashCode => Object.hash(tone, estimate, level, noted);
}

/// Paints one petal of the ring, standing up in [rect] with its inner end down.
void paintRingPetal(Canvas canvas, Rect rect, DayMark day, Palette p) {
  final width = rect.width;
  final unit = width / 17;
  void capsule(Rect r, Color color) => canvas.drawRRect(
    RRect.fromRectAndRadius(r, Radius.circular(r.width / 2)),
    Paint()..color = color,
  );

  final tone = day.tone;
  final strength = switch ((tone, day.estimate)) {
    (Tone.period, true) => 0.58,
    (_, true) => 0.62,
    (Tone.period, false) => 0.24,
    _ => 1.0,
  };
  final color = tone == null ? p.idle : p.tone(tone).fill;
  capsule(rect, Color.lerp(p.card, color, strength)!);

  if (day.estimate) {
    void rib(double x, double ribWidth, Color color) => capsule(
      Rect.fromLTWH(
        rect.center.dx + x * unit,
        rect.top + 6 * unit,
        ribWidth * unit,
        rect.height - 12 * unit,
      ),
      color,
    );
    rib(-5.5, 3, const Color(0x80FFFFFF));
    rib(-0.5, 2.5, const Color(0x212A0010));
    rib(4, 2.5, const Color(0x57FFFFFF));
  } else if (day.level > 0) {
    // Never shorter than wide, so a little flow is still a round petal.
    final height = (rect.height * day.level).clamp(width, rect.height);
    capsule(
      Rect.fromLTRB(rect.left, rect.bottom - height, rect.right, rect.bottom),
      color,
    );
  }
  if (day.noted) {
    canvas.drawCircle(
      Offset(rect.center.dx, rect.bottom - 10 * unit),
      4 * unit,
      Paint()
        ..color = tone == Tone.period && !day.estimate
            ? p.period.onFill
            : p.body.fill,
    );
  }
}

/// A day at a small size: calendar, week strip, history and legends. An
/// estimate is a tinted capsule with a coloured outline.
class DayCapsule extends StatelessWidget {
  const DayCapsule(
    this.day, {
    super.key,
    this.width = 40,
    this.height = 58,
    this.radius,
    this.outline = 2,
    this.selected = false,
    this.showIdle = false,
    this.label,
  });
  final DayMark day;
  final double width;
  final double height;
  final double? radius;
  final double outline;
  final bool selected;

  /// Gives days without a meaning a shape too, as in a history row.
  final bool showIdle;

  /// Usually the day of the month.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tone = day.tone == null ? null : p.tone(day.tone!);
    final solid = tone != null && !day.estimate;
    final ink = solid ? tone.onFill : p.ink;
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius ?? width / 2),
        color: solid
            ? tone.fill
            : tone?.tint ??
                  (!showIdle
                      ? null
                      : day.estimate
                      ? p.inset
                      : p.idle),
        border: tone == null || solid
            ? null
            : Border.all(color: tone.fill, width: outline),
      ),
      // A stroke, as a day without a fill would show a shadow through.
      foregroundDecoration: selected
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(radius ?? width / 2),
              border: Border.all(
                color: p.ink,
                width: 3,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            )
          : null,
      child: label == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                // Keeps large digits off the edge.
                padding: const EdgeInsets.symmetric(horizontal: Space.s4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: Space.s4,
                  children: [
                    Text(
                      label!,
                      // The petal cannot grow, so all days stop at one size.
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.3),
                      style: TypeScale.number(20).copyWith(color: ink),
                    ),
                    if (height > width)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: !day.noted
                              ? null
                              : solid
                              ? tone.onFill
                              : p.body.fill,
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// A petal that fills from the bottom up to [level], from 0 to 1.
class FillPetal extends StatelessWidget {
  const FillPetal({
    super.key,
    required this.level,
    required this.tone,
    this.width = 64,
    this.height = 100,
    this.selected = false,
    this.tinted,
    this.glyph,
    this.dot = false,
    this.glyphSize = 34,
  });
  final double level;
  final Tone tone;
  final double width;
  final double height;
  final bool selected;

  /// Whether the empty part has the tone's tint. Defaults to having a level.
  final bool? tinted;
  final Glyph? glyph;
  final double glyphSize;

  /// A small solid dot at the bottom: logged, but not how much.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final colors = p.tone(tone);
    final onTint = tinted ?? level > 0;
    return Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        shadows: selected
            ? [
                BoxShadow(color: p.ink, spreadRadius: 5.5),
                BoxShadow(color: p.card, spreadRadius: 3),
              ]
            : null,
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: StadiumBorder()),
        child: ColoredBox(
          color: onTint ? colors.tint : p.inset,
          child: TweenAnimationBuilder(
            tween: Tween(end: level),
            duration: Motion.time(context, Motion.standard),
            curve: Motion.quick.curve,
            builder: (_, value, icon) => Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: height * value.clamp(0, 1),
                  child: ColoredBox(color: colors.fill),
                ),
                if (dot)
                  Positioned(
                    bottom: 12,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.text,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ?icon,
              ],
            ),
            child: glyph == null
                ? null
                : CrossFade(
                    id: '$onTint',
                    child: GlyphIcon(
                      glyph!,
                      size: glyphSize,
                      outline: !onTint,
                      color: level > 0.5
                          ? colors.onFill
                          : onTint
                          ? colors.text
                          : p.ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// How strong a symptom is. Each tap goes one up, and past the last to off.
enum Strength {
  off('', 0),

  /// Logged without a strength, as many older entries are. Never guess one.
  unrated('Logged', 0),
  mild('Mild', 0.24),
  medium('Medium', 0.74),
  strong('Strong', 1);

  const Strength(this.word, this.level);
  final String word;
  final double level;

  Strength get next => switch (this) {
    off || unrated => mild,
    mild => medium,
    medium => strong,
    strong => off,
  };
}

/// A body symptom that goes up one strength per tap.
class StrengthPetal extends StatelessWidget {
  const StrengthPetal({
    super.key,
    required this.label,
    required this.glyph,
    required this.strength,
    required this.onChanged,
  });
  final String label;
  final Glyph glyph;
  final Strength strength;
  final ValueChanged<Strength> onChanged;

  @override
  Widget build(BuildContext context) => Tappable(
    label: label,
    value: strength == Strength.off ? 'Not logged' : strength.word,
    onTap: () {
      final next = strength.next;
      Haptics.chip(context, on: next != Strength.off);
      onChanged(next);
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => FillPetal(
            // On a small phone the petals still stand apart.
            width: math.min(64, constraints.maxWidth - Space.s8),
            level: strength.level,
            tone: Tone.body,
            glyph: glyph,
            tinted: strength != Strength.off,
            dot: strength == Strength.unrated,
          ),
        ),
        const SizedBox(height: Space.s8),
        // Two words go on two lines, so they need not shrink.
        _Fit(
          Text(
            label.replaceFirst(' ', '\n'),
            textAlign: TextAlign.center,
            style: TypeScale.label,
          ),
        ),
        // Keeps its line when empty, so the grid does not jump.
        _Fit(
          Text(
            strength.word,
            style: TypeScale.label.copyWith(
              color: Palette.of(context).body.text,
            ),
          ),
        ),
      ],
    ),
  );
}

/// One of several amounts, such as flow. The chosen one has a ring round it.
class AmountPetal extends StatelessWidget {
  const AmountPetal({
    super.key,
    required this.label,
    required this.level,
    required this.selected,
    required this.onTap,
    this.tone = Tone.period,
    this.glyph,
  });
  final String label;

  /// An icon for a choice that is not an amount. Give it a [level] of 0.
  final Glyph? glyph;
  final double level;
  final bool selected;
  final VoidCallback onTap;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Tappable(
    label: label,
    selected: selected,
    hint: selected ? 'Tap again to clear' : null,
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.s4),
          child: FillPetal(
            level: level,
            tone: tone,
            width: 38,
            height: 92,
            selected: selected,
            tinted: true,
            glyph: glyph,
            glyphSize: 26,
          ),
        ),
        const SizedBox(height: 2),
        _ChoiceLabel(label, selected: selected),
      ],
    ),
  );
}

/// A mood face. The chosen one is filled with the mood colour.
class FaceChoice extends StatelessWidget {
  const FaceChoice({
    super.key,
    required this.label,
    required this.glyph,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Glyph glyph;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Tappable(
      label: label,
      selected: selected,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s4,
        children: [
          Bounce(
            on: selected,
            child: CrossFade(
              id: '$selected',
              child: GlyphIcon(
                glyph,
                size: 50,
                outline: !selected,
                color: selected ? p.mood.fill : p.ink,
                cutColor: selected ? p.mood.onFill : null,
              ),
            ),
          ),
          _ChoiceLabel(label, selected: selected),
        ],
      ),
    );
  }
}

class _ChoiceLabel extends StatelessWidget {
  const _ChoiceLabel(this.text, {required this.selected});
  final String text;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return _Fit(
      Text(
        text,
        style: TypeScale.label.copyWith(
          fontWeight: selected ? FontWeight.w700 : null,
          color: selected ? p.ink : p.soft,
        ),
      ),
    );
  }
}

/// Lets a word shrink a little instead of breaking in a narrow column.
class _Fit extends StatelessWidget {
  const _Fit(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.s4),
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );
}

/// Equal columns, at most [columns], and fewer when the text is large.
class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({
    super.key,
    required this.columns,
    required this.children,
    this.minWidth = 50,
  });
  final int columns;

  /// The narrowest column at normal text size.
  final double minWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrowest = MediaQuery.textScalerOf(context).scale(minWidth);
      final count = (constraints.maxWidth / narrowest).floor().clamp(
        1,
        columns,
      );
      final width = constraints.maxWidth / count;
      return Wrap(
        runSpacing: Space.s12,
        children: [
          for (final child in children)
            SizedBox(
              // Rounding must not push the last column to a new row.
              width: width - 0.01,
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: child,
              ),
            ),
        ],
      );
    },
  );
}
