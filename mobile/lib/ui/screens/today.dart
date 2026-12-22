import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/content/pregnancy_guide.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/engine/safety.dart';
import '../../domain/widget_snapshot.dart';
import '../components/basics.dart';
import '../components/date_strip.dart';
import '../components/icons.dart';
import '../components/safety_banner.dart';
import '../theme.dart';
import 'log_sheet.dart';
import 'today_hero.dart';
import 'today_model.dart';

const disclaimerText =
    'Selenya is not a medical device. Predictions are estimates and are not contraception.';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, this.scroll});
  final ScrollController? scroll;
  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  late ISODate _date = ref.read(todayProvider);

  void _select(ISODate date) => setState(() => _date = date);

  void _publishWidget(TodayModel model, ISODate today) {
    if (_date != today) return;
    final now = ref.read(clockProvider)();
    unawaited(
      ref
          .read(widgetServiceProvider)
          .publish(
            model.goal == 'pregnancy'
                ? pregnancyWidgetSnapshot(model.pregnancy, now)
                : cycleWidgetSnapshot(model.prediction, today, now),
          )
          .onError<Object>((_, _) {}),
    );
  }

  void _open(TodayModel model, InsightAction action) => switch (action) {
    InsightAction.cycle => context.push(Routes.cycleReport),
    InsightAction.ttc => context.push(Routes.ttc),
    InsightAction.symptoms => openLogSheet(
      context,
      _date,
      focus: TrackerFocus.symptoms,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final profile = ref.watch(profileProvider).value;
    final settings = ref.watch(settingsProvider).value;
    if (logs == null || profile == null || settings == null) {
      return const LoadingPage(label: 'Loading today');
    }
    final model = TodayModel(
      date: _date,
      logs: logs,
      profile: profile,
      settings: settings,
    );
    _publishWidget(model, today);
    final pregnancyMode = model.goal == 'pregnancy';
    final gutter = AppLayout.gutter(context);

    Widget inset(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    );

    return SingleChildScrollView(
      controller: widget.scroll,
      padding: EdgeInsets.only(
        top: 12 + MediaQuery.paddingOf(context).top,
        bottom: 38,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: pregnancyMode ? 20 : 14,
        children: [
          inset(_header(today)),
          inset(
            DateStrip(
              selectedDate: _date,
              today: today,
              prediction: model.prediction,
              loggedDates: {
                for (final log in logs)
                  if (log.flow != null) log.date,
              },
              onSelect: _select,
            ),
          ),
          if (pregnancyMode)
            ..._pregnancy(model, inset)
          else
            ..._cycle(model, inset),
          inset(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                disclaimerText,
                textAlign: TextAlign.center,
                style: AppText.sans(10.5, color: AppColors.ink500, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _cycle(TodayModel model, Widget Function(Widget) inset) {
    final partner = ref.watch(partnerViewProvider);
    final hero = model.hero;
    void openMain() =>
        context.push(model.goal == 'ttc' ? Routes.ttc : Routes.cycleReport);
    final peri = model.goal == 'peri';
    return [
      if (partner.active) inset(PartnerNotice(label: partner.label)),
      if (model.safety.urgency != SafetyUrgency.none)
        inset(SafetyBanner(model.safety)),
      Semantics(
        container: true,
        label: 'Swipe sideways for another day.',
        child: DaySwipe(
          onMove: (days) => _select(addDays(_date, days)),
          child: TodayHero(
            style: HeroStyle.of(hero.tone),
            eyebrow: hero.eyebrow,
            title: hero.title,
            body: hero.body,
            action: model.estimate ?? 'What’s important today? Learn more',
            onAction: openMain,
          ),
        ),
      ),
      inset(_quickActions(model.log)),
      _insightRail([
        for (final insight in model.insights(_locale))
          _InsightTile(insight, onTap: () => _open(model, insight.action)),
      ]),
      inset(_basisCard(model, openMain)),
      if (model.daysLate > 0) inset(_lateCard(model.daysLate)),
      if (peri) inset(_periCard(model.periScore)),
      inset(
        _readingCard(
          label: model.fertileSoon
              ? 'Understand your fertile window'
              : peri
              ? 'Understand midlife changes'
              : 'For this part of your cycle',
          text: model.fertileSoon
              ? 'Spot the signals that can add context to a calendar estimate.'
              : peri
              ? 'Track changes month to month without turning a pattern into a diagnosis.'
              : 'Learn what may be changing, and what can vary from person to person.',
          link: 'Explore the guide',
          onTap: () => context.push(
            Routes.article(
              model.fertileSoon
                  ? 'fertile-window'
                  : peri
                  ? 'peri-what-is'
                  : 'cycle-phases',
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _pregnancy(TodayModel model, Widget Function(Widget) inset) {
    final pregnancy = model.pregnancy;
    final signals = loggedSignals(model.log);
    void openDetail() => pregnancy != null
        ? context.push(Routes.pregnancy)
        : context.go(Routes.settings);
    return [
      if (pregnancy != null)
        TodayHero(
          style: HeroStyle.pregnancy,
          figure: const GrowthMark(),
          minHeight: 380,
          eyebrow: 'Your pregnancy',
          title: '${pregnancy.week} weeks, ${pregnancy.dayOfWeek} days',
          body:
              'Trimester ${pregnancy.trimester} · ${pregnancy.daysRemaining} days to '
              '${pregnancy.dating.provisional ? 'your estimated due date' : 'your due date'}',
          footnote:
              'Based on ${pregnancyDatingLabels[pregnancy.dating.method]} · '
              '${pregnancyDatingStatus(pregnancy.dating)}',
          action: 'Due ${pregnancy.estimatedDueDate}',
          onAction: openDetail,
        )
      else
        inset(
          AppCard(
            child: Text(
              'Add or check your pregnancy dating source in Settings to see pregnancy progress.',
              style: AppText.sans(13, color: AppColors.ink650, height: 1.55),
            ),
          ),
        ),
      inset(_quickActions(model.log)),
      _insightRail([
        _InsightTile((
          eyebrow: 'Pregnancy timeline',
          value: pregnancy == null
              ? 'Needs dating'
              : 'Week ${pregnancy.week} + ${pregnancy.dayOfWeek}',
          detail: pregnancy == null
              ? 'Add a dating source in settings'
              : 'Trimester ${pregnancy.trimester}, from your selected dating source',
          tone: InsightTone.blue,
          action: InsightAction.cycle,
        ), onTap: openDetail),
        _InsightTile((
          eyebrow: pregnancy?.dating.provisional ?? false
              ? 'Estimated due date'
              : 'Due date',
          value: pregnancy == null
              ? 'Not set'
              : formatShort(pregnancy.estimatedDueDate, _locale),
          detail: pregnancy == null
              ? 'No pregnancy date is currently stored'
              : 'Based on ${pregnancyDatingLabels[pregnancy.dating.method]}',
          tone: InsightTone.teal,
          action: InsightAction.cycle,
        ), onTap: openDetail),
        _InsightTile((
          eyebrow: 'Your daily log',
          value: signals.count > 0 ? '${signals.count} logged' : 'Nothing yet',
          detail: signals.detail,
          tone: InsightTone.rose,
          action: InsightAction.symptoms,
        ), onTap: () => _open(model, InsightAction.symptoms)),
      ]),
      if (pregnancy != null)
        inset(
          _readingCard(
            label: 'What to expect at ${pregnancy.week} weeks',
            text:
                pregnancyWeeks.elementAtOrNull(pregnancy.week) ??
                'Growing steadily, one quiet day at a time.',
            link: 'Open the week guide',
            onTap: openDetail,
          ),
        ),
    ];
  }

  String get _locale => Localizations.localeOf(context).toString();

  Widget _header(ISODate today) {
    final relative = switch (daysBetween(today, _date)) {
      0 => 'Today',
      -1 => 'Yesterday',
      1 => 'Tomorrow',
      _ => DateFormat.EEEE(_locale).format(dateOf(_date)),
    };
    return Row(
      children: [
        Pressable(
          label: 'Open settings',
          scale: 0.94,
          onTap: () => context.go(Routes.settings),
          child: const BrandTile(),
        ),
        Expanded(
          child: MergeSemantics(
            child: Column(
              spacing: 4,
              children: [
                Text(
                  relative.toUpperCase(),
                  semanticsLabel: relative,
                  style: AppText.sans(
                    9,
                    weight: 800,
                    color: AppColors.ink500,
                    tracking: 0.12,
                    height: 1.08,
                  ),
                ),
                Text(
                  DateFormat.MMMMd(_locale).format(dateOf(_date)),
                  textAlign: TextAlign.center,
                  style: AppText.display(
                    19,
                    color: AppColors.ink900,
                    tracking: -0.025,
                  ),
                ),
              ],
            ),
          ),
        ),
        Pressable(
          label: 'Open calendar',
          scale: 0.94,
          onTap: () => openCalendar(context),
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xA6FFFDF9),
              border: Border.all(color: AppColors.lineSoft),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const LineIcon(
              IconPaths.calendar,
              strokeWidth: 1.5,
              color: AppColors.ink800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickActions(DailyLog? log) {
    final recordedFlow = log?.flow != null;
    void open(TrackerFocus focus) => openLogSheet(context, _date, focus: focus);
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 14, 5, 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(
            child: _QuickAction(
              label: recordedFlow ? 'Edit period' : 'Log period',
              icons: const [IconPaths.drop, IconPaths.pencil],
              primary: true,
              recorded: recordedFlow,
              onTap: () => open(TrackerFocus.flow),
            ),
          ),
          Expanded(
            child: _QuickAction(
              label: 'Symptoms',
              icons: const [IconPaths.plus],
              recorded: log?.symptoms?.isNotEmpty ?? false,
              onTap: () => open(TrackerFocus.symptoms),
            ),
          ),
          Expanded(
            child: _QuickAction(
              label: 'Sex',
              icons: const [IconPaths.heart],
              recorded:
                  (log?.intimacyEvents?.isNotEmpty ?? false) ||
                  (log?.sex?.isNotEmpty ?? false),
              onTap: () => open(TrackerFocus.intimacy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _insightRail(List<Widget> tiles) {
    final gutter = AppLayout.gutter(context);
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 9,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 5, gutter, 0),
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: 'My daily insights',
                children: [
                  TextSpan(
                    text:
                        ' · ${_date == today ? 'Today' : formatShort(_date, _locale)}',
                    style: const TextStyle(color: AppColors.ink500),
                  ),
                ],
              ),
              style: AppText.display(21, tracking: -0.02),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 6),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: tiles,
            ),
          ),
        ),
      ],
    );
  }

  Widget _basisCard(TodayModel model, VoidCallback onTap) {
    final mode = model.context.evidenceMode;
    final (ink, fill) = switch (mode) {
      PredictionEvidenceMode.suppressed => (
        AppColors.rose700,
        AppColors.rose100,
      ),
      PredictionEvidenceMode.insufficient ||
      PredictionEvidenceMode.baselineCalendar => (
        const Color(0xFF8C641F),
        AppColors.yellow100,
      ),
      _ => (AppColors.teal700, AppColors.teal100),
    };
    final window = model.diagnostics.periodWindow;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xC2FFFDF9),
          border: Border.all(color: AppColors.lineSoft),
          borderRadius: BorderRadius.circular(19),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B4B2D32),
              offset: Offset(0, 9),
              blurRadius: 24,
            ),
          ],
        ),
        child: Row(
          spacing: 11,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 39,
                height: 39,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  mode == PredictionEvidenceMode.suppressed ? ', ' : '±',
                  textScaler: TextScaler.noScaling,
                  style: AppText.display(
                    18,
                    weight: 400,
                    color: ink,
                    tracking: 0,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'PREDICTION BASIS',
                    semanticsLabel: 'Prediction basis',
                    style: AppText.sans(
                      8,
                      weight: 900,
                      color: AppColors.ink500,
                      tracking: 0.1,
                    ),
                  ),
                  Text(
                    model.predictionBasis,
                    style: AppText.sans(11, weight: 700, height: 1.3),
                  ),
                  if (model.context.reasons.firstOrNull case final reason?)
                    Text(
                      reason.message,
                      style: AppText.sans(
                        8.5,
                        color: AppColors.ink500,
                        height: 1.35,
                      ),
                    ),
                  if (window != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        'Current estimated range ${window.start}–${window.end}',
                        style: AppText.sans(
                          8,
                          weight: 750,
                          color: AppColors.teal700,
                          height: 1.35,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ExcludeSemantics(
              child: Text(
                '›',
                textScaler: TextScaler.noScaling,
                style: AppText.sans(24, color: AppColors.ink300),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lateCard(int daysLate) => AppCard(
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xD6F1E7DC), Color(0xEBFFFDF9)],
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 13,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.paper200,
            ),
            child: Text(
              'i',
              textScaler: TextScaler.noScaling,
              style: AppText.display(
                16,
                color: AppColors.ink650,
                tracking: 0,
                style: FontStyle.italic,
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                'A late estimate is not a diagnosis',
                style: AppText.sans(14, weight: 700, height: 1.45),
              ),
              Text(
                'This date is $daysLate ${daysLate == 1 ? 'day' : 'days'} beyond the upper end of the displayed estimate. '
                'Cycles shift for many reasons. If pregnancy is possible, follow your test instructions.',
                style: AppText.sans(12, color: AppColors.ink500, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _periCard(int score) => AppCard(
    onTap: () => context.push(Routes.perimenopause),
    child: Row(
      spacing: 16,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              const SectionLabel('Your monthly symptom summary'),
              Text(
                score == 0
                    ? 'Ready for your first check-in'
                    : 'Your recent pattern is ready to review',
                style: AppText.display(19, tracking: 0),
              ),
              Text(
                'Calculated only from symptoms you chose to record',
                style: AppText.sans(10, color: AppColors.ink500, height: 1.35),
              ),
            ],
          ),
        ),
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.yellow100,
            border: Border.all(color: const Color(0x33D49A2D)),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$score',
                  style: AppText.display(
                    29,
                    color: const Color(0xFF74521A),
                    tracking: 0,
                    height: 0.9,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'OF 100',
                  semanticsLabel: 'of 100',
                  style: AppText.sans(
                    7,
                    weight: 800,
                    color: const Color(0xFF74521A),
                    tracking: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _readingCard({
    required String label,
    required String text,
    required String link,
    required VoidCallback onTap,
  }) => AppCard(
    onTap: onTap,
    padding: const EdgeInsets.all(20),
    gradient: const RadialGradient(
      center: Alignment(1, -1),
      radius: 1,
      colors: [Color(0xFFFDEDE8), Color(0xFFFFFEFB)],
      stops: [0, 0.75],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label),
        const SizedBox(height: 10),
        Text(
          text,
          style: AppText.display(
            21,
            weight: 400,
            color: AppColors.ink900,
            tracking: 0,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '${link.toUpperCase()}  ↗',
          semanticsLabel: link,
          style: AppText.sans(
            9,
            weight: 800,
            color: AppColors.rose700,
            tracking: 0.08,
          ),
        ),
      ],
    ),
  );
}

class _InsightTile extends StatelessWidget {
  const _InsightTile(this.insight, {required this.onTap});
  final DailyInsight insight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, line) = switch (insight.tone) {
      InsightTone.rose => (AppColors.rose100, const Color(0x4DD64B68)),
      InsightTone.teal => (AppColors.teal100, const Color(0x4D2F8584)),
      InsightTone.blue => (const Color(0xFFE5EAFF), const Color(0x4D5C70D0)),
    };
    // Wider with large text, so words are not cut in the middle.
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 165 * scale.clamp(1, 1.8),
        constraints: const BoxConstraints(minHeight: 166),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0E4B2D32),
              offset: Offset(0, 9),
              blurRadius: 22,
            ),
          ],
        ),
        child: Stack(
          children: [
            const Positioned(
              top: -38,
              right: -32,
              child: SizedBox.square(
                dimension: 88,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x4AFFFFFF),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 13, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 22),
                    child: Text(
                      insight.eyebrow.toUpperCase(),
                      semanticsLabel: insight.eyebrow,
                      style: AppText.sans(
                        9,
                        weight: 850,
                        color: AppColors.ink650,
                        tracking: 0.085,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    insight.value,
                    style: AppText.display(
                      20.6,
                      weight: 550,
                      color: AppColors.ink900,
                      height: 1,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 11),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 4,
                    children: [
                      Expanded(
                        child: Text(
                          insight.detail,
                          style: AppText.sans(
                            9.25,
                            weight: 600,
                            color: AppColors.ink650,
                            height: 1.35,
                          ),
                        ),
                      ),
                      ExcludeSemantics(
                        child: Container(
                          width: 17,
                          height: 17,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x5CFFFFFF),
                          ),
                          child: Text(
                            '›',
                            textScaler: TextScaler.noScaling,
                            style: AppText.display(
                              14,
                              weight: 400,
                              color: AppColors.ink650,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icons,
    required this.onTap,
    required this.recorded,
    this.primary = false,
  });
  final String label;
  final List<String> icons;
  final VoidCallback onTap;
  final bool recorded;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = primary
        ? (AppColors.rose600, const Color(0xFFFFFFFF))
        : recorded
        ? (AppColors.teal100, AppColors.teal700)
        : (const Color(0xC2FFFDF9), AppColors.ink500);
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      label: recorded && !primary ? '$label, recorded' : label,
      excludeChildSemantics: true,
      child: Column(
        spacing: 8,
        children: [
          Stack(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: Border.all(
                    color: primary
                        ? const Color(0x57FFFFFF)
                        : const Color(0xD1FFFFFF),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primary
                          ? const Color(0x3DC9405E)
                          : const Color(0x124B2D32),
                      offset: const Offset(0, 12),
                      blurRadius: 26,
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final icon in icons)
                      LineIcon(
                        icon,
                        size: 37,
                        box: 40,
                        strokeWidth: 1.8,
                        color: ink,
                      ),
                  ],
                ),
              ),
              if (recorded)
                Positioned(
                  right: 3,
                  bottom: 5,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.teal600,
                      border: Border.all(color: AppColors.paper100, width: 3),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.sans(
              12,
              weight: 750,
              color: AppColors.ink650,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown on a phone that holds someone else's shared data.
class PartnerNotice extends StatelessWidget {
  const PartnerNotice({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => AppCard(
    color: const Color(0xFFFBF2E1),
    borderColor: const Color(0x47D49A2D),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          'Viewing $label cycle · read-only',
          style: AppText.display(16, weight: 600, tracking: 0),
        ),
        Text(
          'Logging happens on their device. Partner sharing is not available in this version, so new entries from their device will not appear here.',
          style: AppText.sans(14, color: AppColors.ink800, height: 1.4),
        ),
      ],
    ),
  );
}
