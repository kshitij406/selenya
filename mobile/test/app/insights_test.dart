import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/screens/article.dart';
import 'package:selenya/ui/screens/assistant.dart';
import 'package:selenya/ui/screens/learn.dart';

import '../support/app.dart';
import '../support/contrast.dart';

const _phases = 'The four phases of your cycle, in plain words';
const _peri = 'Perimenopause: the transition nobody briefed you on';
const _topics = [
  'Cycle basics',
  'Symptoms',
  'Fertility',
  'Perimenopause',
  'Pregnancy',
  'Privacy',
];

Future<void> _openLearn(TestApp app) async {
  await app.start();
  await app.open(Routes.insights);
}

Future<List<Object?>> _saved(TestApp app) async => [
  for (final bookmark in (await app.tester.runAsync(app.store.bookmarks))!)
    bookmark['slug'],
];

Future<void> _search(TestApp app, String query) async {
  await app.tester.enterText(find.byType(TextField), query);
  await app.settle();
}

/// Row by row, the order in which the topics are read.
List<String> _order(TestApp app) {
  double rank(String topic) {
    final at = app.tester.getTopLeft(find.text(topic).last);
    return at.dy.roundToDouble() * 1000 + at.dx;
  }

  return [..._topics]..sort((a, b) => rank(a).compareTo(rank(b)));
}

Future<void> _back(TestApp app) => app.tap(find.bySemanticsLabel('Back').last);

void main() {
  testApp('the library has every topic and article, cycle basics first', (
    app,
  ) async {
    await app.seed(settings: onboarded);
    await _openLearn(app);

    expect(find.text('Learn'), findsOneWidget);
    expect(find.text(_phases), findsOneWidget);
    expect(_order(app), _topics);
    expect(find.text('2 articles'), findsNWidgets(2));
    expect(find.text('1 article'), findsNWidgets(4));
    expect(find.textContaining('Saved'), findsNothing);

    for (final topic in _topics) {
      await app.tap(find.text(topic).last);
      for (final article in articles) {
        expect(
          find.text(article.title),
          article.category == topic ? findsOneWidget : findsNothing,
        );
      }
      await _back(app);
    }
  });

  testApp('the goal chooses the featured article and first topic', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'peri'});
    await _openLearn(app);
    expect(find.text(_peri), findsOneWidget);
    expect(find.text(_phases), findsNothing);
    expect(_order(app).first, 'Perimenopause');
  });

  testApp('searching covers titles, categories and article text', (app) async {
    await app.seed(settings: onboarded);
    await _openLearn(app);

    // Only found in the body of the cramps and cycle articles.
    await _search(app, '  OVULATION ');
    expect(find.text('Results for “OVULATION”'), findsOneWidget);
    expect(find.text('Cycle basics, 3 minutes'), findsOneWidget);
    expect(find.text('Topics'), findsNothing);

    await _search(app, 'zzzz');
    expect(find.text('Nothing found'), findsOneWidget);
    // No key, so the assistant is not suggested.
    expect(find.text('Try a broader word.'), findsOneWidget);
    expect(find.text('Assistant'), findsNothing);

    await app.tap(find.bySemanticsLabel('Clear search'));
    expect(find.text('Topics'), findsOneWidget);
    expect(find.bySemanticsLabel('Clear search'), findsNothing);
  });

  testApp('with a key the empty search suggests the assistant', (app) async {
    await app.seed(settings: onboarded);
    await app.tester.runAsync(
      () => app.vault.write(SecureSecretKeys.anthropicApiKey, 'test-key'),
    );
    await _openLearn(app);
    expect(find.text('Ask a question'), findsOneWidget);
    await _search(app, 'zzzz');
    expect(
      find.text(
        'Try a broader word, or ask Selenya AI without sharing tracker data.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Assistant'));
    expect(find.byType(AssistantScreen), findsOneWidget);
  });

  testApp('an article can be saved and unsaved', (app) async {
    await app.seed(settings: onboarded);
    await _openLearn(app);
    await app.tap(find.text(_phases));

    expect(find.byType(ArticleScreen), findsOneWidget);
    expect(find.text('Cycle basics, 3 minutes'), findsOneWidget);
    for (final paragraph in articles.first.body) {
      expect(find.text(paragraph), findsOneWidget);
    }
    expect(
      find.text(
        'Educational content only, not medical advice. '
        'Talk to a clinician about your health.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Save'));
    expect(find.text('Saved'), findsOneWidget);
    expect(await _saved(app), ['cycle-phases']);

    await _back(app);
    expect(find.text('3 minutes, saved'), findsOneWidget);
    await app.tap(find.text('Saved'));
    expect(find.text(_phases), findsOneWidget);

    await app.tap(find.text(_phases));
    await app.tap(find.text('Saved'));
    expect(find.text('Save'), findsOneWidget);
    expect(await _saved(app), isEmpty);
    await _back(app);
    expect(find.text('No saved articles.'), findsOneWidget);
    await _back(app);
    expect(find.textContaining('Saved'), findsNothing);
  });

  testApp('the assistant row opens the assistant', (app) async {
    await app.seed(settings: onboarded);
    await _openLearn(app);
    expect(find.text('Off'), findsOneWidget);
    await app.tap(find.text('Assistant'));
    expect(find.byType(AssistantScreen), findsOneWidget);
  });

  testApp('a partner cannot save', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.partnerViewerMode: 'true',
        SK.partnerViewerLabel: 'Alex',
      },
    );
    await app.start();
    await app.open(Routes.article('cycle-phases'));
    await app.tap(find.text('Save'));
    expect(find.text(partnerReadOnlyText), findsOneWidget);
    expect(await _saved(app), isEmpty);
    await app.tester.pump(const Duration(seconds: 30));
  });

  testApp('an unknown article leads back to Learn', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.article('nothing'));
    expect(find.text('Article not found'), findsOneWidget);
    await app.tap(find.text('Open Learn'));
    expect(find.byType(LearnScreen), findsOneWidget);
  });

  for (final dark in [false, true]) {
    for (final small in [false, true]) {
      testApp('readable, dark: $dark, small and large: $small', (app) async {
        if (dark) {
          app.tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await app.seed(settings: onboarded);
        await app.tester.runAsync(() => app.store.addBookmark('cycle-phases'));
        await app.start(textScale: small ? 2 : 1);
        if (small) {
          app.tester.view.physicalSize = const Size(320, 700);
        }
        void check() {
          expect(app.tester.takeException(), isNull);
          expect(unreadableTexts(app.tester), isEmpty);
        }

        await app.open(Routes.insights);
        check();
        await app.tap(find.text('Perimenopause'));
        check();
        await _back(app);
        await _search(app, 'cycle');
        check();
        await _search(app, 'zzzz');
        check();
        await app.open(Routes.article('cycle-phases'));
        check();
        await app.open(Routes.article('nothing'));
        check();
      });
    }
  }
}
