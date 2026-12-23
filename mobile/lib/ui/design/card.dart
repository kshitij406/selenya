// Page, cards and the small pieces inside them.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'arrive.dart';
import 'edges.dart';
import 'fit_words.dart';
import 'glyphs.dart';
import 'info.dart';
import 'tappable.dart';
import 'rolling_text.dart';
import 'tokens.dart';

/// A scrolling page of cards with the colour fade behind its top.
class DesignPage extends StatelessWidget {
  const DesignPage({
    super.key,
    required this.children,
    this.plain = false,
    this.header,
    this.headerTop = Space.s16,
    this.scroll,
    this.bottom,
    this.smallTitle,
    this.tab,
  });

  final List<Widget> children;

  /// Stays at the top while the cards scroll under it.
  final Widget? header;

  /// The space above [header].
  final double headerTop;
  final ScrollController? scroll;

  /// Stays below the cards, such as the main button of a step.
  final Widget? bottom;

  /// The name of a tab, whose cards come in the first time it is opened.
  final String? tab;

  /// Shows in the middle of the top once the large title has scrolled away.
  final String? smallTitle;

  /// Leaves the fade out: pregnancy loss, safety and self-harm pages.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return PageBackground(
      plain: plain,
      child: Column(
        children: [
          if (header != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                Space.side + insets.left,
                headerTop + insets.top,
                Space.side + insets.right,
                0,
              ),
              child: header,
            ),
          Expanded(
            child: SoftEdges(
              title: smallTitle,
              top: header != null
                  ? Space.s16
                  : insets.top +
                        (smallTitle == null ? Space.s16 : Space.smallButton),
              bottom: bottom != null ? Space.s32 : insets.bottom + Space.s16,
              child: SingleChildScrollView(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(
                  Space.side + insets.left,
                  Space.s16 + (header == null ? insets.top : 0),
                  Space.side + insets.right,
                  Space.s24 + (bottom == null ? insets.bottom : 0),
                ),
                child: ArriveOnce(
                  id: tab,
                  builder: (entrance) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.gap,
                    children: entrance == null
                        ? children
                        : Arrive.each(entrance, children),
                  ),
                ),
              ),
            ),
          ),
          if (bottom != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                Space.side + insets.left,
                Space.s8,
                Space.side + insets.right,
                Space.s16 + insets.bottom,
              ),
              child: bottom,
            ),
        ],
      ),
    );
  }
}

/// The page's colour, with the fade behind its top.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child, this.plain = false});
  final Widget child;

  /// Leaves the fade out.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final light = p.brightness == Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
      child: ColoredBox(
        color: p.page,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!plain && !p.plain)
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  height: 300,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [p.fade, p.page],
                    ),
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.above,
    this.trailing,
    this.onTitle,
    this.titleHint,
    this.note,
    this.aboveTone,
    this.wraps = false,
  });
  final String title;

  /// Makes the title a button, with [titleHint] for a screen reader.
  final VoidCallback? onTitle;
  final String? titleHint;
  final String? above;

  /// The colour of [above], for a page about one category.
  final Tone? aboveTone;

  /// One quiet line under the title.
  final String? note;

  /// For a sentence: it goes over several lines instead of shrinking.
  final bool wraps;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: Space.s8,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (above != null)
              Text(
                above!,
                style: TypeScale.smallStrong.copyWith(
                  color: aboveTone == null
                      ? Palette.of(context).soft
                      : Palette.of(context).tone(aboveTone!).text,
                ),
              ),
            if (onTitle == null)
              _title()
            else
              Tappable(
                onTap: onTitle,
                hint: titleHint,
                focusRadius: Corner.control,
                child: _title(),
              ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.s4),
                child: Text(
                  note!,
                  style: TypeScale.body.copyWith(
                    color: Palette.of(context).soft,
                  ),
                ),
              ),
          ],
        ),
      ),
      ?trailing,
    ],
  );

  // One word that is too wide shrinks instead of breaking.
  Widget _title() => Semantics(
    header: true,
    child: wraps
        ? FitWords(title, style: TypeScale.title)
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(title, style: TypeScale.largeTitle),
          ),
  );
}

/// A title above a group of cards.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key}) : info = null, child = null;

  /// With an info button at the end of the title. The button needs more height
  /// than the words, so the card below comes along to keep the usual distance.
  const SectionTitle.explained(
    this.text, {
    super.key,
    required Info this.info,
    required Widget this.child,
  });
  final String text;
  final Info? info;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(text, style: TypeScale.section),
    );
    if (info == null) {
      return Padding(
        padding: const EdgeInsets.only(top: Space.group - Space.gap),
        child: title,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s4,
        children: [
          Row(
            children: [
              Flexible(child: title),
              InfoButton(info!),
            ],
          ),
          child!,
        ],
      ),
    );
  }
}

/// A card that starts with an icon and a heading in the colour of [tone], or
/// with a plain [title] when it has no single category.
class DesignCard extends StatelessWidget {
  const DesignCard({
    super.key,
    required this.child,
    this.title,
    this.glyph,
    this.tone,
    this.trailing,
    this.onTrailing,
    this.trailingOpen,
    this.trailingLabel,
    this.info,
    this.rowsFirst = false,
    this.rowsLast = false,
    this.reveal,
  });
  final String? title;
  final Glyph? glyph;
  final Tone? tone;

  /// Short grey text at the end of the heading.
  final String? trailing;

  /// Makes [trailing] a button with an arrow that turns over with
  /// [trailingOpen]. [trailingLabel] says what it does.
  final VoidCallback? onTrailing;
  final bool? trailingOpen;
  final String? trailingLabel;

  /// Behind an info button at the end of the heading.
  final Info? info;

  /// Says that [child] starts or ends with a row. A row has its own room above
  /// and below for the finger, so the card leaves that much out and what shows
  /// is still [Space.card] from every edge.
  final bool rowsFirst;
  final bool rowsLast;

  /// Fades the card and its heading in, but not [child].
  final Animation<double>? reveal;
  final Widget child;

  @override
  Widget build(BuildContext context) => reveal == null
      ? _build(context, 1)
      : AnimatedBuilder(
          animation: reveal!,
          builder: (context, _) => _build(context, reveal!.value),
        );

  Widget _build(BuildContext context, double shown) {
    final p = Palette.of(context);
    final color = tone == null ? p.ink : p.tone(tone!).text;
    final heading = title == null
        ? null
        : Semantics(
            header: true,
            child: Text(
              title!,
              style: (glyph == null ? TypeScale.cardTitle : TypeScale.heading)
                  .copyWith(color: color),
            ),
          );
    final line = math.max(
      21.0,
      MediaQuery.textScalerOf(context)
          .scale(TypeScale.heading.fontSize! * TypeScale.heading.height!),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card.withValues(alpha: shown),
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: _overlay(
        context,
        shown: shown,
        middle: Space.cardPadding.top + line / 2,
        child: Padding(
          padding: Space.cardPadding.copyWith(
            top: rowsFirst && heading == null ? Space.rowsEdge : null,
            bottom: rowsLast ? Space.rowsEdge : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (heading != null) ...[
                // The trailing text goes below when both do not fit.
                Opacity(
                  opacity: shown,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Space.s8,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: Space.iconText,
                        children: [
                          if (glyph != null) GlyphIcon(glyph!, color: color),
                          Flexible(child: heading),
                          if (info case final info?) InfoButton(info),
                        ],
                      ),
                      // Otherwise the button lies over the card, so that the
                      // heading stays low.
                      if (trailing != null && !_overlaid(context))
                        _trailing(context),
                    ],
                  ),
                ),
                if (!rowsFirst) const SizedBox(height: Space.gap),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }

  /// Large text can put it on a line of its own, where it has room.
  bool _overlaid(BuildContext context) =>
      onTrailing != null && !TypeScale.isLarge(context);

  Widget _overlay(
    BuildContext context, {
    required double shown,
    required double middle,
    required Widget child,
  }) => !_overlaid(context) || trailing == null
      ? child
      : Stack(
          children: [
            child,
            Positioned(
              top: middle - Space.target / 2,
              right: 0,
              height: Space.target,
              child: Opacity(opacity: shown, child: _button(context)),
            ),
          ],
        );

  Widget _button(BuildContext context) => Tappable(
    label: trailingLabel,
    value: trailing,
    expanded: trailingOpen,
    focusRadius: Corner.control,
    onTap: onTrailing,
    child: Padding(
      padding: EdgeInsets.only(
        left: _overlaid(context) ? Space.s16 : 0,
        right: _overlaid(context) ? Space.cardPadding.right : 0,
      ),
      child: _words(context),
    ),
  );

  Widget _trailing(BuildContext context) =>
      onTrailing == null || _overlaid(context)
      ? _words(context)
      : _button(context);

  Widget _words(BuildContext context) {
    final p = Palette.of(context);
    final text = Text(
      trailing!,
      style: TypeScale.smallStrong.copyWith(color: p.soft),
    );
    if (onTrailing == null) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.s4,
      children: [
        text,
        AnimatedRotation(
          turns: trailingOpen ?? false ? 0.5 : 0,
          duration: Motion.time(context, Motion.quick),
          curve: Motion.easeOut,
          child: GlyphIcon(Glyphs.down, size: 14, color: p.soft),
        ),
      ],
    );
  }
}

/// Two small cards side by side, or one above the other when the text is large.
class CardPair extends StatelessWidget {
  const CardPair(this.first, this.second, {super.key});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    if (TypeScale.isLarge(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.gap,
        children: [first, second],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.gap,
        children: [
          Expanded(child: first),
          Expanded(child: second),
        ],
      ),
    );
  }
}

/// A line in a card: an icon in a circle, words, and an arrow if it opens
/// something.
class CardRow extends StatelessWidget {
  const CardRow({
    super.key,
    required this.title,
    required this.glyph,
    this.text,
    this.tone,
    this.trailing,
    this.onTap,
    this.rolls = false,
  });
  final String title;

  /// The digits of [title] roll when it changes, such as for an estimate.
  final bool rolls;
  final String? text;
  final Glyph glyph;
  final Tone? tone;

  /// In place of the arrow, such as a switch.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final colors = tone == null ? null : p.tone(tone!);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.row),
      child: Row(
        spacing: Space.iconText,
        children: [
          Container(
            width: Space.rowIcon,
            height: Space.rowIcon,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors?.tint ?? p.inset,
              shape: BoxShape.circle,
            ),
            child: GlyphIcon(glyph, size: 25, color: colors?.text ?? p.ink),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.titleText,
              children: [
                if (rolls && !TypeScale.isLarge(context))
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RollingText(title, style: TypeScale.heading),
                  )
                else
                  Text(title, style: TypeScale.heading),
                if (text != null)
                  Text(text!, style: TypeScale.small.copyWith(color: p.soft)),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            GlyphIcon(Glyphs.next, size: 16, color: p.soft),
        ],
      ),
    );
    return onTap == null
        ? MergeSemantics(child: row)
        : Tappable(onTap: onTap, focusRadius: Corner.control, child: row);
  }
}

/// A quiet notice: an icon, a heading and plain words. No category colour, so
/// it suits safety messages too.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.title,
    required this.text,
    this.glyph = Glyphs.info,
    this.points = const [],
    this.small,
  });
  final String title;
  final String text;
  final Glyph glyph;
  final List<String> points;

  /// A closing line in small text.
  final String? small;

  @override
  Widget build(BuildContext context) => DesignCard(
    title: title,
    glyph: glyph,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s8,
      children: [
        Text(text),
        for (final point in points)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s8,
            children: [
              const ExcludeSemantics(child: Text('•')),
              Expanded(child: Text(point)),
            ],
          ),
        if (small != null)
          Text(
            small!,
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
      ],
    ),
  );
}

/// A main number with its small unit, and a line of explanation below.
class BigNumber extends StatelessWidget {
  const BigNumber(
    this.value, {
    super.key,
    this.unit,
    this.note,
    this.size = 28,
  });
  final String value;
  final String? unit;
  final double size;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final soft = Palette.of(context).soft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Shrinks on a phone too narrow for two dates in half its width.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RollingText(
            value,
            style: TypeScale.number(size),
            after: unit == null
                ? null
                : TextSpan(
                    text: ' $unit',
                    style: TypeScale.number(17).copyWith(color: soft),
                  ),
          ),
        ),
        const SizedBox(height: Space.titleText),
        if (note != null)
          Text(note!, style: TypeScale.small.copyWith(color: soft)),
      ],
    );
  }
}

/// Something that was logged, in a small tinted capsule.
class LoggedTag extends StatelessWidget {
  const LoggedTag({
    super.key,
    required this.label,
    required this.glyph,
    required this.tone,
  });
  final String label;
  final Glyph glyph;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final colors = Palette.of(context).tone(tone);
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(
        Space.s8,
        Space.s8,
        Space.s12,
        Space.s8,
      ),
      decoration: BoxDecoration(
        color: colors.tint,
        borderRadius: BorderRadius.circular(Corner.round),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s8,
        children: [
          GlyphIcon(glyph, size: 19, color: colors.text),
          Flexible(
            child: Text(
              label,
              style: TypeScale.smallStrong.copyWith(color: colors.text),
            ),
          ),
        ],
      ),
    );
  }
}
