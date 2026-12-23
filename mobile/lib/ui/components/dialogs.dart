import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/haptics.dart';
import '../design/tokens.dart';

/// One of the words at the end of a dialog. The main one is dark, and what
/// cannot be undone is red.
class _Action extends StatelessWidget {
  const _Action(
    this.label, {
    required this.onTap,
    this.quiet = false,
    this.danger = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool quiet;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return TextButton(
      onPressed: onTap,
      child: Text(
        label,
        style: TypeScale.heading.copyWith(
          color: danger
              ? p.period.text
              : quiet
              ? p.soft
              : p.ink,
        ),
      ),
    );
  }
}

/// Asks a yes/no question. Closing the dialog counts as no.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool danger = false,
}) async {
  if (danger) Haptics.warning(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          scrollable: true,
          actions: [
            _Action(
              'Cancel',
              quiet: true,
              onTap: () => Navigator.pop(context, false),
            ),
            _Action(
              confirm,
              danger: danger,
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ) ??
      false;
}

/// Asks to pick one of several [choices], each on its own line. Null when the
/// dialog is closed.
Future<T?> choiceDialog<T>(
  BuildContext context, {
  required String title,
  required String message,
  required List<({String label, T value, bool danger})> choices,
}) => showDialog<T>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    scrollable: true,
    actionsOverflowButtonSpacing: Space.s4,
    actions: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final choice in choices)
            _Action(
              choice.label,
              danger: choice.danger,
              onTap: () => Navigator.pop(context, choice.value),
            ),
          _Action('Cancel', quiet: true, onTap: () => Navigator.pop(context)),
        ],
      ),
    ],
  ),
);

Future<void> messageDialog(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    scrollable: true,
    actions: [_Action('OK', onTap: () => Navigator.pop(context))],
  ),
);

/// Asks for a line of text. Null when cancelled or left empty.
Future<String?> promptDialog(
  BuildContext context, {
  required String title,
  String? message,
  String initial = '',
  String confirm = 'Continue',
  bool secret = false,
  TextInputType? keyboardType,
  int? maxDigits,
}) async {
  final text = await showDialog<String>(
    context: context,
    builder: (context) => _PromptDialog(
      title: title,
      message: message,
      initial: initial,
      confirm: confirm,
      secret: secret,
      keyboardType: keyboardType,
      maxDigits: maxDigits,
    ),
  );
  return text == null || text.isEmpty ? null : text;
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.message,
    required this.initial,
    required this.confirm,
    required this.secret,
    required this.keyboardType,
    required this.maxDigits,
  });
  final String title;
  final String? message;
  final String initial;
  final String confirm;
  final bool secret;
  final TextInputType? keyboardType;
  final int? maxDigits;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s12,
      children: [
        if (widget.message case final message?) Text(message),
        TextField(
          controller: _controller,
          autofocus: true,
          obscureText: widget.secret,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: widget.keyboardType,
          inputFormatters: [
            if (widget.maxDigits case final digits?) ...[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(digits),
            ],
          ],
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            label: Text(widget.title),
            floatingLabelBehavior: FloatingLabelBehavior.never,
          ),
        ),
      ],
    ),
    actions: [
      _Action('Cancel', quiet: true, onTap: () => Navigator.pop(context)),
      _Action(widget.confirm, onTap: _submit),
    ],
  );
}

/// Runs [save] and says so when it fails. Returns whether it worked.
Future<bool> trySave(BuildContext context, Future<void> Function() save) async {
  try {
    await save();
    return true;
  } on Object {
    if (context.mounted) {
      Haptics.error(context);
      await messageDialog(
        context,
        title: 'Not saved',
        message: 'Your change could not be saved. Check that your phone has free space, then try again.',
      );
    }
    return false;
  }
}
