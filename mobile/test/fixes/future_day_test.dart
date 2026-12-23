import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/screens/cycle_report_document.dart';

import '../support/app.dart';
import 'support.dart';

void main() {
  test('23. a period day still to come is in no report', () {
    final data = CycleReportData(
      [
        ...periods(['2026-05-06', '2026-06-03', '2026-07-01']),
        day('2026-07-28', {'flow': 'medium'}),
      ],
      const [],
      '2026-07-15',
      profileWith(),
    );
    expect(data.cycles.map((cycle) => cycle.length), [28, 28]);
  });

  testApp('the calendar offers no period on a day still to come', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.text('Calendar'));
    final button = find.byWidgetPredicate(
      (widget) =>
          widget is RoundButton && widget.label == 'Log period on this day',
    );
    expect(button, findsOneWidget);
    await app.tap(find.bySemanticsLabel(RegExp('^Thursday, July 16')).first);
    expect(button, findsNothing);
  });
}
