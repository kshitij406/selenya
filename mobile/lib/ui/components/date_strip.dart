import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../theme.dart';
import 'basics.dart';

/// Monday of the week containing [date].
ISODate weekStartFor(ISODate date) =>
    addDays(date, 1 - DateTime.parse(date).weekday);

/// The Monday–Sunday week around the selected day, with logged and estimated
/// markers. Swiping moves the selection by whole weeks.
class DateStrip extends StatefulWidget {
  const DateStrip({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.prediction,
    required this.loggedDates,
    required this.onSelect,
  });
  final ISODate selectedDate;
  final ISODate today;
  final Prediction prediction;

  /// Days with a period logged.
  final Set<ISODate> loggedDates;
  final ValueChanged<ISODate> onSelect;

  @override
  State<DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<DateStrip> {
  /// Page 5000 is the week shown when the strip was built.
  static const _origin = 5000;
  late final ISODate _firstWeek = weekStartFor(widget.selectedDate);
  final _pages = PageController(initialPage: _origin);

  int _pageOf(ISODate date) =>
      _origin + daysBetween(_firstWeek, weekStartFor(date)) ~/ 7;

  @override
  void didUpdateWidget(DateStrip old) {
    super.didUpdateWidget(old);
    final page = _pageOf(widget.selectedDate);
    if (_pages.hasClients && _pages.page?.round() != page) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pages.jumpToPage(page);
      } else {
        _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 280),
          curve: AppMotion.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _pageChanged(int page) {
    // Pages passed while animating to a day picked elsewhere do not count.
    if (!_dragging) return;
    final weeks = page - _pageOf(widget.selectedDate);
    if (weeks != 0) widget.onSelect(addDays(widget.selectedDate, weeks * 7));
  }

  bool _dragging = false;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Days in selected week. Swipe sideways for another week.',
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SizedBox(
        height:
            62 +
            MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.3)
                .scale(12),
        child: NotificationListener<ScrollNotification>(
          onNotification: (event) {
            if (event is ScrollStartNotification) {
              _dragging = event.dragDetails != null;
            }
            return false;
          },
          child: PageView.builder(
            controller: _pages,
            onPageChanged: _pageChanged,
            itemBuilder: (context, page) {
              final monday = addDays(_firstWeek, (page - _origin) * 7);
              return Row(
                spacing: 2,
                children: [
                  for (var day = 0; day < 7; day++)
                    Expanded(child: _cell(context, addDays(monday, day))),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _cell(BuildContext context, ISODate date) {
    final window = widget.prediction.fertileWindow;
    final logged = widget.loggedDates.contains(date);
    final fertile =
        window != null &&
        date.compareTo(window.start) >= 0 &&
        date.compareTo(window.end) <= 0;
    final ovulation = date == widget.prediction.ovulationDate;
    final isToday = date == widget.today;
    final locale = Localizations.localeOf(context).toString();
    return DateCell(
      day: DateTime.parse(date).day,
      caption: isToday ? 'Today' : weekdayNarrow(date, locale),
      label: [
        formatLong(date, locale),
        if (isToday) 'today',
        if (logged) 'period logged',
        if (ovulation)
          'estimated ovulation'
        else if (fertile)
          'estimated fertile window',
      ].join(', '),
      selected: date == widget.selectedDate,
      isToday: isToday,
      // A day that has not happened yet cannot have been logged, so it reads
      // as an outline waiting to be filled in.
      isFuture: date.compareTo(widget.today) > 0,
      logged: logged,
      fertile: fertile,
      ovulation: ovulation,
      onTap: () => widget.onSelect(date),
    );
  }
}

class DateCell extends StatelessWidget {
  const DateCell({
    super.key,
    required this.day,
    required this.caption,
    required this.label,
    required this.selected,
    required this.isToday,
    required this.isFuture,
    required this.logged,
    required this.fertile,
    required this.ovulation,
    required this.onTap,
  });
  final int day;
  final String caption;
  final String label;
  final bool selected;
  final bool isToday;
  final bool isFuture;
  final bool logged;
  final bool fertile;
  final bool ovulation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    var (Color? fill, Color text) = switch ((selected, logged)) {
      (true, _) when ovulation => (
        AppColors.fertile.text,
        AppColors.period.onFill,
      ),
      (true, true) => (AppColors.period.fill, AppColors.period.onFill),
      (true, false) => (AppColors.ink, AppColors.period.onFill),
      (false, true) => (AppColors.period.tint, AppColors.period.text),
      (false, false) when fertile => (
        AppColors.fertile.tint,
        AppColors.fertile.text,
      ),
      _ => (null, AppColors.ink),
    };
    if (isFuture && !selected && !fertile) text = AppColors.period.fill;
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      label: label,
      selected: selected,
      excludeChildSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          Text(
            caption,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: AppText.sans(
              9,
              weight: 800,
              color: isToday ? AppColors.ink : AppColors.soft,
              tracking: 0.09,
              height: 1.2,
            ),
          ),
          CustomPaint(
            foregroundPainter: _DayRing(
              inner: isFuture && !selected ? AppColors.period.fill : null,
              outer: ovulation ? AppColors.fertile.fill : null,
            ),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                boxShadow: selected
                    ? [BoxShadow(color: AppColors.card, spreadRadius: 4)]
                    : null,
              ),
              child: Text(
                '$day',
                style: AppText.display(
                  16,
                  weight: 600,
                  color: text,
                  tracking: 0,
                  height: 1.2,
                ),
              ),
            ),
          ),
          CircleAvatar(
            radius: 1.5,
            backgroundColor: logged ? AppColors.period.fill : AppColors.clear,
          ),
        ],
      ),
    );
  }
}

/// Dashed circles: inside the day for the future, around it for ovulation.
class _DayRing extends CustomPainter {
  const _DayRing({this.inner, this.outer});
  final Color? inner;
  final Color? outer;

  void _dashes(Canvas canvas, Size size, double radius, Color color, double w) {
    const count = 18;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    final box = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    for (var i = 0; i < count; i++) {
      canvas.drawArc(box, i * 6.28319 / count, 0.2, false, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (inner case final color?) {
      _dashes(canvas, size, size.width / 2 - 0.75, color, 1.5);
    }
    if (outer case final color?) {
      _dashes(canvas, size, size.width / 2 + 2.5, color, 1);
    }
  }

  @override
  bool shouldRepaint(_DayRing old) => old.inner != inner || old.outer != outer;
}
