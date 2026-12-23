// What a form is made of: a text field, a date, and a row that leaves the app.
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart' show ISODate;
import 'buttons.dart';
import 'card.dart';
import 'glyphs.dart';
import 'tappable.dart';
import 'tokens.dart';

/// A text field with its name above it.
class LabelField extends StatelessWidget {
  const LabelField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.help,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.formatters = const [],
    this.lines = 1,
    this.secret = false,
    this.enabled = true,
    this.capitals = TextCapitalization.none,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;

  /// Below the field. An [error] takes its place.
  final String? help;
  final String? error;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final List<TextInputFormatter> formatters;

  /// The field grows from one line up to this many.
  final int lines;

  /// Hides what is typed and keeps it out of the keyboard's suggestions.
  final bool secret;
  final bool enabled;
  final TextCapitalization capitals;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: TypeScale.small.copyWith(fontWeight: FontWeight.w600),
        ),
        TextField(
          controller: controller,
          enabled: enabled,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          minLines: 1,
          maxLines: secret ? 1 : lines,
          obscureText: secret,
          autocorrect: !secret,
          enableSuggestions: !secret,
          textCapitalization: capitals,
          decoration: InputDecoration(
            hintText: hint,
            helperText: help,
            helperMaxLines: 6,
            errorText: error,
            errorMaxLines: 6,
          ),
        ),
      ],
    ),
  );
}

/// A date to choose, with a button that clears it once there is one.
class DateRow extends StatelessWidget {
  const DateRow({
    super.key,
    required this.title,
    required this.value,
    required this.today,
    required this.first,
    required this.last,
    required this.onChanged,
    this.empty = 'Choose a date',
    this.canClear = true,
    this.monthOnly = false,
  });
  final String title;

  /// Empty when there is no date.
  final ISODate value;
  final ISODate today;

  /// The days that can be chosen. A stored [value] outside them still shows.
  final ISODate first;
  final ISODate last;

  /// Gets an empty string when cleared. Null makes the row read-only.
  final ValueChanged<ISODate>? onChanged;
  final String empty;
  final bool canClear;

  /// Shows the month and the year only.
  final bool monthOnly;

  Future<void> _choose(BuildContext context) async {
    final start = value.isNotEmpty
        ? value
        : today.compareTo(last) > 0
        ? last
        : today.compareTo(first) < 0
        ? first
        : today;
    final picked = await showDatePicker(
      context: context,
      firstDate: dateOf(start.compareTo(first) < 0 ? start : first),
      lastDate: dateOf(start.compareTo(last) > 0 ? start : last),
      initialDate: dateOf(start),
      currentDate: dateOf(today),
      initialDatePickerMode: monthOnly
          ? DatePickerMode.year
          : DatePickerMode.day,
      helpText: title,
    );
    if (picked != null && context.mounted) onChanged!(isoDateOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final format = monthOnly
        ? DateFormat.yMMMM(locale)
        : DateFormat.yMMMd(locale);
    final clear = canClear && onChanged != null && value.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: CardRow(
            title: title,
            text: value.isEmpty
                ? onChanged == null
                      ? 'Not set'
                      : empty
                : format.format(dateOf(value)),
            glyph: Glyphs.calendar,
            onTap: onChanged == null ? null : () => _choose(context),
            // No arrow beside the clear button.
            trailing: clear ? const SizedBox.shrink() : null,
          ),
        ),
        if (clear)
          RoundButton(
            glyph: Glyphs.close,
            iconSize: 14,
            label: 'Clear $title',
            onTap: () => onChanged!(''),
          ),
      ],
    );
  }
}

/// A line that opens a web page or another app, such as a source.
class LinkRow extends StatelessWidget {
  const LinkRow(this.title, {super.key, required this.onTap, this.text});
  final String title;
  final String? text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return MergeSemantics(
      child: Semantics(
        link: true,
        child: Tappable(
          onTap: onTap,
          scale: 0.98,
          focusRadius: 12,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Row(
                spacing: 12,
                children: [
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
                  GlyphIcon(Glyphs.outside, size: 18, color: p.soft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
