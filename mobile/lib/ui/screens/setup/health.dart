// What to track, and the questions about health and daily life. All but the
// first can be skipped.
import 'package:material_ui/material_ui.dart';

import '../../design/card.dart';
import '../../design/segments.dart';
import '../../design/tokens.dart';
import '../onboarding_model.dart';
import 'frame.dart';

/// A question with one card of answers that can be skipped.
class _Optional extends StatelessWidget {
  const _Optional(
    this.setup, {
    required this.title,
    required this.children,
    this.note,
  });
  final SetupContext setup;
  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SetupFrame(
    setup,
    title: title,
    note: note,
    action: 'Continue',
    onAction: setup.next,
    onSkip: setup.next,
    children: children,
  );
}

class AreasPage extends StatelessWidget {
  const AreasPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    final count = draft.trackingAreas.length;
    return SetupFrame(
      setup,
      title: 'What would you like to understand?',
      note: 'Choose as many as you want. This changes which questions appear next.',
      action: 'Continue',
      onAction: draft.trackingAreas.isEmpty ? null : setup.next,
      children: [
        Answers(
          trackingAreas,
          values: draft.trackingAreas,
          onChanged: (values) => setup.edit(() => draft.trackingAreas = values),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s4),
          child: Text(
            '$count ${count == 1 ? 'area' : 'areas'} selected. You can choose what Log shows later, in You under What you log.',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
      ],
    );
  }
}

class SymptomsPage extends StatelessWidget {
  const SymptomsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'What are you noticing today?',
    note: 'A baseline, not a diagnosis. Selenya only calls something a pattern after it repeats across cycles you track.',
    children: [
      Answers(
        symptomOptions,
        values: setup.draft.baselineSymptoms,
        exclusive: 'none',
        onChanged: (values) =>
            setup.edit(() => setup.draft.baselineSymptoms = values),
      ),
      const NoticeCard(
        title: 'Days you do not log',
        text:
            'An unlogged day is treated as missing, not as a symptom-free day.',
      ),
    ],
  );
}

class ConditionsPage extends StatelessWidget {
  const ConditionsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    return _Optional(
      setup,
      title: 'Have you been told you have any of these?',
      note: 'Choose diagnosed or clinician-discussed conditions only. Selenya will never infer one from these questions.',
      children: [
        Answers(
          conditionOptions,
          values: draft.conditions,
          onChanged: (values) => setup.edit(() => draft.conditions = values),
        ),
        if (draft.conditions.isNotEmpty)
          const NoticeCard(
            title: 'How this is used',
            text: 'Used to widen uncertainty and tailor caution, not as a diagnosis.',
          ),
      ],
    );
  }
}

class CycleSignalsPage extends StatelessWidget {
  const CycleSignalsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'Do any of these describe your cycle?',
    note: 'These answers can add safety prompts or make estimates more cautious. They never identify the cause.',
    children: [
      Answers(
        abnormalityOptions,
        values: setup.draft.abnormalities,
        exclusive: 'none',
        onChanged: (values) =>
            setup.edit(() => setup.draft.abnormalities = values),
      ),
      const NoticeCard(
        title: 'Seek urgent care for severe symptoms.',
        text: 'Sudden severe pelvic pain, fainting, trouble breathing, or very heavy bleeding with dizziness cannot be assessed in an app.',
      ),
    ],
  );
}

class OtherChangesPage extends StatelessWidget {
  const OtherChangesPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'Any other changes?',
    children: [
      Answers(
        hormonalSignalOptions,
        values: setup.draft.hormonalSignals,
        exclusive: 'none',
        onChanged: (values) =>
            setup.edit(() => setup.draft.hormonalSignals = values),
      ),
    ],
  );
}

class ImpactsPage extends StatelessWidget {
  const ImpactsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final draft = setup.draft;
    Widget impact(String name, String? value, ValueChanged<String> set) =>
        DesignCard(
          title: name,
          child: Segments<String>(
            label: name,
            onCard: true,
            values: {
              for (final option in impactOptions) option.id: option.label,
            },
            selected: value ?? '',
            onSelect: (id) => setup.edit(() => set(id)),
          ),
        );
    return _Optional(
      setup,
      title: 'Where does your cycle seem to show up?',
      note: 'These answers are not used to claim cause and effect.',
      children: [
        impact('Sleep', draft.sleepImpact, (id) => draft.sleepImpact = id),
        impact('Skin', draft.skinImpact, (id) => draft.skinImpact = id),
        impact(
          'Energy',
          draft.activityImpact,
          (id) => draft.activityImpact = id,
        ),
      ],
    );
  }
}

class MoodPage extends StatelessWidget {
  const MoodPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'Which mood or mental-health changes do you want to track?',
    children: [
      Answers(
        mentalHealthOptions,
        values: setup.draft.mentalHealthSignals,
        exclusive: 'none',
        onChanged: (values) =>
            setup.edit(() => setup.draft.mentalHealthSignals = values),
      ),
    ],
  );
}

class SexualPage extends StatelessWidget {
  const SexualPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'What are your sexual-wellbeing goals?',
    children: [
      Answers(
        sexualWellnessOptions,
        values: setup.draft.sexualWellnessGoals,
        exclusive: 'prefer-not',
        onChanged: (values) =>
            setup.edit(() => setup.draft.sexualWellnessGoals = values),
      ),
    ],
  );
}

class ActivityPage extends StatelessWidget {
  const ActivityPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'What does a typical day feel like?',
    note: 'This does not improve period prediction on its own.',
    children: [
      Choices(
        activityOptions,
        selected: setup.draft.activityLevel,
        onSelect: (id) => setup.edit(() => setup.draft.activityLevel = id),
      ),
    ],
  );
}

class WearablePage extends StatelessWidget {
  const WearablePage(this.setup, {super.key, required this.healthAvailable});
  final SetupContext setup;
  final bool healthAvailable;

  @override
  Widget build(BuildContext context) => _Optional(
    setup,
    title: 'Do you use a wearable?',
    children: [
      Choices(
        wearableOptions,
        selected: setup.draft.wearable,
        onSelect: (id) => setup.edit(() => setup.draft.wearable = id),
      ),
      if (healthAvailable)
        const NoticeCard(
          title: 'Permission comes later',
          text: 'Selenya explains the benefit before asking for health access.',
        ),
    ],
  );
}

class MeasurementsPage extends StatefulWidget {
  const MeasurementsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  State<MeasurementsPage> createState() => _MeasurementsPageState();
}

class _MeasurementsPageState extends State<MeasurementsPage> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final draft = setup.draft;
    return SetupFrame(
      setup,
      title: 'Would you like to add your height and weight?',
      note: 'Selenya does not pretend these make a calendar estimate precise.',
      action: 'Continue',
      onAction: () {
        final error = draft.measurementsError;
        error == null ? setup.next() : setState(() => _error = error);
      },
      onSkip: () {
        if (draft.measurementsError != null) {
          draft
            ..heightCm = ''
            ..weightKg = '';
        }
        setup.next();
      },
      children: [
        DesignCard(
          child: Column(
            spacing: Space.s12,
            children: [
              DraftField(
                label: 'Height, cm',
                hint: '165',
                digits: 6,
                decimals: true,
                initial: draft.heightCm,
                onChanged: (value) => draft.heightCm = value,
              ),
              DraftField(
                label: 'Weight, kg',
                hint: '65',
                digits: 6,
                decimals: true,
                initial: draft.weightKg,
                onChanged: (value) => draft.weightKg = value,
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

class SleepGoalsPage extends StatelessWidget {
  const SleepGoalsPage(this.setup, {super.key});
  final SetupContext setup;

  @override
  Widget build(BuildContext context) {
    final answer = switch (setup.draft.sleepImpact) {
      'yes' => 'Yes',
      'no' => 'No',
      'unsure' => 'Not sure yet',
      _ => 'Not answered',
    };
    return _Optional(
      setup,
      title: 'What would make sleep feel better?',
      note:
          'You said sleep impact is “$answer.” Choose any goals worth checking in on.',
      children: [
        Answers(
          sleepGoalOptions,
          values: setup.draft.sleepGoals,
          onChanged: (values) =>
              setup.edit(() => setup.draft.sleepGoals = values),
        ),
      ],
    );
  }
}
