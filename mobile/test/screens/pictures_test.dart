// Saves a picture of every screen. Does nothing unless it is given a folder:
//   flutter test test/screens/pictures_test.dart --update-goldens
//     --dart-define=SHOTS=C:/some/folder --dart-define=LOOK=dark
//     --dart-define=TEXT=2 --dart-define=WIDTH=320
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../support/app.dart';
import 'every_screen.dart';

const _folder = String.fromEnvironment('SHOTS');
const _dark = String.fromEnvironment('LOOK') == 'dark';
const _text = int.fromEnvironment('TEXT', defaultValue: 1);
const _width = int.fromEnvironment('WIDTH', defaultValue: 412);

/// The whole page, however long it is.
See _pictures(TestApp app) => (name) async {
  final view = app.tester.view;
  final usual = Size(_width.toDouble(), _width == 320 ? 568 : 915);
  view.physicalSize = usual;
  await app.settle();
  var more = 0.0;
  for (final state in app.tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    // A wheel is as tall as it is.
    if (state.widget.controller is! FixedExtentScrollController &&
        state.position.axis == Axis.vertical &&
        state.position.hasContentDimensions &&
        state.position.maxScrollExtent.isFinite &&
        state.position.maxScrollExtent > more) {
      more = state.position.maxScrollExtent;
    }
  }
  view.physicalSize = Size(usual.width, (usual.height + more).clamp(0, 5000));
  await app.settle();
  await app.settle();
  await expectLater(
    find.byType(Directionality).first,
    matchesGoldenFile(Uri.file('$_folder/$name.png', windows: true)),
  );
  view.physicalSize = usual;
  await app.settle();
};

void main() {
  void pictures(String name, Future<void> Function(TestApp app) body) =>
      testApp(name, (app) async {
        final platform = app.tester.platformDispatcher
          ..platformBrightnessTestValue = _dark
              ? Brightness.dark
              : Brightness.light;
        addTearDown(platform.clearPlatformBrightnessTestValue);
        await body(app);
      });

  group('pictures', () {
    pictures('every screen', (app) async {
      await app.seed(settings: onboarded, logs: richLogs);
      await app.start(textScale: _text.toDouble());
      await visitEveryScreen(app, _pictures(app));
    });
    for (final MapEntry(key: name, value: seed) in variants.entries) {
      pictures(name, (app) async {
        await app.seed(settings: seed.settings, logs: seed.logs);
        await app.start(textScale: _text.toDouble());
        await visitVariants(app, name, _pictures(app));
      });
    }
    for (final (name, goal) in const [
      ('setup', 'Understand my cycle'),
      ('setup of pregnancy', 'Follow my pregnancy'),
    ]) {
      pictures(name, (app) async {
        await app.start(textScale: _text.toDouble());
        final see = _pictures(app);
        await visitSetup(
          app,
          goal,
          (page) => see(name == 'setup' ? page : 'pregnancy-$page'),
        );
      });
    }
    pictures('the assistant', (app) async {
      final see = _pictures(app);
      await app.vault.write(SecureSecretKeys.anthropicApiKey, 'sk-ant-api-x');
      await app.seed(settings: onboarded);
      await app.start(textScale: _text.toDouble());
      await app.open(Routes.assistant);
      await see('assistant-chat');
      await app.tester.enterText(find.byType(TextField), 'I took 20 ibuprofen');
      await app.tester.pump();
      await app.tap(find.bySemanticsLabel('Send message'));
      await see('assistant-safety-reply');
      await app.tap(find.text('Need urgent help?'));
      await see('assistant-urgent-help');
    });
    pictures('typing the year of birth', (app) async {
      final see = _pictures(app);
      await app.seed(settings: onboarded);
      await app.start(textScale: _text.toDouble());
      await app.open(Routes.details);
      await app.tap(find.text('Year of birth'));
      await see('year-wheel');
      await app.tap(find.text('Type the year'));
      await app.tester.enterText(find.byType(TextField), '2014');
      await app.tap(find.text('OK'));
      await see('year-typed');
    });
    pictures('the assistant of someone under 18', (app) async {
      await app.seed(settings: {...onboarded, SK.birthYear: '2011'});
      await app.start(textScale: _text.toDouble());
      await app.open(Routes.assistant);
      await _pictures(app)('assistant-adults-only');
    });
  }, skip: _folder.isEmpty);
}
