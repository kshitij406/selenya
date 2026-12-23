// A small month to pick one day in.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart' show ISODate;
import '../../domain/week.dart';
import 'buttons.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';
import 'week_start.dart';

class MonthPicker extends StatefulWidget {
  const MonthPicker({
    super.key,
    required this.value,
    required this.today,
    required this.first,
    required this.onSelect,
  });

  /// Null while nothing is chosen.
  final ISODate? value;

  /// The last day that can be chosen.
  final ISODate today;
  final ISODate first;
  final ValueChanged<ISODate> onSelect;

  @override
  State<MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<MonthPicker> {
  late DateTime _month = _of(widget.value ?? widget.today);

  static DateTime _of(ISODate date) {
    final day = dateOf(date);
    return DateTime(day.year, day.month);
  }

  @override
  void didUpdateWidget(MonthPicker old) {
    super.didUpdateWidget(old);
    // An import can bring another month.
    if (old.value != widget.value && widget.value != null) {
      _month = _of(widget.value!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final before = daysIntoWeek(_month.weekday, weekStart(context));
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    Widget turn(Glyph glyph, String label, int by, {required bool on}) =>
        RoundButton(
          glyph: glyph,
          iconSize: 16,
          label: label,
          onTap: on
              ? () => setState(
                  () => _month = DateTime(_month.year, _month.month + by),
                )
              : null,
        );
    Widget cell(Widget child) => Expanded(
      child: SizedBox(
        height: Space.smallButton,
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            turn(
              Glyphs.back,
              'Previous month',
              -1,
              on: _month.isAfter(_of(widget.first)),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  DateFormat.yMMMM(locale).format(_month),
                  textAlign: TextAlign.center,
                  style: TypeScale.heading,
                ),
              ),
            ),
            turn(
              Glyphs.next,
              'Next month',
              1,
              on: _month.isBefore(_of(widget.today)),
            ),
          ],
        ),
        const SizedBox(height: Space.s8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                cell(
                  Text(
                    weekdayNarrow(
                      isoDateOf(
                        DateTime(_month.year, _month.month, 1 - before + i),
                      ),
                      locale,
                    ),
                    style: TypeScale.label.copyWith(color: p.soft),
                  ),
                ),
            ],
          ),
        ),
        // Always six rows, so the page does not jump between months.
        for (var week = 0; week < 6; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                switch (week * 7 + i - before + 1) {
                  final day when day < 1 || day > days => const Expanded(
                    child: SizedBox(height: Space.smallButton),
                  ),
                  final day => Expanded(
                    child: _day(
                      context,
                      isoDateOf(DateTime(_month.year, _month.month, day)),
                    ),
                  ),
                },
            ],
          ),
      ],
    );
  }

  Widget _day(BuildContext context, ISODate date) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final chosen = date == widget.value, today = date == widget.today;
    final open =
        date.compareTo(widget.today) <= 0 && date.compareTo(widget.first) >= 0;
    return Tappable(
      label:
          '${DateFormat.MMMMd(locale).format(dateOf(date))}'
          '${today ? ', today' : ''}',
      selected: chosen,
      focusRadius: Corner.round,
      onTap: open
          ? () {
              if (!chosen) Haptics.tick(context);
              widget.onSelect(date);
            }
          : null,
      child: SizedBox(
        height: Space.smallButton,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: chosen ? p.period.fill : null,
              shape: BoxShape.circle,
              border: today && !chosen
                  ? Border.all(color: p.ink, width: 2)
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${dateOf(date).day}',
                style: TypeScale.number(17).copyWith(
                  color: chosen
                      ? p.period.onFill
                      : open
                      ? p.ink
                      : p.soft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
