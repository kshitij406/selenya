// Page, cards and the small pieces inside them.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'tokens.dart';

/// A scrolling page of cards with the colour fade behind its top.
class DesignPage extends StatelessWidget {
  const DesignPage({
    super.key,
    required this.children,
    this.plain = false,
    this.bottomSpace = 24,
  });
  final List<Widget> children;

  /// Leaves the fade out: pregnancy loss, safety and self-harm pages.
  final bool plain;

  /// Room under the last card, more where the tab bar floats over it.
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final insets = MediaQuery.paddingOf(context);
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
          children: [
            if (!plain)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 300,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [p.fade, p.page],
                    ),
                  ),
                ),
              ),
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Space.side + insets.left,
                28 + insets.top,
                Space.side + insets.right,
                bottomSpace + insets.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.gap,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.above, this.trailing});
  final String title;
  final String? above;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (above != null)
                Text(
                  above!,
                  style: TypeScale.small.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Palette.of(context).soft,
                  ),
                ),
              Semantics(
                header: true,
                child: Text(title, style: TypeScale.largeTitle),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A title between cards.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
    child: Semantics(header: true, child: Text(text, style: TypeScale.section)),
  );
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
    this.padding = Space.cardPadding,
  });
  final String? title;
  final Glyph? glyph;
  final Tone? tone;

  /// Short grey text at the end of the heading.
  final String? trailing;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(Space.cardRadius),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (heading != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 7,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 7,
                      children: [
                        if (glyph != null) GlyphIcon(glyph!, color: color),
                        Flexible(child: heading),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    Flexible(
                      child: Text(
                        trailing!,
                        textAlign: TextAlign.end,
                        style: TypeScale.small.copyWith(
                          fontWeight: FontWeight.w500,
                          color: p.soft,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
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

/// A main number with its small unit, and a line of explanation below.
class BigNumber extends StatelessWidget {
  const BigNumber(this.value, {super.key, this.unit, this.note});
  final String value;
  final String? unit;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final soft = Palette.of(context).soft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: value,
            style: TypeScale.number(30),
            children: [
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: TypeScale.number(17).copyWith(color: soft),
                ),
            ],
          ),
        ),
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
      padding: const EdgeInsets.fromLTRB(10, 6, 13, 6),
      decoration: BoxDecoration(
        color: colors.tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          GlyphIcon(glyph, size: 19, color: colors.text),
          Flexible(
            child: Text(
              label,
              style: TypeScale.small.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
