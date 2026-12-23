import 'package:material_ui/material_ui.dart';

import 'petal.dart';
import 'tokens.dart';

/// One cycle or period as a row of days, with its name and length above it.
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.name,
    required this.length,
    required this.days,
    required this.slots,
  });
  final String name;
  final String length;
  final List<DayMark> days;

  /// Places in the row. Those after [days] stay empty.
  final int slots;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s8,
    children: [
      MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.s8,
          children: [
            Text(name, style: TypeScale.smallStrong),
            Text(
              length,
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ],
        ),
      ),
      ExcludeSemantics(
        child: Row(
          spacing: slots > 45 ? 1 : Space.s4,
          children: [
            for (var i = 0; i < slots; i++)
              Expanded(
                child: i < days.length
                    ? DayCapsule(
                        days[i],
                        width: double.infinity,
                        height: 24,
                        radius: slots > 45 ? 2 : 4,
                        outline: slots > 45 ? 1 : 1.5,
                        showIdle: true,
                      )
                    : const SizedBox(),
              ),
          ],
        ),
      ),
    ],
  );
}
