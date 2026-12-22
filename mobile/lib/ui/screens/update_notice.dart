import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Tells people who come from the original app what is different. Each line is a
/// change they could otherwise only find out by missing something.
Future<void> showUpdateNotice(
  BuildContext context, {
  required bool shared,
  required bool subscriptionToken,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Selenya has been rebuilt'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        for (final (title, text) in [
          (
            'Your data has moved over',
            'The old copy stays on this phone, encrypted, until you uninstall Selenya.',
          ),
          (
            'No partner sharing',
            'Nothing new is shared.'
                '${shared ? ' You can delete the copy you shared earlier in Settings.' : ''}',
          ),
          (
            'No new cloud backups',
            'You can still restore one you made. To keep a copy from now on, export a file in Settings.',
          ),
          (
            'Safer export files',
            'They no longer contain your PIN, codes or AI key.',
          ),
          (
            'Reminders can be a little late',
            'Selenya no longer asks for exact alarms.',
          ),
          if (subscriptionToken)
            (
              'Your AI assistant needs a new key',
              'Claude subscription tokens no longer work here. Add an API key in the assistant’s settings.',
            ),
        ])
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: AppText.sans(14, weight: 750)),
                Text(text, style: AppText.muted),
              ],
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(
          'Got it',
          style: AppText.sans(14, weight: 700, color: AppColors.period.text),
        ),
      ),
    ],
  ),
);
