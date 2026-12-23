// The last page: the ring, drawn once from the answers. Summary opens with the
// same ring in the same card.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/daily_log.dart';
import '../../../domain/dates.dart';
import '../../../domain/health_profile.dart';
import '../../design/card.dart';
import '../../design/cycle_ring.dart';
import '../../design/mark.dart';
import '../../design/summary_model.dart';
import '../../design/summary_screen.dart' show ringCentre;
import '../../design/tokens.dart';
import '../../design/week_ring.dart';
import 'frame.dart';

class RingPage extends StatefulWidget {
  const RingPage(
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
  State<RingPage> createState() => _RingPageState();
}

class _RingPageState extends State<RingPage>
    with SingleTickerProviderStateMixin {
  late final _drawing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// What Summary will work out from the same answers.
  late final SummaryModel _model = () {
    final draft = widget.setup.draft;
    final now = '${widget.setup.today}T12:00:00.000Z';
    return SummaryModel(
      today: widget.setup.today,
      logs: [
        for (final date in draft.startsToLog)
          DailyLog.empty(date).copyWith({'flow': 'medium'}),
      ],
      profile: normalizeHealthProfile(
        draft.profile(year: widget.setup.year, now: now),
        now,
      ),
      settings: draft.settings,
    );
  }();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _drawing.value = 1;
    } else if (_drawing.isDismissed) {
      _drawing.forward();
    }
  }

  @override
  void dispose() {
    _drawing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SetupFrame(
    title: 'You are ready to start',
    note: 'Estimates start uncertain and learn from your logs and period history.',
    action: widget.saving ? 'Saving…' : 'Open Selenya',
    onAction: widget.saving ? null : widget.finish,
    error: widget.error,
    children: [
      DesignCard(child: _ring(context)),
      const NoticeCard(
        title: 'I’ll use estimates as context, not contraception or diagnosis.',
        text: 'Predictions can be wrong, especially with irregular cycles, hormonal contraception, postpartum changes, or limited data.',
      ),
    ],
  );

  Widget _ring(BuildContext context) {
    if (widget.setup.draft.goal == 'pregnancy') {
      final pregnancy = _model.model.pregnancy;
      return pregnancy == null
          ? const Center(child: SelenyaMark(size: 120))
          : WeekRing(
              weeks: pregnancy.week,
              entrance: _drawing,
              centre: WeekRingCentre(
                value: '${pregnancy.week}',
                unit: pregnancy.week == 1 ? 'week' : 'weeks',
                note: 'Estimated',
              ),
            );
    }
    final locale = Localizations.localeOf(context).toString();
    final day = _model.todayIndex;
    return RingHero(
      child: CycleRing(
        days: _model.days,
        slots: _model.slots,
        selected: day,
        onSelected: (_) {},
        still: true,
        dateOf: (day) =>
            DateFormat.MMMMd(locale).format(dateOf(_model.dateAt(day))),
        centre: ringCentre(_model, day, (date) => formatShort(date, locale)),
        entrance: _drawing,
      ),
    );
  }
}
