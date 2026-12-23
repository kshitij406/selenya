// Pregnancy dates, and trying to conceive.
import 'package:material_ui/material_ui.dart';

import '../../../domain/engine/cycle.dart' show addDays;
import '../../design/card.dart';
import '../../design/fields.dart';
import '../../design/rows.dart';
import '../../design/segments.dart';
import '../onboarding_model.dart';
import 'frame.dart';

class PregnancyDatePage extends StatelessWidget {
  const PregnancyDatePage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final today = setup.today;
    final assigned = draft.datingMethod == 'clinician-edd';
    return SetupFrame(
      setup,
      title: 'Which date should your timeline start from?',
      note: 'Selenya preserves the source instead of quietly treating every pregnancy as LMP-dated.',
      action: 'Build pregnancy timeline',
      onAction: draft.datingDate.isEmpty ? null : setup.next,
      onSkip: setup.next,
      children: [
        Choices(
          datingOptions,
          selected: draft.datingMethod,
          onSelect: (id) => setup.edit(() {
            draft.datingMethod = id;
            draft.datingDate = '';
          }),
        ),
        RowsCard(
          rows: [
            DateRow(
              title: datingDateLabel(draft.datingMethod),
              value: draft.datingDate,
              today: today,
              first: assigned ? today : addDays(today, -365 * 40),
              last: assigned ? addDays(today, 300) : today,
              onChanged: (date) => setup.edit(() {
                draft.datingDate = date;
                draft.dateConfidence = date.isEmpty ? 'unknown' : 'known';
              }),
            ),
          ],
        ),
        const NoticeCard(
          title: 'What this does not do',
          text: 'It does not confirm gestational age or replace prenatal care.',
        ),
      ],
    );
  }
}

class BabiesPage extends StatelessWidget {
  const BabiesPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'How many babies are you expecting?',
      action: 'Continue',
      onAction: setup.next,
      onSkip: setup.next,
      children: [
        Segments<int>(
          label: 'Number of babies',
          values: const {1: '1', 2: '2', 3: '3+'},
          selected: draft.numberOfBabies,
          onSelect: (count) => setup.edit(() => draft.numberOfBabies = count),
        ),
      ],
    );
  }
}

class TryingSincePage extends StatelessWidget {
  const TryingSincePage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final today = setup.today;
    return SetupFrame(
      setup,
      title: 'When did you start trying?',
      note: 'Optional. It is not used to label infertility.',
      action: 'Continue',
      onAction: setup.next,
      onSkip: setup.next,
      children: [
        RowsCard(
          rows: [
            DateRow(
              title: 'Month you started',
              empty: 'Choose a month',
              monthOnly: true,
              value: draft.tryingSince.isEmpty ? '' : '${draft.tryingSince}-01',
              today: today,
              first: addDays(today, -365 * 40),
              last: today,
              onChanged: (date) => setup.edit(
                () => draft.tryingSince = date.isEmpty
                    ? ''
                    : date.substring(0, 7),
              ),
            ),
          ],
        ),
        const NoticeCard(
          title: 'Evidence, not certainty',
          text: 'Ovulation tests can suggest an LH surge. A sustained temperature shift is retrospective. Neither confirms an exact ovulation day.',
        ),
      ],
    );
  }
}
