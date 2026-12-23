import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/haptics.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../../support/ui.dart' show usePhone;

bool _loaded = false;

Future<void> loadDesignFonts() async {
  if (_loaded) return;
  _loaded = true;
  for (final family in ['Inter', 'Nunito']) {
    await (FontLoader(
      family,
    )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
  }
}

/// Shows [child] on a card-coloured page with the design's theme.
Future<void> pumpPart(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  Size size = const Size(390, 844),
  bool reducedMotion = false,
}) async {
  await tester.runAsync(loadDesignFonts);
  usePhone(tester, size: size);
  final platform = tester.platformDispatcher
    ..textScaleFactorTestValue = textScale;
  addTearDown(platform.clearTextScaleFactorTestValue);
  if (reducedMotion) {
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: designTheme(brightness),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Shows a whole [screen], as the gallery does.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
}) async {
  await tester.runAsync(loadDesignFonts);
  usePhone(tester, size: size);
  await tester.pumpWidget(
    MaterialApp(
      theme: designTheme(brightness),
      locale: const Locale('en', 'GB'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en', 'GB')],
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The names of the effects sent to the phone since this was called.
List<String> recordHaptics(WidgetTester tester) {
  final played = <String>[];
  // Nothing of an earlier test may still count as playing.
  Haptics.stop();
  Haptics.level = HapticLevel.full;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    Haptics.channel,
    (call) async {
      if (call.method == 'play') {
        played.add((call.arguments as Map)['name'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Haptics.channel,
      null,
    ),
  );
  return played;
}
