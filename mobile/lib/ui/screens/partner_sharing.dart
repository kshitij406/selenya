import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/setting_keys.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import 'page_actions.dart';

class PartnerSharingScreen extends ConsumerStatefulWidget {
  const PartnerSharingScreen({super.key});
  @override
  ConsumerState<PartnerSharingScreen> createState() =>
      _PartnerSharingScreenState();
}

class _PartnerSharingScreenState extends ConsumerState<PartnerSharingScreen>
    with PageActions {
  Future<void> _stopSharing() => run(() async {
    await ref.read(relayProvider).stopSharing(ref.read(storeProvider));
    return 'The shared copy was deleted.';
  }, failure: 'The shared copy could not be deleted.');

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const LoadingPage(label: 'Loading partner sharing');
    }
    final sharing = (settings[SK.partnerShareCode] ?? '').isNotEmpty;
    return SubScreen(
      title: 'Partner sharing',
      children: [
        NoticeCard(
          title: 'Not available',
          text:
              'Partner sharing is not available in this version. '
              '${sharing ? 'Nothing new is sent, but the copy you shared earlier may still be on the backup server. ' : ''}'
              'To share your history, export an encrypted file instead.',
          glyph: Glyphs.partner,
        ),
        if (sharing)
          PillButton(
            'Delete the shared copy',
            look: ButtonLook.dark,
            onTap: busy ? null : _stopSharing,
          ),
        RowsCard(
          rows: [
            CardRow(
              title: 'Backup and export',
              text: 'Export an encrypted file',
              glyph: Glyphs.backup,
              onTap: () => context.push(Routes.settings(SettingsPart.backup)),
            ),
          ],
        ),
      ],
    );
  }
}
