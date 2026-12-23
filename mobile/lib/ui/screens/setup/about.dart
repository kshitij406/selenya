// Welcome, name, birth year, privacy and goal.
import 'package:material_ui/material_ui.dart';

import '../../design/card.dart';
import '../../design/fields.dart';
import '../../design/glyphs.dart';
import '../../design/mark.dart';
import '../../design/rows.dart';
import '../../design/tokens.dart';
import '../onboarding_model.dart';
import 'frame.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => SetupFrame(
    setup,
    above: const Padding(
      padding: EdgeInsets.fromLTRB(Space.s4, Space.s32, Space.s4, Space.s8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SelenyaMark(size: 88, label: 'Selenya'),
      ),
    ),
    title: 'Welcome to Selenya',
    action: 'Get started',
    onAction: setup.next,
    children: [
      const RowsCard(
        rows: [
          CardRow(
            title: 'Your records are stored on this phone',
            glyph: Glyphs.lock,
          ),
          CardRow(
            title: 'Estimates are ranges and say they are estimates',
            glyph: Glyphs.calendar,
          ),
          CardRow(title: 'Most questions can be skipped', glyph: Glyphs.done),
        ],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s4),
        child: Text(
          'Educational estimates only, not diagnosis or birth control.',
          style: TypeScale.small.copyWith(color: Palette.of(context).soft),
        ),
      ),
    ],
  );
}

class NamePage extends StatelessWidget {
  const NamePage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'What should Selenya call you?',
      note: 'A first name or nickname is enough. It never has to leave your device.',
      action: draft.displayName.trim().isEmpty
          ? 'Continue'
          : 'Continue as ${draft.firstName}',
      onAction: setup.next,
      onSkip: setup.next,
      children: [
        DesignCard(
          child: DraftField(
            label: 'Name or nickname',
            hint: 'Optional',
            capitals: TextCapitalization.words,
            initial: draft.displayName,
            onChanged: (value) => setup.edit(() => draft.displayName = value),
          ),
        ),
      ],
    );
  }
}

class BirthYearPage extends StatelessWidget {
  const BirthYearPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final year = int.parse(setup.today.substring(0, 4));
    final valid = draft.birthYearValid(year);
    return SetupFrame(
      setup,
      title: 'What year were you born?',
      note: 'Age changes which cycle ranges are considered typical. It does not decide what your body should do.',
      action: 'Continue',
      onAction: valid ? setup.next : null,
      children: [
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s8,
            children: [
              DraftField(
                label: 'Birth year',
                hint: '1998',
                digits: 4,
                initial: draft.birthYear,
                onChanged: (value) => setup.edit(() => draft.birthYear = value),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  valid ? '${draft.ageIn(year)} years old' : 'Age 13 or older',
                  style: TypeScale.small,
                ),
              ),
            ],
          ),
        ),
        const RowsCard(
          rows: [
            TextRow(
              title: 'Why we ask',
              text: 'Cycle variability differs across adolescence, adulthood, and perimenopause.',
            ),
          ],
        ),
      ],
    );
  }
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage(
    this.setup, {
    super.key,
    required this.healthAvailable,
    required this.openPolicy,
  });
  final SetupContext setup;
  final bool healthAvailable;
  final VoidCallback openPolicy;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final year = int.parse(setup.today.substring(0, 4));
    return SetupFrame(
      setup,
      title: 'Your core health history stays on this device.',
      note: 'Selenya needs permission to store the answers and logs you choose to enter. You can export or erase them from the You page.',
      action: 'Continue',
      onAction: draft.privacyAccepted ? setup.next : null,
      children: [
        RowsCard(
          rows: [
            const PetalRow(
              title: 'Core tracking',
              state: 'Local',
              filled: true,
              text: 'Cycle dates, symptoms, notes, and your profile are stored in Selenya’s local database.',
            ),
            const PetalRow(
              title: 'Cloud account',
              state: 'Off',
              filled: false,
              text: 'No Selenya account, advertising profile, or background cloud sync is created.',
            ),
            PetalRow(
              title: healthAvailable ? 'AI and health imports' : 'AI assistant',
              state: 'Ask first',
              filled: false,
              text: healthAvailable
                  ? 'They remain separate and require an explicit setup or operating-system permission later.'
                  : 'It remains separate and works only after you set it up.',
            ),
          ],
        ),
        if ((draft.ageIn(year) ?? 18) < 18)
          const NoticeCard(
            title: 'Age-aware setup',
            text: 'Optional AI setup is hidden for this profile. Regional or guardian requirements may also apply before distribution.',
          ),
        RowsCard(
          rows: [
            SwitchRow(
              title: 'Store my selected health information locally',
              text: 'I understand Selenya provides educational estimates, not diagnosis or contraception.',
              glyph: Glyphs.lock,
              on: draft.privacyAccepted,
              onChanged: (value) =>
                  setup.edit(() => draft.privacyAccepted = value),
            ),
            LinkRow('Read the full privacy policy', onTap: openPolicy),
          ],
        ),
      ],
    );
  }
}

class GoalPage extends StatelessWidget {
  const GoalPage(this.setup, {super.key});
  final SetupContext setup;

  static const _glyphs = {
    'cycle': Glyphs.flow,
    'ttc': Glyphs.fertile,
    'pregnancy': Glyphs.bump,
    'peri': Glyphs.temperature,
  };

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'What should Selenya follow?',
      note: 'This changes the rest of setup. You can switch modes later without losing your history.',
      action: 'Continue',
      onAction: draft.goal == null ? null : setup.next,
      children: [
        Choices(
          goalOptions,
          selected: draft.goal,
          leading: (option) => GlyphIcon(_glyphs[option.id]!, size: 28),
          onSelect: (id) => setup.edit(() => draft.goal = id),
        ),
      ],
    );
  }
}
