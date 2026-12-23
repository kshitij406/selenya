import 'package:material_ui/material_ui.dart';

import '../design/buttons.dart';
import '../design/tokens.dart';

final playStoreUri = Uri.parse(
  'https://play.google.com/store/apps/details?id=app.lunara.mobile',
);
final koFiUri = Uri.parse('https://ko-fi.com/kshitijj');

/// Shown once in the life of an install, on the way out of the app.
Future<void> showSupportPrompt(
  BuildContext context,
  Future<void> Function(Uri uri) openLink,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Palette.of(context).page,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(Corner.card)),
  ),
  builder: (context) {
    void open(Uri uri) {
      Navigator.pop(context);
      openLink(uri);
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Space.side,
          Space.s24,
          Space.side,
          Space.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: Space.gap,
          children: [
            Semantics(
              header: true,
              child: Text('Enjoying Selenya?', style: TypeScale.section),
            ),
            Text(
              'A rating helps other people find a private, local-first '
              'alternative. If Selenya has been useful to you, a small tip '
              'helps keep it maintained.',
              style: TypeScale.body.copyWith(color: Palette.of(context).soft),
            ),
            PillButton(
              'Rate on Play Store',
              look: ButtonLook.dark,
              onTap: () => open(playStoreUri),
            ),
            PillButton(
              'Support on Ko-fi',
              look: ButtonLook.plain,
              onTap: () => open(koFiUri),
            ),
            PillButton(
              'Not now',
              look: ButtonLook.plain,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  },
);
