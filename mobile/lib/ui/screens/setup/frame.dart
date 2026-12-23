// The parts every page of setup is made of.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/buttons.dart';
import '../../design/card.dart';
import '../../design/chip_flow.dart';
import '../../design/day_strip.dart';
import '../../design/fields.dart';
import '../../design/glyphs.dart';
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
    required this.back,
    required this.number,
    required this.total,
    required this.scroll,
  });
  final ObDraft draft;
  final String today;

  /// Changes an answer and draws the page again.
  final void Function(VoidCallback change) edit;
  final VoidCallback next;

  /// Null on the first page.
  final VoidCallback? back;

  /// Where this page is among the questions, or null outside them.
  final int? number;
  final int total;
  final ScrollController scroll;
}

/// The back button and progress, the question, the answers and, below them, the
/// main button with Skip under it.
class SetupFrame extends StatelessWidget {
  const SetupFrame(
    this.setup, {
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
  });
  final SetupContext setup;
  final String title;
  final String? note;

  /// Stands before the title, such as the mark.
  final Widget? above;
  final List<Widget> children;
  final String action;
  final VoidCallback? onAction;

  /// Null when the question has to be answered.
  final VoidCallback? onSkip;
  final String skip;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return DesignPage(
      scroll: setup.scroll,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Row(
                spacing: Space.s8,
                children: [
                  GlyphIcon(Glyphs.warning, color: p.ink),
                  Expanded(child: Text(error!, style: TypeScale.small)),
                ],
              ),
            ),
          PillButton(action, onTap: onAction),
          if (onSkip != null)
            Tappable(
              onTap: onSkip,
              focusRadius: Corner.round,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s8),
                child: Text(
                  skip,
                  textAlign: TextAlign.center,
                  style: TypeScale.heading,
                ),
              ),
            ),
        ],
      ),
      children: [
        if (setup.back != null)
          Row(
            children: [
              RoundButton(
                color: p.card,
                glyph: Glyphs.back,
                label: 'Back',
                onTap: setup.back,
              ),
              Expanded(
                child: Center(
                  child: setup.number == null
                      ? null
                      : StepPetals(step: setup.number!, of: setup.total),
                ),
              ),
              const SizedBox(width: Space.smallButton),
            ],
          ),
        ?above,
        PageHeader(title: title, note: note, wraps: true),
        ...children,
      ],
    );
  }
}

/// One answer out of a list, each with its explanation.
class Choices extends StatelessWidget {
  const Choices(
    this.options, {
    super.key,
    required this.selected,
    required this.onSelect,
    this.leading,
  });
  final List<ObOption> options;
  final String? selected;
  final ValueChanged<String> onSelect;
  final Widget Function(ObOption option)? leading;

  @override
  Widget build(BuildContext context) => RowsCard(
    rows: [
      for (final option in options)
        CheckRow(
          title: option.label,
          text: option.detail,
          leading: leading?.call(option),
          selected: option.id == selected,
          onTap: () => onSelect(option.id),
        ),
    ],
  );
}

/// Any number of answers. [exclusive] ("None") stands alone.
class Answers extends StatelessWidget {
  const Answers(
    this.options, {
    super.key,
    required this.values,
    required this.onChanged,
    this.exclusive,
  });
  final List<ObOption> options;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String? exclusive;

  @override
  Widget build(BuildContext context) => DesignCard(
    child: ChipFlow(
      children: [
        for (final option in options)
          ChoicePill(
            option.label,
            selected: values.contains(option.id),
            onTap: () => onChanged(toggleAnswer(values, option.id, exclusive)),
          ),
      ],
    ),
  );
}

/// A field that starts with the answer so far. Numbers take [digits], or
/// [decimals] with a point or comma.
class DraftField extends StatefulWidget {
  const DraftField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.hint,
    this.help,
    this.error,
    this.digits,
    this.decimals = false,
    this.secret = false,
    this.capitals = TextCapitalization.none,
  });
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? help;
  final String? error;

  /// The most characters a number can have.
  final int? digits;
  final bool decimals;
  final bool secret;
  final TextCapitalization capitals;

  @override
  State<DraftField> createState() => _DraftFieldState();
}

class _DraftFieldState extends State<DraftField> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LabelField(
    label: widget.label,
    controller: _text,
    hint: widget.hint,
    help: widget.help,
    error: widget.error,
    secret: widget.secret,
    capitals: widget.capitals,
    onChanged: widget.onChanged,
    keyboardType: widget.digits == null
        ? null
        : TextInputType.numberWithOptions(decimal: widget.decimals),
    formatters: [
      if (widget.digits case final digits?) ...[
        FilteringTextInputFormatter.allow(
          RegExp(widget.decimals ? r'^\d*[.,]?\d*' : r'\d'),
        ),
        LengthLimitingTextInputFormatter(digits),
      ],
    ],
  );
}
