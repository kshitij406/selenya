// The week around the chosen day, above the ring.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/week.dart';
import 'haptics.dart';
import 'petal.dart';
import 'tappable.dart';
import 'tokens.dart';
import 'week_start.dart';

/// Swiping goes to another week and keeps the day of the week. The circle of
/// the chosen day slides to a new one.
class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.selected,
    required this.markOf,
    required this.first,
    required this.last,
    required this.onSelected,
  });
  final ISODate selected;
  final DayMark Function(ISODate date) markOf;

  /// The days that can be chosen. Null while none can.
  final ISODate? first;
  final ISODate? last;
  final ValueChanged<ISODate> onSelected;

  static const circle = 36.0;

  bool canSelect(ISODate date) =>
      first != null &&
      last != null &&
      date.compareTo(first!) >= 0 &&
      date.compareTo(last!) <= 0;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  PageController? _pages;

  /// Where a choice elsewhere sent the pages. The weeks passed on the way do
  /// not count.
  int? _target;

  int _intoWeek(ISODate date) =>
      daysIntoWeek(dateOf(date).weekday, weekStart(context));
  ISODate _weekOf(ISODate date) => addDays(date, -_intoWeek(date));

  ISODate get _firstWeek => _weekOf(widget.first ?? widget.selected);
  int get _page => daysBetween(_firstWeek, _weekOf(widget.selected)) ~/ 7;
  int get _count =>
      daysBetween(_firstWeek, _weekOf(widget.last ?? widget.selected)) ~/ 7 + 1;

  @override
  void didUpdateWidget(WeekStrip old) {
    super.didUpdateWidget(old);
    final pages = _pages;
    if (pages == null || !pages.hasClients) return;
    final to = _page;
    final moved = old.first != widget.first;
    if (!moved && to == (_target ?? pages.page?.round())) return;
    final slides = !moved && !Motion.reduced(context);
    _target = to;
    // Moving the pages tells the parent, which is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !pages.hasClients) return;
      if (slides) {
        await pages.animateToPage(
          to,
          duration: Motion.standard.settling,
          curve: Motion.standard.curve,
        );
      } else {
        pages.jumpToPage(to);
      }
      if (_target == to) _target = null;
    });
  }

  /// The same day of the week, or the nearest one that can be chosen.
  void _swiped(int page) {
    if (_target != null) return;
    var date = addDays(_firstWeek, page * 7 + _intoWeek(widget.selected));
    if (date.compareTo(widget.first!) < 0) date = widget.first!;
    if (date.compareTo(widget.last!) > 0) date = widget.last!;
    if (date == widget.selected) return;
    Haptics.tick(context);
    widget.onSelected(date);
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final week = _weekOf(widget.selected);
    final pages = _pages ??= PageController(initialPage: _page);
    return Stack(
      children: [
        // Gives the pages their height, whatever the text size.
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: _week(context, week),
        ),
        Positioned.fill(
          child: PageView.builder(
            controller: pages,
            physics: _count > 1 ? null : const NeverScrollableScrollPhysics(),
            itemCount: _count,
            onPageChanged: _swiped,
            itemBuilder: (context, page) =>
                _week(context, addDays(_firstWeek, page * 7)),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(child: _chosen(context)),
          ),
        ),
      ],
    );
  }

  Widget _chosen(BuildContext context) {
    final p = Palette.of(context);
    return AnimatedAlign(
      duration: Motion.time(context, Motion.quick),
      curve: Motion.quick.curve,
      alignment: Alignment(_intoWeek(widget.selected) / 3 - 1, 1),
      child: FractionallySizedBox(
        widthFactor: 1 / 7,
        child: SizedBox(
          height: Space.target,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: WeekStrip.circle,
              height: WeekStrip.circle,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: Space.s8),
              decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${dateOf(widget.selected).day}',
                  style: TypeScale.number(20).copyWith(color: p.card),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _week(BuildContext context, ISODate first) => Row(
    children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: _day(context, addDays(first, i))),
    ],
  );

  Widget _day(BuildContext context, ISODate date) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final mark = widget.markOf(date);
    final chosen = date == widget.selected;
    return Tappable(
      label:
          '${DateFormat.MMMMd(locale).format(dateOf(date))}, '
          '${mark.description}',
      selected: chosen,
      onTap: widget.canSelect(date)
          ? () {
              if (!chosen) Haptics.tick(context);
              widget.onSelected(date);
            }
          : null,
      focusRadius: Corner.round,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s4,
        children: [
          Text(
            weekdayNarrow(date, locale),
            style: TypeScale.label.copyWith(color: p.soft),
          ),
          // The circle lies over the chosen day.
          if (chosen)
            const SizedBox.square(dimension: WeekStrip.circle)
          else
            DayCapsule(
              mark,
              width: WeekStrip.circle,
              height: WeekStrip.circle,
              label: '${dateOf(date).day}',
            ),
        ],
      ),
    );
  }
}
