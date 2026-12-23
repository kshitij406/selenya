// The week around the chosen day, above the ring.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/week.dart';
import 'petal.dart';
import 'tappable.dart';
import 'tokens.dart';
import 'week_start.dart';

class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selected,
    required this.markOf,
    required this.canSelect,
    required this.onSelected,
  });
  final ISODate selected;
  final DayMark Function(ISODate date) markOf;
  final bool Function(ISODate date) canSelect;
  final ValueChanged<ISODate> onSelected;

  @override
  Widget build(BuildContext context) {
    final first = addDays(
      selected,
      -daysIntoWeek(dateOf(selected).weekday, weekStart(context)),
    );
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(child: _day(context, addDays(first, i))),
      ],
    );
  }

  Widget _day(BuildContext context, ISODate date) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final mark = markOf(date);
    final number = '${dateOf(date).day}';
    final chosen = date == selected;
    return Tappable(
      label:
          '${DateFormat.MMMMd(locale).format(dateOf(date))}, '
          '${mark.description}',
      selected: chosen,
      onTap: canSelect(date) ? () => onSelected(date) : null,
      focusRadius: 18,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          Text(
            weekdayNarrow(date, locale),
            style: TypeScale.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: p.soft,
            ),
          ),
          if (chosen)
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  number,
                  style: TypeScale.number(19).copyWith(color: p.card),
                ),
              ),
            )
          else
            DayCapsule(mark, width: 36, height: 36, label: number),
        ],
      ),
    );
  }
}
