import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/device.dart';

import 'package:selenya/app/router.dart';

import '../support/app.dart';

void main() {
  Future<void> openIcons(TestApp app) async {
    await app.seed(settings: const {SK.onboarded: '1'});
    await app.start();
    await app.open(Routes.settings);
    await app.tester.ensureVisible(find.text('App icon'));
    await app.tap(find.text('App icon'));
  }

  testApp('an app icon can be picked, after a warning', (app) async {
    await openIcons(app);
    expect(find.textContaining('may close Selenya'), findsOneWidget);
    expect(app.device.icon, AppIconChoice.selenya);
    await app.tap(find.text('Pride'));
    expect(app.device.icon, AppIconChoice.pride);
    expect(find.text('Pride ›'), findsOneWidget);
  });

  testApp('cancelling keeps the icon', (app) async {
    await openIcons(app);
    await app.tap(find.text('Cancel'));
    expect(app.device.icon, AppIconChoice.selenya);
  });

  testApp('the icon is in no setting and no export', (app) async {
    await openIcons(app);
    await app.tap(find.text('Trans'));
    await app.tester.runAsync(() async {
      final settings = await app.store.settings();
      expect('$settings'.toLowerCase(), isNot(contains('trans')));
      final file = await exportFile(app.store);
      expect(file.toLowerCase(), isNot(contains('icon')));
    });
  });

  testApp('the row is hidden where the icon cannot change', (app) async {
    app.device.icon = null;
    await app.seed(settings: const {SK.onboarded: '1'});
    await app.start();
    await app.open(Routes.settings);
    expect(find.text('App icon', skipOffstage: false), findsNothing);
  });

  testApp('iPhone has no launcher warning', (app) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await openIcons(app);
      expect(find.textContaining('may close Selenya'), findsNothing);
      expect(find.text('Trans'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
