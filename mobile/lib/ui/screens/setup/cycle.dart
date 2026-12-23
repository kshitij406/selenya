// The questions behind the first estimate.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/dates.dart';
import '../../../domain/engine/cycle.dart' show addDays;
import '../../design/buttons.dart';
import '../../design/card.dart';
import '../../design/fields.dart';
import '../../design/glyphs.dart';
import '../../design/month_picker.dart';
import '../../design/rows.dart';
import '../../design/tokens.dart';
import '../../design/wheel.dart';
import '../onboarding_model.dart';
import 'frame.dart';

/// The same span the date picker for a period start offers.
String _earliest(String today) => addDays(today, -365 * 40);

class ContraceptionPage extends StatelessWidget {
  const ContraceptionPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      title: 'Are you using contraception now?',
      note: 'Some hormonal methods suppress ovulation or create withdrawal bleeding. That changes which predictions are responsible to show.',
      action: 'Continue',
      notice: draft.hormonal
          ? 'Selenya can track bleeding and medication adherence, but it will pause fertile-window estimates while this method makes them unreliable.'
          : null,
      onAction: draft.contraception == 'unknown' ? null : setup.next,
      onSkip: () {
        draft.contraception = 'prefer-not-to-say';
        setup.next();
      },
      children: [
        Choices(
          contraceptionOptions,
          selected: draft.contraception,
          onSelect: (id) => setup.edit(() => draft.contraception = id),
        ),
      ],
    );
  }
}

/// What an Apple Health import is doing, kept by the screen.
typedef HealthShortcut = ({bool busy, String? message, VoidCallback import});

class LastPeriodPage extends StatelessWidget {
  const LastPeriodPage(this.setup, {super.key, required this.health});
  final SetupContext setup;

  /// Null where Apple Health cannot be read.
  final HealthShortcut? health;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final value = draft.periodStarts.firstOrNull;
    final locale = Localizations.localeOf(context).toString();
    return SetupFrame(
      title: 'When did your last period start?',
      note:
          'A period start, not spotting. You can change it later in Calendar.',
      action: value == null
          ? 'Continue'
          : 'It was ${DateFormat.MMMMd(locale).format(dateOf(value))}',
      onAction: value == null ? null : setup.next,
      skip: 'I don’t remember',
      onSkip: () {
        draft.periodStarts = [];
        setup.next();
      },
      children: [
        DesignCard(
          child: MonthPicker(
            value: value,
            today: setup.today,
            first: _earliest(setup.today),
            onSelect: (date) => setup.edit(
              () => draft.periodStarts = [
                date,
                for (final other in draft.periodStarts.skip(1))
                  if (other != date) other,
              ],
            ),
          ),
        ),
        if (health case final health?)
          DesignCard(
            title: 'Bring in period history from Apple Health',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s8,
              children: [
                Text(
                  health.message ?? 'Read only. A date you entered yourself is never replaced.',
                ),
                PillButton(
                  health.busy
                      ? 'Checking Apple Health…'
                      : draft.healthImportAttempted
                      ? 'Import again'
                      : 'Import from Apple Health',
                  small: true,
                  look: ButtonLook.plain,
                  onTap: health.busy ? null : health.import,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class CycleLengthPage extends StatelessWidget {
  const CycleLengthPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      title: 'How long is your cycle, usually?',
      note: 'From the first day of one period to the day before the next.',
      action: 'Continue',
      onAction: setup.next,
      skip: 'Not sure',
      onSkip: () {
        draft.cycleLength = usualCycleLength;
        setup.next();
      },
      children: [
        DesignCard(
          child: NumberWheel(
            first: 15,
            last: 180,
            value: draft.cycleLength,
            unit: 'days',
            label: 'Usual cycle length',
            onChanged: (days) => draft.cycleLength = days,
          ),
        ),
        RowsCard(
          rows: [
            SwitchRow(
              title: 'Often unpredictable',
              text: 'Shows wider ranges.',
              glyph: Glyphs.graphs,
              on: draft.regularity == 'irregular',
              onChanged: (on) => setup.edit(
                () => draft.regularity = on ? 'irregular' : 'unsure',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ConditionsPage extends StatelessWidget {
  const ConditionsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      title: 'Have you been told you have any of these?',
      note: 'Used to widen uncertainty and tailor caution, not as a diagnosis.',
      action: 'Continue',
      onAction: draft.conditions.isEmpty ? null : setup.next,
      skip: 'None of these',
      onSkip: () {
        draft.conditions = [];
        setup.next();
      },
      children: [
        RowsCard(
          rows: [
            for (final option in estimateConditions)
              CheckRow(
                title: option.label,
                selected: draft.conditions.contains(option.id),
                onTap: () => setup.edit(
                  () => draft.conditions = toggleAnswer(
                    draft.conditions,
                    option.id,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class PregnancyDatePage extends StatelessWidget {
  const PregnancyDatePage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final today = setup.today;
    final assigned = draft.datingMethod == 'clinician-edd';
    return SetupFrame(
      title: 'Which date should your timeline start from?',
      note: 'It does not confirm gestational age or replace prenatal care.',
      action: 'Continue',
      onAction: draft.datingDate.isEmpty ? null : setup.next,
      onSkip: () {
        draft.datingDate = '';
        setup.next();
      },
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
              onChanged: (date) => setup.edit(() => draft.datingDate = date),
            ),
          ],
        ),
      ],
    );
  }
}
