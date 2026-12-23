// The pages everybody gets first: welcome with consent, the goal and the year
// of birth.
import 'package:material_ui/material_ui.dart';

import '../../../domain/age.dart';
import '../../design/card.dart';
import '../../design/fields.dart';
import '../../design/glyphs.dart';
import '../../design/mark.dart';
import '../../design/opening.dart';
import '../../design/rows.dart';
import '../../design/tokens.dart';
import '../../design/wheel.dart';
import '../onboarding_model.dart';
import '../type_year.dart';
import 'frame.dart';

/// Says hello and asks for the one permission that everything else needs.
class WelcomePage extends StatelessWidget {
  const WelcomePage(this.setup, {super.key, required this.openPolicy});
  final SetupContext setup;
  final VoidCallback openPolicy;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return SetupFrame(
      first: true,
      above: const Padding(
        padding: EdgeInsets.only(top: Space.s32, bottom: Space.s8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OpeningPlace.mark(
            child: SelenyaMark(size: 88, label: 'Selenya'),
          ),
        ),
      ),
      title: 'Welcome to Selenya',
      note:
          'Your records stay on this phone unless you choose to share or '
          'export them.',
      action: 'Get started',
      onAction: draft.privacyAccepted ? setup.next : null,
      children: [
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
    Widget tile(int index) {
      final option = goalOptions[index];
      return GoalTile(
        option.label,
        glyph: _glyphs[option.id]!,
        selected: draft.goal == option.id,
        dimmed: draft.goal != null && draft.goal != option.id,
        onTap: () => setup.edit(() => draft.goal = option.id),
      );
    }

    return SetupFrame(
      title: 'What should Selenya follow?',
      note: 'You can switch later without losing your history.',
      action: 'Continue',
      onAction: draft.goal == null ? null : setup.next,
      children: TypeScale.isLarge(context)
          ? [for (var i = 0; i < 4; i++) tile(i)]
          : [
              for (final i in const [0, 2])
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.gap,
                    children: [
                      Expanded(child: tile(i)),
                      Expanded(child: tile(i + 1)),
                    ],
                  ),
                ),
            ],
    );
  }
}

class BirthYearPage extends StatefulWidget {
  const BirthYearPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  State<BirthYearPage> createState() => _BirthYearPageState();
}

class _BirthYearPageState extends State<BirthYearPage> {
  /// Null until the person moves the wheel or taps a year.
  late int? _born = int.tryParse(widget.setup.draft.birthYear);

  void _choose(int? born) => setState(() {
    _born = born;
    widget.setup.draft.birthYear = validBirthYear(born, widget.setup.year)
        ? '$born'
        : '';
  });

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final valid = validBirthYear(_born, setup.year);
    return SetupFrame(
      title: 'What year were you born?',
      note: 'Cycles can change with age.',
      action: 'Continue',
      notice: switch (_born) {
        null => null,
        final born when certainlyAdult(born, setup.year) => null,
        final born =>
          birthYearProblem(born, setup.year) ??
              'Regional or guardian requirements may also apply.',
      },
      onAction: valid ? setup.next : null,
      children: [
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s12,
            children: [
              NumberWheel(
                first: setup.year - oldestAge,
                last: setup.year,
                value: _born,
                prompt: 'Choose a year',
                label: 'Year of birth',
                onChanged: _choose,
                onPrompt: () => _choose(null),
              ),
              TypeYearButton(year: setup.year, onYear: _choose),
            ],
          ),
        ),
      ],
    );
  }
}
