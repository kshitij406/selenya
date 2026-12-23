import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/setting_keys.dart';
import '../components/dialogs.dart';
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

  Future<void> _leave() async {
    final onlyTheirs = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Is anything on this phone yours?'),
        content: const Text(
          'Your partner’s days were added to the same history as your own, and '
          'Selenya did not note which is which. It can only remove their copy '
          'if nothing here is yours.',
        ),
        scrollable: true,
        actionsAlignment: MainAxisAlignment.start,
        actions: [
          for (final (label, answer) in const [
            ('No, it is all theirs', true),
            ('Yes, or I am not sure', false),
            ('Cancel', null),
          ])
            TextButton(
              onPressed: () => Navigator.pop(context, answer),
              child: Text(label),
            ),
        ],
      ),
    );
    if (onlyTheirs == null || !mounted) return;
    final sure = onlyTheirs
        ? await confirmDialog(
            context,
            title: 'Remove their copy from this phone?',
            message:
                'Everything in Selenya on this phone is deleted, also its '
                'settings and PIN, and setup starts again. Your partner’s own '
                'data is not touched, and nothing is deleted from a backup '
                'server. This cannot be undone.',
            confirm: 'Remove their copy',
            danger: true,
          )
        : await confirmDialog(
            context,
            title: 'Stop viewing and keep all days?',
            message:
                'Nothing is deleted. You can edit again, but your partner’s '
                'days stay mixed with yours and count in your estimates. You '
                'can remove them one by one in the calendar.',
            confirm: 'Stop viewing',
          );
    if (!sure) return;
    await run(() async {
      if (onlyTheirs) {
        await eraseThisPhone(ref);
        return null;
      }
      await stopPartnerView(ref.read(storeProvider));
      return 'You are no longer viewing someone else’s data.';
    }, failure: 'That did not work. Please try again.');
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const LoadingPage(label: 'Loading partner sharing');
    }
    final sharing = (settings[SK.partnerShareCode] ?? '').isNotEmpty;
    final viewing = ref.watch(partnerViewProvider).active;
    return SubScreen(
      title: 'Partner sharing',
      children: [
        if (viewing) ...[
          const NoticeCard(
            title: 'You are viewing someone else’s data',
            text:
                'It was copied to this phone earlier and is no longer updated. '
                'You can stop viewing it at any time. That never changes '
                'anything on your partner’s phone.',
            glyph: Glyphs.partner,
          ),
          PillButton(
            'Stop viewing',
            look: ButtonLook.dark,
            onTap: busy ? null : _leave,
          ),
        ],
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
