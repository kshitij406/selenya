// The week above the ring, which stretches into its month.
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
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
import 'week_strip.dart';

/// Shows [strip], or all weeks of its month round the chosen one. The page
/// pulls it open with a [PullToMonth], and a finger pushes it shut again.
class WeekOrMonth extends StatefulWidget {
  const WeekOrMonth({super.key, required this.strip, this.onOpen});
  final WeekStrip strip;

  /// Told when it comes to rest in the other state.
  final ValueChanged<bool>? onOpen;

  @override
  State<WeekOrMonth> createState() => WeekOrMonthState();
}

class WeekOrMonthState extends State<WeekOrMonth>
    with SingleTickerProviderStateMixin {
  static const _row = Space.s48;
  static const _circle = WeekStrip.circle;

  /// From 0, the week, to 1, the month.
  late final _open = AnimationController.unbounded(vsync: this);
  bool _isOpen = false;
  bool _held = false;

  bool get isOpen => _isOpen;

  ISODate get _selected => widget.strip.selected;
  ISODate get _first {
    final month = dateOf(_selected);
    final first = isoDateOf(DateTime(month.year, month.month));
    return addDays(
      first,
      -daysIntoWeek(dateOf(first).weekday, weekStart(context)),
    );
  }

  int get _rows {
    final month = dateOf(_selected);
    final last = isoDateOf(DateTime(month.year, month.month + 1, 0));
    return daysBetween(_first, last) ~/ 7 + 1;
  }

  double get _more => (_rows - 1) * _row;

  void toggle() => _settle(open: !_isOpen);

  /// Moves with a finger that went [distance] down.
  void pull(double distance) {
    if (Motion.reduced(context)) {
      if (distance.abs() > 4) _settle(open: distance > 0);
      return;
    }
    _held = true;
    _open.value = (_open.value + distance / _more).clamp(0.0, 1.0);
  }

  /// [speed] is in points a second, down.
  void letGo([double speed = 0]) {
    if (!_held) return;
    _held = false;
    final aim = _open.value + speed * 0.15 / _more;
    _settle(open: aim > (_isOpen ? 0.7 : 0.3), speed: speed / _more);
  }

  void _settle({required bool open, double speed = 0}) {
    if (open != _isOpen) {
      _isOpen = open;
      Haptics.soft(context);
      widget.onOpen?.call(open);
    }
    final to = open ? 1.0 : 0.0;
    if (Motion.reduced(context)) {
      _open.value = to;
      return;
    }
    _open.animateWith(
      SpringSimulation(
        Motion.standard.description,
        _open.value,
        to,
        speed,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _open,
    // While a finger holds it the month stays, or letting go would be missed.
    builder: (context, _) => _open.value <= 0 && !_held
        ? widget.strip
        : _month(context, _open.value),
  );

  Widget _month(BuildContext context, double open) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final first = _first;
    final month = _selected.substring(0, 7);
    final here = daysBetween(first, _selected) ~/ 7;
    return GestureDetector(
      excludeFromSemantics: true,
      onVerticalDragUpdate: (drag) => pull(drag.primaryDelta!),
      onVerticalDragEnd: (drag) => letGo(drag.primaryVelocity ?? 0),
      onVerticalDragCancel: letGo,
      dragStartBehavior: DragStartBehavior.start,
      child: Column(
        spacing: Space.s4,
        children: [
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      weekdayNarrow(addDays(first, i), locale),
                      textAlign: TextAlign.center,
                      style: TypeScale.label.copyWith(color: p.soft),
                    ),
                  ),
                ),
            ],
          ),
          ClipRect(
            child: SizedBox(
              height: _circle + _more * open,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var week = 0; week < _rows; week++)
                    Positioned(
                      left: 0,
                      right: 0,
                      // Every week starts where the strip was. The rest of the
                      // tap area lies between the circles.
                      top:
                          week * _row -
                          here * _row * (1 - open) -
                          (_row - _circle) / 2,
                      height: _row,
                      child: Opacity(
                        opacity: week == here ? 1 : open.clamp(0.0, 1.0),
                        child: Row(
                          children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(
                                child: _day(
                                  context,
                                  addDays(first, week * 7 + i),
                                  locale,
                                  month,
                                  open,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _day(
    BuildContext context,
    ISODate date,
    String locale,
    String month,
    double open,
  ) {
    final p = Palette.of(context);
    final strip = widget.strip;
    final mark = strip.markOf(date);
    final chosen = date == _selected;
    final number = '${dateOf(date).day}';
    return Tappable(
      label:
          '${DateFormat.MMMMd(locale).format(dateOf(date))}, '
          '${mark.description}',
      selected: chosen,
      focusRadius: Corner.round,
      onTap: strip.canSelect(date)
          ? () {
              if (!chosen) Haptics.tick(context);
              strip.onSelected(date);
            }
          : null,
      child: Opacity(
        // Days of the months beside it stay in the background.
        opacity: date.startsWith(month) ? 1 : 1 - 0.65 * open.clamp(0.0, 1.0),
        child: chosen
            ? Container(
                width: _circle,
                height: _circle,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    number,
                    style: TypeScale.number(20).copyWith(color: p.card),
                  ),
                ),
              )
            : DayCapsule(mark, width: _circle, height: _circle, label: number),
      ),
    );
  }
}

/// Opens [month] when the page under it is pulled down from its top. Works with
/// both ways a page ends: Android's stands still, and the iPhone's gives way.
class PullToMonth extends StatelessWidget {
  const PullToMonth({super.key, required this.month, required this.child});
  final GlobalKey<WeekOrMonthState> month;
  final Widget child;

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: (note) {
      final state = month.currentState;
      if (state == null || state.isOpen) return false;
      switch (note) {
        case OverscrollIndicatorNotification(leading: true):
          // The page itself does not stretch too.
          note.disallowIndicator();
        case OverscrollNotification(
              dragDetails: _?,
              :final overscroll,
              metrics: ScrollMetrics(axis: Axis.vertical),
            )
            when overscroll < 0:
          state.pull(-overscroll);
        case ScrollUpdateNotification(
              dragDetails: _?,
              :final scrollDelta?,
              metrics: ScrollMetrics(axis: Axis.vertical, :final pixels),
            )
            when pixels < 0:
          state.pull(-scrollDelta);
        case ScrollUpdateNotification(dragDetails: null) ||
            ScrollEndNotification():
          state.letGo();
      }
      return false;
    },
    child: child,
  );
}
