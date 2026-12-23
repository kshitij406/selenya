// The parts every page of setup is made of.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/buttons.dart';
import '../../design/card.dart';
import '../../design/fit_words.dart';
import '../../design/glyphs.dart';
import '../../design/haptics.dart';
import '../../design/rows.dart';
import '../../design/tappable.dart';
import '../../design/tokens.dart';
import '../onboarding_model.dart';

/// What the screen gives to the page on show.
class SetupContext {
  const SetupContext({
    required this.draft,
    required this.today,
    required this.edit,
    required this.next,
  });
  final ObDraft draft;
  final String today;
  int get year => int.parse(today.substring(0, 4));

  /// Changes an answer and draws the page again.
  final void Function(VoidCallback change) edit;
  final VoidCallback next;
}

/// One thin bar of a fixed length. It fills smoothly.
class SetupBar extends StatelessWidget {
  const SetupBar(this.done, {super.key});

  /// From 0 to 1.
  final double done;

  static const width = 120.0;
  static const height = 4.0;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      label: 'Setup, ${(done * 100).round()} percent done',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corner.round),
        child: SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            color: p.idle,
            child: TweenAnimationBuilder(
              tween: Tween(end: done),
              duration: Motion.time(context, Motion.standard),
              curve: Motion.standard.curve,
              builder: (context, done, _) => Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: done.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.period.fill,
                      borderRadius: BorderRadius.circular(Corner.round),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The question, the answers and, below them, the main button with the answer
/// for "I don't know" under it. The back button and the bar stand still above
/// every page, so the screen draws them.
class SetupFrame extends StatelessWidget {
  const SetupFrame({
    super.key,
    required this.title,
    required this.children,
    required this.action,
    required this.onAction,
    this.note,
    this.above,
    this.onSkip,
    this.skip = 'Skip',
    this.error,
    this.notice,
    this.first = false,
  });
  final String title;

  /// Why it is asked, in one short sentence.
  final String? note;

  /// Stands before the title, such as the mark. It may be as high as what the
  /// rest of the page leaves without scrolling, and [spare] more: that pushes
  /// down only the last row, the link to the policy.
  final Widget? above;
  static const spare = Space.s32;
  final List<Widget> children;
  final String action;
  final VoidCallback? onAction;

  /// Null when the question has to be answered.
  final VoidCallback? onSkip;
  final String skip;
  final String? error;

  /// What the answer means, in view above the button. Large text would cover
  /// the answers there, so then it stands below them.
  final String? notice;

  /// The first page has nothing above it.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final below = error == null && TypeScale.isLarge(context);
    final words = switch (error ?? notice) {
      null => null,
      final words => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(bottom: Space.s4),
          child: Text(
            words,
            textAlign: TextAlign.center,
            style: TypeScale.small.copyWith(
              color: error == null ? p.soft : p.period.text,
            ),
          ),
        ),
      ),
    };
    final body = [
      PageHeader(title: title, note: note, wraps: true),
      const SizedBox(height: Space.s4),
      ...children,
      if (below) ?words,
    ];
    return DesignPage(
      header: first ? null : const SizedBox(height: Space.smallButton),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (!below) ?words,
          PillButton(action, onTap: onAction),
          if (onSkip != null)
            Tappable(
              onTap: onSkip,
              focusRadius: Corner.round,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s8),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    skip,
                    textAlign: TextAlign.center,
                    style: TypeScale.heading,
                  ),
                ),
              ),
            ),
        ],
      ),
      children: [
        if (above case final above?)
          _TakesRest(
            height:
                MediaQuery.sizeOf(context).height -
                MediaQuery.paddingOf(context).vertical -
                // Above the page, and the button with the soft edge over it.
                Space.s16 -
                Space.button -
                Space.s32,
            children: [
              above,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.gap,
                children: body,
              ),
            ],
          )
        else
          ...body,
      ],
    );
  }
}

/// Two parts, one below the other. The second is as high as it needs, and the
/// first gets what then is left of [height].
class _TakesRest extends MultiChildRenderObjectWidget {
  const _TakesRest({required this.height, required super.children});
  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTakesRest(height);

  @override
  void updateRenderObject(BuildContext context, _RenderTakesRest render) =>
      render.height = height;
}

class _RestData extends ContainerBoxParentData<RenderBox> {}

class _RenderTakesRest extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RestData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RestData> {
  _RenderTakesRest(this._height);
  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RestData) child.parentData = _RestData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final top = firstChild!, rest = lastChild!;
    rest.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final left = _height - rest.size.height - Space.gap;
    top.layout(
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: math.max(0, left) + SetupFrame.spare,
      ),
      parentUsesSize: true,
    );
    final below = top.size.height + Space.gap;
    (rest.parentData! as _RestData).offset = Offset(0, below);
    size = Size(width, below + rest.size.height);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// One answer out of a list. Only the chosen one explains itself.
class Choices extends StatelessWidget {
  const Choices(
    this.options, {
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final List<ObOption> options;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => RowsCard(
    rows: [
      for (final option in options)
        CheckRow(
          title: option.label,
          text: option.id == selected ? option.detail : null,
          selected: option.id == selected,
          onTap: () => onSelect(option.id),
        ),
    ],
  );
}

/// A main choice: a large tile with its icon in the middle. The chosen one is
/// lifted, and the others step back.
class GoalTile extends StatelessWidget {
  const GoalTile(
    this.label, {
    super.key,
    required this.glyph,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });
  final String label;
  final Glyph glyph;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final time = Motion.time(context, Motion.quick);
    final curve = Motion.quick.curve;
    final ink = selected ? p.card : p.ink;
    return Tappable(
      onTap: () {
        if (!selected) Haptics.tick(context);
        onTap();
      },
      selected: selected,
      child: AnimatedScale(
        scale: selected ? 1.02 : 1,
        duration: time,
        curve: curve,
        child: AnimatedContainer(
          duration: time,
          curve: curve,
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 152),
          padding: Space.cardPadding,
          decoration: BoxDecoration(
            color: selected ? p.ink : p.card,
            borderRadius: BorderRadius.circular(Corner.card),
            boxShadow: [
              BoxShadow(
                color: p.shadow.withValues(alpha: selected ? p.shadow.a : 0),
                blurRadius: selected ? 24 : 0,
                offset: Offset(0, selected ? 8 : 0),
              ),
            ],
          ),
          child: AnimatedOpacity(
            opacity: dimmed ? 0.7 : 1,
            duration: time,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: Space.s12,
              children: [
                GlyphIcon(glyph, size: 44, color: ink),
                if (TypeScale.isLarge(context))
                  FitWords(
                    label,
                    textAlign: TextAlign.center,
                    style: TypeScale.heading.copyWith(color: ink),
                  )
                else
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TypeScale.heading.copyWith(color: ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
