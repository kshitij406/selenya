import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../design/card.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/mark.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'settings.dart';
import 'support_prompt.dart' show koFiUri;

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(deviceFactsProvider).value;
    void open(Uri uri) => ref.read(deviceProvider).openLink(uri);
    return SubScreen(
      title: 'Help and about',
      children: [
        const DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              SelenyaMark(size: 48),
              Text(
                'Selenya exists because reproductive-health data shouldn’t be a big company’s product to mine. '
                'It’s built by one person who cares about that, not a company optimizing your cycle for engagement or ad targeting. '
                'Selenya will never go behind a paywall.',
              ),
            ],
          ),
        ),
        RowsCard(
          rows: [
            CardRow(
              title: 'Contact',
              text: 'Report a problem or get in touch',
              glyph: Glyphs.help,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
              ),
            ),
            CardRow(
              title: 'Home-screen widget',
              text: facts == null
                  ? 'Checking…'
                  : facts.widget
                  ? 'Available'
                  : 'Unavailable',
              glyph: Glyphs.phone,
            ),
          ],
        ),
        RowsCard(
          rows: [
            LinkRow('Privacy policy', onTap: () => open(privacyPolicyUri)),
            LinkRow(
              'Source code',
              text: 'AGPL-3.0',
              onTap: () => open(sourceCodeUri),
            ),
            CardRow(
              title: 'Open-source licences',
              glyph: Glyphs.article,
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Selenya',
                applicationLegalese: 'AGPL-3.0. Selenya is a fork of Lunara and keeps its licence.',
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Selenya is open source (AGPL-3.0), based on Lunara, and not affiliated with Flo Health Inc. '
            'Not a medical device. Removing the app deletes its local history, keep an encrypted backup.',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
      ],
    );
  }
}

class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget link(String title, String? text, Uri uri) => LinkRow(
      title,
      text: text,
      onTap: () => ref.read(deviceProvider).openLink(uri),
    );
    return SubScreen(
      title: 'Contact',
      children: [
        RowsCard(
          rows: [
            link(
              'Email',
              'Collaborate or report a problem',
              Uri.parse('mailto:kshitij.j615@gmail.com'),
            ),
            link('Website', 'kshitijj.me', Uri.parse('https://kshitijj.me')),
            link(
              'GitHub',
              'kshitij406',
              Uri.parse('https://github.com/kshitij406'),
            ),
            link(
              'LinkedIn',
              null,
              Uri.parse('https://linkedin.com/in/kshitij-jha2006'),
            ),
            link(
              'Instagram',
              'kxitiz_',
              Uri.parse('https://instagram.com/kxitiz_'),
            ),
            link('Support on Ko-fi', null, koFiUri),
          ],
        ),
      ],
    );
  }
}
