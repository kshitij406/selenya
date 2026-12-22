import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/article.dart';
import 'package:selenya/ui/screens/assistant.dart';

import '../support/app.dart';

const _phases = 'The four phases of your cycle, in plain words';

Future<void> _openInsights(TestApp app) async {
  await app.start();
  await app.tap(find.text('Insights').last);
}

Future<List<Object?>> _saved(TestApp app) async => [
  for (final bookmark in (await app.tester.runAsync(app.store.bookmarks))!)
    bookmark['slug'],
];

Future<void> _search(TestApp app, String query) async {
  await app.tester.enterText(find.byType(TextField), query);
  await app.settle();
}

double _y(TestApp app, String text) =>
    app.tester.getTopLeft(find.text(text)).dy;

void main() {
  testApp('the library lists every collection, cycle basics first', (
    app,
  ) async {
    await app.seed(settings: onboarded);
    await _openInsights(app);

    expect(find.text('Read, ask, notice'), findsOneWidget);
    expect(find.text('CHOSEN FOR YOUR FOCUS'), findsOneWidget);
    for (var i = 2; i <= 6; i++) {
      expect(find.text('COLLECTION 0$i'), findsOneWidget);
    }
    for (final article in articles) {
      expect(find.text(article.title), findsOneWidget);
    }
    expect(find.textContaining('Saved'), findsNothing);
    // The ribbon and the headings both name each category.
    expect(find.text('Privacy'), findsNWidgets(2));
    expect(
      _y(app, _phases),
      lessThan(_y(app, 'A practical toolkit for cramps')),
    );
  });

  testApp('the goal chooses the first collection', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'peri'});
    await _openInsights(app);
    const peri = 'Perimenopause: the transition nobody briefed you on';
    expect(_y(app, peri), lessThan(_y(app, _phases)));
  });

  testApp('a category link scrolls to its collection', (app) async {
    await app.seed(settings: onboarded);
    await _openInsights(app);
    final title = find.text('How local-first keeps you in control');
    expect(app.tester.getTopLeft(title).dy, greaterThan(915));

    await app.tap(find.text('Privacy').first);
    expect(app.tester.getTopLeft(title).dy, lessThan(915));
  });

  testApp('searching covers titles, categories and article text', (app) async {
    await app.seed(settings: onboarded);
    await _openInsights(app);

    // Only found in the body of the cramps and cycle articles.
    await _search(app, '  OVULATION ');
    expect(find.text('Results for “OVULATION”'), findsOneWidget);
    expect(find.text('CYCLE BASICS · 3 MIN READ'), findsOneWidget);
    expect(find.text('COLLECTION 02'), findsNothing);

    await _search(app, 'zzzz');
    expect(find.text('Nothing matched yet'), findsOneWidget);
    expect(
      find.text(
        'Try a broader word, or ask Selenya AI without sharing tracker data.',
      ),
      findsOneWidget,
    );

    await app.tap(find.bySemanticsLabel('Clear article search'));
    expect(find.text('CHOSEN FOR YOUR FOCUS'), findsOneWidget);
    expect(find.bySemanticsLabel('Clear article search'), findsNothing);
  });

  testApp('an article can be saved and unsaved', (app) async {
    await app.seed(settings: onboarded);
    await _openInsights(app);
    await app.tap(find.text(_phases));

    expect(find.byType(ArticleScreen), findsOneWidget);
    expect(find.text(articles.first.body.first), findsOneWidget);
    expect(
      find.text(
        'Educational content only — not medical advice. '
        'Talk to a clinician about your health.',
      ),
      findsOneWidget,
    );
    await app.tap(find.bySemanticsLabel('Save'));
    expect(find.text('★'), findsOneWidget);
    expect(await _saved(app), ['cycle-phases']);

    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.textContaining('Saved'), findsOneWidget);

    await app.tap(find.text(_phases));
    await app.tap(find.bySemanticsLabel('Save'));
    expect(find.text('☆'), findsOneWidget);
    expect(await _saved(app), isEmpty);
  });

  testApp('the assistant card opens the assistant', (app) async {
    await app.seed(settings: onboarded);
    await _openInsights(app);
    await app.tap(find.text('Bring the question you keep circling'));
    expect(find.byType(AssistantScreen), findsOneWidget);
  });

  testApp('both screens fit at double text size', (app) async {
    await app.seed(settings: onboarded);
    await app.start(textScale: 2);
    await app.tap(find.text('Insights').last);
    expect(app.tester.takeException(), isNull);
    await _search(app, 'cycle');
    expect(app.tester.takeException(), isNull);
    await app.open(Routes.article('cycle-phases'));
    expect(app.tester.takeException(), isNull);
  });
}
