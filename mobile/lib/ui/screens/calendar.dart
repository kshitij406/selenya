import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/log_draft.dart';
import '../../domain/setting_keys.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../theme.dart';
import 'today_hero.dart' show paintDashedOval;

enum DayMark { none, period, predicted, fertile, ovulation }

/// Days shown as the predicted period.
const _predictedPeriodDays = 5;

/// What the calendar draws on a day. A logged period always wins.
DayMark dayMark(ISODate date, Set<ISODate> logged, Prediction? prediction) {
  if (logged.contains(date)) return DayMark.period;
  final day = toEpochDay(date);
  if (prediction?.nextPeriodStart case final next?) {
    final start = toEpochDay(next);
    if (day >= start && day < start + _predictedPeriodDays) {
      return DayMark.predicted;
    }
  }
  final window = prediction?.fertileWindow;
  if (window == null) return DayMark.none;
  if (prediction!.ovulationDate == date) return DayMark.ovulation;
  return day >= toEpochDay(window.start) && day <= toEpochDay(window.end)
      ? DayMark.fertile
      : DayMark.none;
}

/// Months counted from year 0, so they can be compared and stepped through.
int _monthIndex(ISODate date) {
  final day = dateOf(date);
  return day.year * 12 + day.month - 1;
}

DateTime _monthStart(int index) => DateTime(index ~/ 12, index % 12 + 1);
int _daysIn(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// A scrolling calendar. Returns the day the user picked, if any.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static const _monthsBack = 60;
  static const _monthsAhead = 24;
  static const _weekdayRow = 28.0;

  final _scroll = ScrollController();
  late final int _todayMonth = _monthIndex(ref.read(todayProvider));

  /// The month at scroll offset 0. Earlier months grow upwards from it, so
  /// adding them never moves what is on screen.
  late int _anchor = _todayMonth;
  late int _visible = _todayMonth;
  late int _pickerYear = _todayMonth ~/ 12;
  bool _picking = false;
  bool _editing = false;
  double _titleHeight = 35;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateVisibleMonth);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double _monthHeight(int index) {
    final month = _monthStart(index);
    final rows = ((month.weekday - 1 + _daysIn(month)) / 7).ceil();
    return _titleHeight + rows * 44 + (rows - 1) * 7 + 14;
  }

  /// The month near the middle of the screen names the header.
  void _updateVisibleMonth() {
    if (!_scroll.hasClients) return;
    var offset = _scroll.offset + _scroll.position.viewportDimension * 0.46;
    var index = _anchor;
    while (offset < 0) {
      index--;
      offset += _monthHeight(index);
    }
    while (offset >= _monthHeight(index)) {
      offset -= _monthHeight(index);
      index++;
    }
    if (index != _visible) setState(() => _visible = index);
  }

  void _jumpTo(int index) {
    setState(() {
      _anchor = index;
      _visible = index;
      _picking = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _goToday() {
    if (_picking || _anchor != _todayMonth) return _jumpTo(_todayMonth);
    MediaQuery.disableAnimationsOf(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 420),
            curve: AppMotion.easeOut,
          );
  }

  Future<void> _pick(ISODate date) async {
    if (!_editing) return Navigator.of(context).pop(date);
    final store = ref.read(storeProvider);
    await trySave(context, () async {
      final next = togglePeriodDay(await store.dailyLog(date), date);
      next == null
          ? await store.deleteDailyLog(date)
          : await store.putDailyLog(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value ?? const [];
    final settings = ref.watch(settingsProvider).value ?? const {};
    final baseline = num.tryParse(settings[SK.cycleLength] ?? '');
    final prediction = predict(
      EngineInput(
        periodStarts: periodStartsFromLogs(logs),
        ovulations: ovulationsFromLogs(logs),
        today: today,
      ),
      EngineOptions(baselineCycleLength: baseline == 0 ? null : baseline),
    );
    final logged = {
      for (final log in logs)
        if (log.flow != null) log.date,
    };
    final locale = Localizations.localeOf(context).toString();
    _titleHeight = 18 + MediaQuery.textScalerOf(context).scale(17);

    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _head(locale),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  // Leaves room for the days when the text is very large.
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: _tools(),
                  ),
                ),
              ),
              Expanded(
                child: _picking
                    ? _YearPicker(
                        year: _pickerYear,
                        logged: logged,
                        locale: locale,
                        onYear: (year) => setState(() => _pickerYear = year),
                        onMonth: (month) =>
                            _jumpTo(_pickerYear * 12 + month - 1),
                      )
                    : Column(
                        children: [
                          const _WeekdayRow(height: _weekdayRow),
                          Expanded(
                            child: _months(today, logged, prediction, locale),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _months(
    ISODate today,
    Set<ISODate> logged,
    Prediction prediction,
    String locale,
  ) {
    final first = _todayMonth - _monthsBack;
    final last = _todayMonth + _monthsAhead;
    const centre = ValueKey('anchor');
    Widget month(int index) => _Month(
      start: _monthStart(index),
      titleHeight: _titleHeight,
      today: today,
      logged: logged,
      prediction: prediction,
      locale: locale,
      editing: _editing,
      onPick: _pick,
    );
    Widget list(int count, int Function(int position) indexAt, [Key? key]) =>
        SliverPadding(
          key: key,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverVariedExtentList.builder(
            itemCount: count < 0 ? 0 : count,
            itemExtentBuilder: (position, _) =>
                position < count ? _monthHeight(indexAt(position)) : null,
            itemBuilder: (_, position) => month(indexAt(position)),
          ),
        );
    return CustomScrollView(
      controller: _scroll,
      center: centre,
      slivers: [
        list(_anchor - first, (position) => _anchor - 1 - position),
        list(
          (last < _anchor ? _anchor : last) - _anchor + 1,
          (position) => _anchor + position,
          centre,
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: 28 + MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }

  Widget _head(String locale) {
    final month = _monthStart(_visible);
    final title = _picking
        ? '$_pickerYear'
        : monthLabel(month.year, month.month, locale);
    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.fromLTRB(17, 10, 17, 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lineMedium)),
      ),
      child: Row(
        spacing: 12,
        children: [
          BackSquare(onTap: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Pressable(
              label: title,
              hint: _picking ? 'Show calendar' : 'Show year overview',
              excludeChildSemantics: true,
              onTap: () => _picking
                  ? _jumpTo(_visible)
                  : setState(() => _picking = true),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 7,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.display(22),
                    ),
                  ),
                  Icon(
                    _picking ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: AppColors.rose600,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 38),
        ],
      ),
    );
  }

  Widget _tools() {
    Widget button(
      String text,
      VoidCallback onTap, {
      bool active = false,
      bool? toggled,
    }) => Pressable(
      onTap: onTap,
      toggled: toggled,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.rose100 : null,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.sans(
            12,
            weight: 750,
            color: active ? AppColors.rose700 : AppColors.ink650,
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0x80FFFFFF),
            border: Border.all(color: AppColors.lineSoft),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            spacing: 5,
            children: [
              if (!ref.watch(partnerViewProvider).active)
                Expanded(
                  child: button(
                    _editing ? 'Done editing' : 'Edit period dates',
                    () => setState(() {
                      _editing = !_editing;
                      _picking = false;
                    }),
                    active: _editing,
                    toggled: _editing,
                  ),
                ),
              button('Today', _goToday),
            ],
          ),
        ),
        if (_editing)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.rose100,
              border: Border.all(color: AppColors.rose200),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Tap days to add or remove period flow. You can add intensity and details afterward.',
              style: AppText.sans(12, color: AppColors.rose700, height: 1.45),
            ),
          ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final (mark, text) in const [
                (DayMark.period, 'Logged period'),
                (DayMark.predicted, 'Predicted period'),
                (DayMark.fertile, 'Fertile window (estimate)'),
                (DayMark.ovulation, 'Predicted ovulation'),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    CustomPaint(
                      size: const Size.square(16),
                      painter: _MarkPainter(mark),
                    ),
                    Flexible(child: Text(text, style: AppText.muted)),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 4),
          child: Text(
            'Tap any day to log or edit. Fertility estimates must not be used as contraception.',
            style: AppText.muted,
          ),
        ),
      ],
    );
  }
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final day in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(
              child: Text(
                day,
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.6),
                style: AppText.sans(
                  10,
                  weight: 800,
                  color: AppColors.ink500,
                  tracking: 0.08,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Month extends StatelessWidget {
  const _Month({
    required this.start,
    required this.titleHeight,
    required this.today,
    required this.logged,
    required this.prediction,
    required this.locale,
    required this.editing,
    required this.onPick,
  });
  final DateTime start;
  final double titleHeight;
  final ISODate today;
  final Set<ISODate> logged;
  final Prediction prediction;
  final String locale;
  final bool editing;
  final ValueChanged<ISODate> onPick;

  @override
  Widget build(BuildContext context) {
    final lead = start.weekday - 1;
    final days = _daysIn(start);
    final rows = ((lead + days) / 7).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: titleHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
            child: Semantics(
              header: true,
              child: Text(
                DateFormat.MMMM(locale).format(start),
                maxLines: 1,
                style: AppText.display(
                  15,
                  weight: 550,
                  color: AppColors.ink900,
                  tracking: 0,
                ),
              ),
            ),
          ),
        ),
        for (var row = 0; row < rows; row++)
          Padding(
            padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : 7),
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: switch (row * 7 + column - lead + 1) {
                      final day when day >= 1 && day <= days => _Day(
                        date: isoDateOf(DateTime(start.year, start.month, day)),
                        day: day,
                        today: today,
                        mark: dayMark(
                          isoDateOf(DateTime(start.year, start.month, day)),
                          logged,
                          prediction,
                        ),
                        locale: locale,
                        editing: editing,
                        onPick: onPick,
                      ),
                      _ => const SizedBox(height: 44),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.day,
    required this.today,
    required this.mark,
    required this.locale,
    required this.editing,
    required this.onPick,
  });
  final ISODate date;
  final int day;
  final ISODate today;
  final DayMark mark;
  final String locale;
  final bool editing;
  final ValueChanged<ISODate> onPick;

  @override
  Widget build(BuildContext context) {
    final isToday = date == today;
    return Pressable(
      scale: 0.94,
      toggled: editing ? mark == DayMark.period : null,
      label: [
        formatLong(date, locale),
        if (isToday) 'today',
        ?switch (mark) {
          DayMark.period => 'logged period',
          DayMark.predicted => 'predicted period',
          DayMark.fertile => 'estimated fertile window',
          DayMark.ovulation => 'predicted ovulation',
          DayMark.none => null,
        },
      ].join(', '),
      excludeChildSemantics: true,
      onTap: () => onPick(date),
      child: SizedBox(
        height: 44,
        child: Center(
          child: CustomPaint(
            painter: _MarkPainter(mark, today: isToday),
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Text(
                  '$day',
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.6),
                  style: AppText.sans(
                    13,
                    weight: mark == DayMark.ovulation ? 800 : 650,
                    color: switch (mark) {
                      DayMark.predicted => AppColors.rose700,
                      DayMark.ovulation => AppColors.teal700,
                      _ => AppColors.ink800,
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.mark, {this.today = false});
  final DayMark mark;
  final bool today;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    final paint = Paint();
    switch (mark) {
      case DayMark.period:
        canvas.drawOval(circle, paint..color = AppColors.rose200);
      case DayMark.fertile:
        canvas.drawOval(circle, paint..color = AppColors.teal200);
      case DayMark.predicted:
        paintDashedOval(
          canvas,
          circle.deflate(0.75),
          paint
            ..color = AppColors.rose400
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      case DayMark.ovulation:
        canvas.drawOval(
          circle.deflate(1),
          paint
            ..color = AppColors.teal500
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      case DayMark.none:
    }
    if (today) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height - 5),
        2,
        Paint()..color = AppColors.rose600,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.today != today;
}

class _YearPicker extends StatelessWidget {
  const _YearPicker({
    required this.year,
    required this.logged,
    required this.locale,
    required this.onYear,
    required this.onMonth,
  });
  final int year;
  final Set<ISODate> logged;
  final String locale;
  final ValueChanged<int> onYear;
  final ValueChanged<int> onMonth;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      12,
      20,
      28 + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      spacing: 10,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            BackSquare(label: 'Previous year', onTap: () => onYear(year - 1)),
            Semantics(
              liveRegion: true,
              child: Text('$year', style: AppText.sans(16, weight: 700)),
            ),
            Transform.flip(
              flipX: true,
              child: BackSquare(
                label: 'Next year',
                onTap: () => onYear(year + 1),
              ),
            ),
          ],
        ),
        for (var month = 1; month <= 12; month += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Expanded(child: _mini(month)),
                Expanded(child: _mini(month + 1)),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _mini(int month) {
    final start = DateTime(year, month);
    final lead = start.weekday - 1;
    final days = _daysIn(start);
    final name = DateFormat.MMMM(locale).format(start);
    return Pressable(
      onTap: () => onMonth(month),
      label: '$name $year',
      excludeChildSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 13, 10, 11),
        decoration: BoxDecoration(
          color: const Color(0xBFFFFDF9),
          border: Border.all(color: AppColors.lineSoft),
          borderRadius: BorderRadius.circular(17),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A4B2D32),
              offset: Offset(0, 4),
              blurRadius: 14,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Text(
                name,
                style: AppText.display(
                  15,
                  weight: 550,
                  color: AppColors.ink900,
                  tracking: 0,
                ),
              ),
            ),
            for (var row = 0; row * 7 < lead + days; row++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    for (var column = 0; column < 7; column++)
                      Expanded(
                        child: _miniDay(
                          month,
                          row * 7 + column - lead + 1,
                          days,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _miniDay(int month, int day, int days) {
    if (day < 1 || day > days) return const SizedBox(height: 14);
    final isLogged = logged.contains(isoDateOf(DateTime(year, month, day)));
    return Container(
      height: 14,
      alignment: Alignment.center,
      decoration: isLogged
          ? const BoxDecoration(
              color: AppColors.rose200,
              shape: BoxShape.circle,
            )
          : null,
      child: Text(
        '$day',
        textScaler: TextScaler.noScaling,
        style: AppText.sans(
          6,
          weight: isLogged ? 800 : 400,
          color: isLogged ? AppColors.rose700 : AppColors.ink500,
        ),
      ),
    );
  }
}
