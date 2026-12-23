import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../../services/device.dart';
import '../design/card.dart';
import '../design/rows.dart';
import 'page_actions.dart';

/// Picks the app icon. Says what may happen before anything changes.
class AppIconScreen extends ConsumerStatefulWidget {
  const AppIconScreen({super.key});
  @override
  ConsumerState<AppIconScreen> createState() => _AppIconScreenState();
}

class _AppIconScreenState extends ConsumerState<AppIconScreen>
    with PageActions {
  Future<void> _pick(AppIconChoice icon) => run(() async {
    await ref.read(deviceProvider).setAppIcon(icon);
    ref.invalidate(appIconProvider);
    return 'App icon changed to ${icon.label}.';
  }, failure: 'The app icon could not be changed.');

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(appIconProvider).value;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return SubScreen(
      title: 'App icon',
      children: [
        NoticeCard(
          title: 'Before you change it',
          text:
              '${ios ? '' : 'Changing the icon may close Selenya or remove its shortcut from your home screen. '
                        'You can add the shortcut again from the app drawer. Your data is not affected. '}'
              'The choice stays on this phone.',
        ),
        RowsCard(
          rows: [
            for (final icon in AppIconChoice.values)
              CheckRow(
                title: icon.label,
                selected: icon == current,
                onTap: icon == current ? null : () => _pick(icon),
                leading: Image.asset(
                  'assets/app_icons/${icon.name}.png',
                  width: 52,
                  height: 52,
                  excludeFromSemantics: true,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
