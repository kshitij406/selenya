// The summary of the answers, the optional assistant and the last page.
import 'package:material_ui/material_ui.dart';

import '../../../data/assistant_client.dart';
import '../../../domain/assistant_models.dart';
import '../../design/card.dart';
import '../../design/mark.dart';
import '../../design/rows.dart';
import '../../design/tokens.dart';
import '../onboarding_model.dart';
import 'frame.dart';

class SummaryPage extends StatelessWidget {
  const SummaryPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final pregnant = draft.goal == 'pregnancy';
    // A method chosen before switching to pregnancy no longer matters.
    final paused = draft.hormonal && !pregnant;
    final count = draft.trackingAreas.length;
    return SetupFrame(
      setup,
      title: draft.firstName.isEmpty
          ? 'Your setup'
          : 'Your setup, ${draft.firstName}',
      note: 'This is what your answers change.',
      action: 'Continue',
      onAction: setup.next,
      children: [
        RowsCard(
          rows: [
            PetalRow(
              title: pregnant ? 'Pregnancy' : 'Cycle and fertility',
              state: paused ? 'Paused' : 'Learning',
              filled: !paused,
              text: draft.forecastSummary,
            ),
            PetalRow(
              title: 'Daily tracker',
              state: 'Active',
              filled: true,
              text:
                  '$count ${count == 1 ? 'area' : 'areas'} chosen. You can still log everything else.',
            ),
            const PetalRow(
              title: 'Pattern insights',
              state: 'Cautious',
              filled: true,
              text: 'Preliminary only after 2 complete cycles; stronger cards require at least 3.',
            ),
            const PetalRow(
              title: 'Health profile',
              state: 'Local',
              filled: true,
              text: 'Stored in Selenya’s database on this phone.',
            ),
          ],
        ),
        const NoticeCard(
          title: 'No condition results',
          text: 'Conditions and baseline symptoms only tailor caution, logging, and education. They do not generate a condition result.',
        ),
      ],
    );
  }
}

class AssistantPage extends StatelessWidget {
  const AssistantPage(this.setup, {super.key});
  final SetupContext setup;

  static const _providers = [
    ObOption(
      'anthropic',
      'Anthropic',
      detail: 'Bring your own API key from the Anthropic console.',
    ),
    ObOption(
      'openai',
      'OpenAI',
      detail: 'Bring your own project key. It is kept in your phone’s secure storage.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final anthropic = draft.provider == 'anthropic';
    final subscription = anthropic && isSubscriptionToken(draft.apiKey);
    return SetupFrame(
      setup,
      title: 'Do you want to connect an AI assistant?',
      note: 'Core tracking and calculations work without AI. You bring your own key; Selenya never includes a shared one.',
      action: draft.apiKey.trim().isEmpty ? 'Connect later' : 'Continue',
      onAction: subscription ? null : setup.next,
      onSkip: () {
        if (subscription) draft.apiKey = '';
        setup.next();
      },
      children: [
        Choices(
          _providers,
          selected: draft.provider,
          onSelect: (id) => setup.edit(() => draft.chooseProvider(id)),
        ),
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s12,
            children: [
              DraftField(
                label: anthropic ? 'Anthropic API key' : 'OpenAI project key',
                hint: 'Set up later if you prefer',
                secret: true,
                error: subscription ? subscriptionTokenMessage : null,
                initial: draft.apiKey,
                onChanged: (value) => setup.edit(() => draft.apiKey = value),
              ),
              if (!anthropic)
                DraftField(
                  key: const ValueKey('openai-model'),
                  label: 'Model',
                  initial: draft.model,
                  onChanged: (value) => draft.model = value,
                ),
              Text(
                anthropic
                    ? 'Create a key for Selenya at console.anthropic.com. A Claude subscription does not include API use.'
                    : 'Use a dedicated project key with a spending limit. Never paste a personal or reused secret into screenshots or chat.',
              ),
            ],
          ),
        ),
        if (anthropic)
          RowsCard(
            title: 'Model',
            rows: [
              for (final model in anthropicModels)
                CheckRow(
                  title: model.label,
                  selected: model.id == draft.model,
                  onTap: () => setup.edit(() => draft.model = model.id),
                ),
            ],
          ),
      ],
    );
  }
}

class FinishPage extends StatelessWidget {
  const FinishPage(
    this.setup, {
    super.key,
    required this.saving,
    required this.error,
    required this.finish,
  });
  final SetupContext setup;
  final bool saving;
  final String? error;
  final VoidCallback finish;

  @override
  Widget build(BuildContext context) => SetupFrame(
    setup,
    above: const Padding(
      padding: EdgeInsets.fromLTRB(Space.s4, Space.s8, Space.s4, Space.s4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SelenyaMark(size: 72),
      ),
    ),
    title: 'You are ready to start',
    note: 'Estimates start uncertain and learn from your logs and period history.',
    action: saving ? 'Saving…' : 'Open Selenya',
    onAction: saving ? null : finish,
    error: error,
    children: const [
      NoticeCard(
        title: 'I’ll use estimates as context, not contraception or diagnosis.',
        text: 'Predictions can be wrong, especially with irregular cycles, hormonal contraception, postpartum changes, or limited data.',
      ),
    ],
  );
}
