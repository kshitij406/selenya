import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:selenya/services/device.dart';

/// iPhone only. On Android, switching the icon can close the app.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app icon changes and changes back', (_) async {
    const device = DeviceServices();
    for (final icon in [
      AppIconChoice.pride,
      AppIconChoice.trans,
      AppIconChoice.selenya,
    ]) {
      await device.setAppIcon(icon).timeout(const Duration(seconds: 30));
      expect(await device.appIcon(), icon);
    }
  });
}
