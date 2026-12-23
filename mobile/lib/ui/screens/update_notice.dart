import 'package:material_ui/material_ui.dart';

import '../design/buttons.dart';
import '../design/rows.dart';

/// Tells people who come from the original app what is different. Each line is a
/// change they could otherwise only find out by missing something.
Future<void> showUpdateNotice(
  BuildContext context, {
  required bool shared,
  required bool subscriptionToken,
}) => showDialog<void>(
  context: context,
  useSafeArea: false,
  builder: (context) => SubScreen(
    title: 'Selenya has been rebuilt',
    wraps: true,
    close: true,
    bottom: PillButton(
      'Got it',
      look: ButtonLook.dark,
      onTap: () => Navigator.pop(context),
    ),
    children: [
      RowsCard(
        rows: [
          for (final (title, text) in [
            (
              'Your data has moved over',
              'The old copy stays on this phone, encrypted, until you uninstall Selenya.',
            ),
            (
              'No partner sharing',
              'Nothing new is shared.'
                  '${shared ? ' You can delete the copy you shared earlier in You.' : ''}',
            ),
            (
              'No new cloud backups',
              'You can still restore one you made. To keep a copy from now on, export a file in You.',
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
              child: TextRow(title: title, text: text),
            ),
        ],
      ),
    ],
  ),
);
