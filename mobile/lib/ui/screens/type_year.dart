// Typing the year of birth, for who cannot or does not want to turn the wheel.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/age.dart';
import '../design/buttons.dart';

/// Stands under the wheel. [onYear] gets a year that the age rule allows.
class TypeYearButton extends StatelessWidget {
  const TypeYearButton({
    super.key,
    required this.year,
    required this.onYear,
    this.saved,
  });

  /// The year it is now.
  final int year;
  final ValueChanged<int> onYear;

  /// The year that is stored. It can always be typed again.
  final int? saved;

  @override
  Widget build(BuildContext context) => PillButton(
    'Type the year',
    look: ButtonLook.plain,
    onTap: () async {
      final born = await showDialog<int>(
        context: context,
        builder: (_) => _YearDialog(year, saved),
      );
      if (born != null && context.mounted) onYear(born);
    },
  );
}

class _YearDialog extends StatefulWidget {
  const _YearDialog(this.year, this.saved);
  final int year;
  final int? saved;

  @override
  State<_YearDialog> createState() => _YearDialogState();
}

class _YearDialogState extends State<_YearDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final born = _text.text.length == 4 ? int.parse(_text.text) : null;
    final error = born == null
        ? 'Type all four digits of the year.'
        : born == widget.saved
        ? null
        : birthYearProblem(born, widget.year);
    error == null
        ? Navigator.pop(context, born)
        : setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('What year were you born?'),
    scrollable: true,
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onSubmitted: (_) => _done(),
      decoration: InputDecoration(
        labelText: 'Year, four digits',
        errorText: _error,
        errorMaxLines: 20,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _done, child: const Text('OK')),
    ],
  );
}
