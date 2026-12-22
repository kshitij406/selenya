import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/setting_keys.dart';
import '../components/dialogs.dart';
import '../design/rows.dart';

/// Light, dark, or the same as the phone.
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  static String nameOf(Brightness? choice) => switch (choice) {
    null => 'Match phone',
    Brightness.light => 'Light',
    Brightness.dark => 'Dark',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(appearanceProvider);
    final store = ref.watch(storeProvider);
    return SubScreen(
      title: 'Appearance',
      children: [
        RowsCard(
          rows: [
            for (final choice in [null, Brightness.light, Brightness.dark])
              CheckRow(
                title: nameOf(choice),
                text: choice == null ? 'Changes when your phone does' : null,
                selected: choice == chosen,
                onTap: () => trySave(
                  context,
                  () => choice == null
                      ? store.removeSetting(SK.appearance)
                      : store.setSetting(SK.appearance, choice.name),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
