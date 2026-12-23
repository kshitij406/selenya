// Rows inside a card: settings, switches and what is on or off.
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'card.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';

/// A page that opens over the tabs: a round button, a large title and cards.
/// Stays up when the content is short and gives its own background.
class SubScreen extends StatelessWidget {
  const SubScreen({
    super.key,
    required this.title,
    required this.children,
    this.close = false,
    this.onBack,
    this.trailing,
    this.plain = false,
    this.scroll,
    this.note,
    this.above,
    this.aboveTone,
    this.wraps = false,
    this.bottom,
  });
  final String title;

  /// See [PageHeader].
  final String? note;
  final String? above;
  final Tone? aboveTone;
  final bool wraps;

  /// Stays below the cards, see [DesignPage.bottom].
  final Widget? bottom;
  final List<Widget> children;

  /// Shows a cross, for a page that is not part of a longer path.
  final bool close;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool plain;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DesignPage(
      plain: plain,
      scroll: scroll,
      top: 20,
      bottom: bottom,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            RoundButton(
              color: Palette.of(context).card,
              glyph: close ? Glyphs.close : Glyphs.back,
              label: close ? 'Close' : 'Back',
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            ?trailing,
          ],
        ),
        PageHeader(
          title: title,
          note: note,
          above: above,
          aboveTone: aboveTone,
          wraps: wraps,
        ),
        ...children,
      ],
    ),
  );
}

/// A card of rows with a line between them.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.rows, this.title, this.footer});
  final List<Widget> rows;
  final String? title;

  /// Below the last row, such as a button.
  final Widget? footer;

  @override
  Widget build(BuildContext context) => DesignCard(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const RowLine(),
          row,
        ],
        if (footer != null) ...[const SizedBox(height: 6), footer!],
      ],
    ),
  );
}

class RowLine extends StatelessWidget {
  const RowLine({super.key});

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, color: Palette.of(context).line);
}

/// On or off. The thumb is a small petal.
class PetalSwitch extends StatelessWidget {
  const PetalSwitch({super.key, required this.on, this.enabled = true});
  final bool on;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final duration = Motion.of(context, Motion.press);
    return AnimatedContainer(
      duration: duration,
      width: 54,
      height: 32,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: !enabled
            ? p.inset
            : on
            ? p.ink
            : null,
        // Hollow when off, so nobody has to tell two dark shades apart.
        border: Border.all(
          width: 2,
          color: !enabled
              ? p.inset
              : on
              ? p.ink
              : p.soft,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: Motion.easeOut,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 22,
          height: 26,
          decoration: BoxDecoration(
            color: enabled && on ? p.card : p.soft,
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
    );
  }
}

/// A row that turns something on or off. The whole row takes the tap.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.glyph,
    required this.on,
    required this.onChanged,
    this.text,
    this.tone,
  });
  final String title;
  final String? text;
  final Glyph glyph;
  final Tone? tone;
  final bool on;

  /// Null when it cannot be changed. [text] should then say why.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Tappable(
    scale: 0.98,
    focusRadius: 12,
    label: text == null ? title : '$title, $text',
    toggled: on,
    onTap: onChanged == null
        ? null
        : () {
            Haptics.tick(context);
            onChanged!(!on);
          },
    // Beside an icon and a switch, large text would break inside words.
    child: TypeScale.isLarge(context)
        ? SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(title, style: TypeScale.heading),
                  if (text case final text?)
                    Text(
                      text,
                      style: TypeScale.small.copyWith(
                        color: Palette.of(context).soft,
                      ),
                    ),
                  PetalSwitch(on: on, enabled: onChanged != null),
                ],
              ),
            ),
          )
        : CardRow(
            title: title,
            text: text,
            glyph: glyph,
            tone: tone,
            trailing: PetalSwitch(on: on, enabled: onChanged != null),
          ),
  );
}

/// One of several choices in a list. The chosen one has a tick.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.text,
    this.leading,
  });
  final String title;
  final String? text;
  final Widget? leading;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Tappable(
      onTap: onTap == null
          ? null
          : () {
              if (!selected) Haptics.tick(context);
              onTap!();
            },
      scale: 0.98,
      focusRadius: 12,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: 14,
            children: [
              ?leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TypeScale.heading),
                    if (text != null)
                      Text(
                        text!,
                        style: TypeScale.small.copyWith(color: p.soft),
                      ),
                  ],
                ),
              ),
              if (selected) GlyphIcon(Glyphs.check, size: 22, color: p.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small petal, a name and a state. Solid means that it is on, sent or done.
class PetalRow extends StatelessWidget {
  const PetalRow({
    super.key,
    required this.title,
    required this.filled,
    this.text,
    this.state,
    this.tone,
    this.onTap,
    this.toggles = false,
  });
  final String title;
  final String? text;
  final bool filled;

  /// The same in words, such as "On". Leave it out only where [toggles] tells a
  /// screen reader.
  final String? state;

  /// Null draws the petal in the text colour.
  final Tone? tone;
  final VoidCallback? onTap;

  /// A tap ticks it off, instead of opening something.
  final bool toggles;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final fill = tone == null ? p.ink : p.tone(tone!).fill;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        spacing: 14,
        children: [
          AnimatedContainer(
            duration: Motion.of(context, Motion.press),
            width: 16,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: filled ? fill : fill.withValues(alpha: 0),
              border: Border.all(
                color: filled
                    ? fill
                    : toggles
                    ? p.ink
                    : p.idle,
                width: 2,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TypeScale.heading),
                if (text != null)
                  Text(text!, style: TypeScale.small.copyWith(color: p.soft)),
              ],
            ),
          ),
          if (state != null)
            Text(
              state!,
              style: TypeScale.small.copyWith(
                fontWeight: FontWeight.w600,
                color: !filled
                    ? p.soft
                    : tone == null
                    ? p.ink
                    : p.tone(tone!).text,
              ),
            ),
          if (onTap != null && !toggles)
            GlyphIcon(Glyphs.next, size: 16, color: p.soft),
        ],
      ),
    );
    if (onTap == null && !toggles) return MergeSemantics(child: row);
    return Tappable(
      onTap: onTap == null
          ? null
          : () {
              if (toggles) {
                filled ? Haptics.empty(context) : Haptics.tick(context);
              }
              onTap!();
            },
      scale: 0.98,
      focusRadius: 12,
      toggled: toggles ? filled : null,
      child: row,
    );
  }
}

/// A heading and its text, for reading. Put several in a [RowsCard].
class TextRow extends StatelessWidget {
  const TextRow({super.key, required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: TypeScale.heading)),
        Text(
          text,
          style: TypeScale.small.copyWith(color: Palette.of(context).soft),
        ),
      ],
    ),
  );
}

/// The one dark card of a page, for something that is always true or that
/// matters more than the rows under it.
class DarkCard extends StatelessWidget {
  const DarkCard({
    super.key,
    required this.title,
    required this.text,
    required this.glyph,
    required this.onTap,
  });
  final String title;
  final String text;
  final Glyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Tappable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.ink,
          borderRadius: BorderRadius.circular(Space.cardRadius),
        ),
        child: Row(
          spacing: 14,
          children: [
            GlyphIcon(glyph, size: 34, color: p.card),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TypeScale.cardTitle.copyWith(
                      fontSize: 19,
                      color: p.card,
                    ),
                  ),
                  Text(text, style: TypeScale.small.copyWith(color: p.card)),
                ],
              ),
            ),
            GlyphIcon(Glyphs.next, size: 16, color: p.card),
          ],
        ),
      ),
    );
  }
}

/// One of a few main choices, with an icon in a circle.
class GlyphChoice extends StatelessWidget {
  const GlyphChoice(
    this.label, {
    super.key,
    required this.glyph,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Glyph glyph;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Tappable(
      onTap: onTap,
      selected: selected,
      focusRadius: 27,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.fromLTRB(7, 7, 10, 7),
        decoration: BoxDecoration(
          color: selected ? p.ink : p.inset,
          borderRadius: BorderRadius.circular(27),
        ),
        child: Row(
          spacing: 8,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.card, shape: BoxShape.circle),
              child: GlyphIcon(glyph, size: 23, color: p.ink),
            ),
            Expanded(
              // A long word shrinks a little instead of breaking.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: TypeScale.small.copyWith(
                    fontWeight: FontWeight.w600,
                    color: selected ? p.card : p.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
