import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/week.dart';
import 'package:selenya/ui/design/week_strip.dart';

import '../support/app.dart';

void main() {
  test('the region decides the first day', () {
    for (final (region, day) in [
      ('GB', DateTime.monday),
      ('DE', DateTime.monday),
      ('AU', DateTime.monday),
      ('US', DateTime.sunday),
      ('IN', DateTime.sunday),
      ('PT', DateTime.sunday),
      ('EG', DateTime.saturday),
      ('MV', DateTime.friday),
      (null, DateTime.monday),
      ('', DateTime.monday),
    ]) {
      expect(firstWeekday(region), day, reason: region);
    }
  });

  // 15 July 2026 is a Wednesday, 1 July too.
  for (final (locale, first, start) in [
    (const Locale('en', 'GB'), 'Mon', 13),
    (const Locale('de', 'DE'), 'Mon', 13),
    (const Locale('en', 'US'), 'Sun', 12),
    (const Locale('ar', 'EG'), 'Sat', 11),
  ]) {
    testApp('Summary, Calendar and the date picker for $locale', (app) async {
      app.tester.platformDispatcher
        ..localeTestValue = locale
        ..localesTestValue = [locale];
      addTearDown(app.tester.platformDispatcher.clearLocaleTestValue);
      addTearDown(app.tester.platformDispatcher.clearLocalesTestValue);
      await app.seed(settings: onboarded, logs: periodLogs);
      await app.start();
      final strip = find.descendant(
        of: find.byType(WeekStrip),
        matching: find.byType(Text),
      );
      // From left to right. The circle of the chosen day lies over the week.
      final numbers = {
        for (var i = 0; i < strip.evaluate().length; i++)
          ?int.tryParse(app.tester.widget<Text>(strip.at(i)).data ?? ''): app
              .tester
              .getCenter(strip.at(i))
              .dx,
      };
      expect(
        [...numbers.keys]..sort((a, b) => numbers[a]!.compareTo(numbers[b]!)),
        [for (var i = 0; i < 7; i++) start + i],
      );

      await app.tap(find.text('Calendar'));
      const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      double x(String name) => app.tester.getCenter(find.text(name).last).dx;
      expect(([...names]..sort((a, b) => x(a).compareTo(x(b)))).first, first);
      // The 15th stands under its own name.
      expect(
        (app.tester.getCenter(find.text('15').last).dx - x('Wed')).abs(),
        lessThan(2),
      );

      final material = MaterialLocalizations.of(
        app.tester.element(find.text('Wed').last),
      );
      expect(
        material.firstDayOfWeekIndex,
        firstWeekday(locale.countryCode) % 7,
      );
    });
  }
}
