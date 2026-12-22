import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/theme.dart';

bool _fontsLoaded = false;

/// Loads the bundled fonts, so text has its real size in tests.
Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  for (final (family, files) in [
    ('Newsreader', ['Newsreader', 'Newsreader-Italic']),
    ('Figtree', ['Figtree']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
}

/// A 412×915 phone, the size of the emulator used for screenshots.
void usePhone(WidgetTester tester, {Size size = const Size(412, 915)}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<void> pumpScreen(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
}) async {
  await tester.runAsync(loadFonts);
  await tester.pump();
  usePhone(tester);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}
