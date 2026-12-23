import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/setting_keys.dart';
import '../components/dialogs.dart';
import '../design/grow_route.dart';
import '../design/glyphs.dart';
import '../design/card.dart';
import '../design/haptics.dart';
import '../design/lab.dart';
import '../design/rows.dart';
import 'feel_lab.dart';

/// Full, light or off.
class HapticsScreen extends ConsumerWidget {
  const HapticsScreen({super.key});

  static String nameOf(HapticLevel level) => switch (level) {
    HapticLevel.full => 'Full',
    HapticLevel.light => 'Light',
    HapticLevel.off => 'Off',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(hapticLevelProvider);
    final store = ref.watch(storeProvider);
    return SubScreen(
      title: 'Haptics',
      children: [
        RowsCard(
          rows: [
            for (final level in HapticLevel.values)
              CheckRow(
                title: nameOf(level),
                text: switch (level) {
                  HapticLevel.full => 'You feel each step and each save',
                  HapticLevel.light => 'Weaker, and no small ticks',
                  HapticLevel.off => 'Selenya never vibrates when you touch it',
                },
                selected: level == chosen,
                onTap: () => trySave(
                  context,
                  () => level == HapticLevel.full
                      ? store.removeSetting(SK.haptics)
                      : store.setSetting(SK.haptics, level.name),
                ),
              ),
          ],
        ),
        if (Lab.on)
          RowsCard(
            rows: [
              CardRow(
                title: 'Feel lab',
                text: 'Only in test builds',
                glyph: Glyphs.edit,
                onTap: () =>
                    Navigator.of(context)
                        .push(GrowRoute<void>(builder: (_) => const FeelLab())),
              ),
            ],
          ),
      ],
    );
  }
}
