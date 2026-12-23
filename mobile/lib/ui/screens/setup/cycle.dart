// Contraception and recent periods.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/dates.dart';
import '../../../domain/engine/cycle.dart' show addDays;
import '../../design/buttons.dart';
import '../../design/card.dart';
import '../../design/fields.dart';
import '../../design/rows.dart';
import '../../design/tokens.dart';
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
      setup,
      title: 'Are you using contraception now?',
      note: 'Some hormonal methods suppress ovulation or create withdrawal bleeding. That changes which predictions are responsible to show.',
      action: 'Continue',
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

class HormonalPage extends StatelessWidget {
  const HormonalPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => SetupFrame(
    setup,
    title: 'Your fertile-window estimate is paused',
    action: 'Continue',
    onAction: setup.next,
    children: const [
      NoticeCard(
        title: 'Fertility forecast paused',
        text: 'Selenya can track bleeding and medication adherence, but it will pause fertile-window estimates while this method makes them unreliable.',
      ),
    ],
  );
}

/// What an Apple Health import is doing, kept by the screen.
typedef HealthShortcut = ({bool busy, String? message, VoidCallback import});

class LastPeriodPage extends StatefulWidget {
  const LastPeriodPage(this.setup, {super.key, required this.health});
  final SetupContext setup;

  /// Null where Apple Health cannot be read.
  final HealthShortcut? health;

  @override
  State<LastPeriodPage> createState() => _LastPeriodPageState();
}

class _LastPeriodPageState extends State<LastPeriodPage> {
  /// The calendar keeps its own selection, so clearing starts a new one.
  var _cleared = 0;

  void _set(String date) => widget.setup.edit(() {
    widget.setup.draft.periodStarts[0] = date;
    if (date.isNotEmpty) widget.setup.draft.dateConfidence = 'known';
  });

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final draft = setup.draft;
    final value = draft.periodStarts[0];
    final locale = Localizations.localeOf(context).toString();
    return SetupFrame(
      setup,
      title: 'When did your last period start?',
      note:
          'A period start, not spotting. You can change it later in Calendar.',
      action: value.isEmpty
          ? 'Continue'
          : 'It was ${DateFormat.MMMMd(locale).format(dateOf(value))}',
      onAction: setup.next,
      skip: 'I don’t remember',
      onSkip: () {
        draft.dateConfidence = 'unknown';
        setup.next();
      },
      children: [
        DesignCard(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            children: [
              _Month(
                key: ValueKey((widget.health?.message, _cleared)),
                value: value,
                today: setup.today,
                onSelect: _set,
              ),
              if (value.isNotEmpty)
                PillButton(
                  'Clear date',
                  small: true,
                  look: ButtonLook.plain,
                  onTap: () {
                    _cleared++;
                    _set('');
                  },
                ),
            ],
          ),
        ),
        if (widget.health case final health?)
          DesignCard(
            title: 'Bring in period history from Apple Health',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                const Text(
                  'Selenya requests read-only access to menstrual-flow records, keeps their source attached, and never replaces a period date you entered yourself.',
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
                if (health.message case final message?)
                  Semantics(liveRegion: true, child: Text(message)),
              ],
            ),
          ),
      ],
    );
  }
}

/// A month to pick the day in: the calendar of the date picker, on the page.
class _Month extends StatelessWidget {
  const _Month({
    super.key,
    required this.value,
    required this.today,
    required this.onSelect,
  });
  final String value;
  final String today;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final ink = WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? p.period.onFill
          : states.contains(WidgetState.disabled)
          ? p.soft
          : p.ink,
    );
    final fill = WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? p.period.fill
          : Colors.transparent,
    );
    final earliest = _earliest(today);
    // An imported date may lie outside the span.
    final first = value.isNotEmpty && value.compareTo(earliest) < 0
        ? value
        : earliest;
    final last = value.compareTo(today) > 0 ? value : today;
    return Theme(
      data: theme.copyWith(
        datePickerTheme: theme.datePickerTheme.copyWith(
          dayStyle: TypeScale.number(17),
          weekdayStyle: TypeScale.label.copyWith(color: p.soft),
          dayForegroundColor: ink,
          dayBackgroundColor: fill,
          todayForegroundColor: ink,
          todayBackgroundColor: fill,
        ),
      ),
      // The grid has rows of a fixed height, as in the date picker.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Material(
          type: MaterialType.transparency,
          child: CalendarDatePicker(
            initialDate: value.isEmpty ? null : dateOf(value),
            firstDate: dateOf(first),
            lastDate: dateOf(last),
            currentDate: dateOf(today),
            onDateChanged: (date) => onSelect(isoDateOf(date)),
          ),
        ),
      ),
    );
  }
}

class EarlierPeriodsPage extends StatelessWidget {
  const EarlierPeriodsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'When did the periods before start?',
      note: 'Up to two more period starts. Fewer dates are completely fine.',
      action: 'Continue',
      onAction: setup.next,
      onSkip: setup.next,
      children: [
        RowsCard(
          rows: [
            for (final (index, label) in const [
              (1, 'One before'),
              (2, 'Two before'),
            ])
              DateRow(
                title: label,
                value: draft.periodStarts[index],
                today: setup.today,
                first: _earliest(setup.today),
                last: setup.today,
                onChanged: (date) => setup.edit(() {
                  draft.periodStarts[index] = date;
                  if (date.isNotEmpty) draft.dateConfidence = 'known';
                }),
              ),
          ],
        ),
      ],
    );
  }
}

class RegularityPage extends StatelessWidget {
  const RegularityPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'Are your cycles predictable?',
      action: 'Continue',
      onAction: setup.next,
      onSkip: setup.next,
      children: [
        Choices(
          regularityOptions,
          selected: draft.regularity,
          onSelect: (id) => setup.edit(() => draft.regularity = id),
        ),
      ],
    );
  }
}

class LengthsPage extends StatefulWidget {
  const LengthsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  State<LengthsPage> createState() => _LengthsPageState();
}

class _LengthsPageState extends State<LengthsPage> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'How long are your cycle and period, usually?',
      note: 'In days. Change them if you know yours.',
      action: 'Continue',
      onAction: () {
        final error = draft.cycleNumbersError;
        error == null ? setup.next() : setState(() => _error = error);
      },
      onSkip: () {
        if (draft.cycleNumbersError != null) {
          draft
            ..typicalCycleLength = '28'
            ..typicalPeriodLength = '5';
        }
        setup.next();
      },
      children: [
        DesignCard(
          child: Column(
            spacing: 14,
            children: [
              DraftField(
                label: 'Usual cycle, days',
                digits: 6,
                initial: draft.typicalCycleLength,
                onChanged: (value) => draft.typicalCycleLength = value,
              ),
              DraftField(
                label: 'Usual bleeding, days',
                digits: 6,
                initial: draft.typicalPeriodLength,
                onChanged: (value) => draft.typicalPeriodLength = value,
              ),
            ],
          ),
        ),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: NoticeCard(title: 'Please check', text: _error!),
          ),
      ],
    );
  }
}
