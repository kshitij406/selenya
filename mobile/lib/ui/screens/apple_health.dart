import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/health_import.dart';
import '../../services/native_services.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'backup.dart' show clearedMessage;
import 'page_actions.dart';
import 'settings_actions.dart';

class AppleHealthScreen extends ConsumerStatefulWidget {
  const AppleHealthScreen({super.key});
  @override
  ConsumerState<AppleHealthScreen> createState() => _AppleHealthScreenState();
}

class _AppleHealthScreenState extends ConsumerState<AppleHealthScreen>
    with PageActions {
  List<HealthImportConflict> _conflicts = const [];

  String _reviewed(HealthImportResult result, String noun, String keptNoun) {
    String counted(int count, String word) =>
        '$count $word${count == 1 ? '' : 's'}';
    final kept = result.skippedConflicts.length;
    final deleted = result.deletedDays;
    return 'Reviewed ${counted(result.uniqueSamples, noun)}; '
        '${counted(result.changedLogs.length, 'day')} added or updated.'
        '${kept == 0 ? '' : ' Kept ${counted(kept, keptNoun)}.'}'
        '${deleted == 0 ? '' : ' Left out ${counted(deleted, 'day')} you deleted.'}';
  }

  Future<void> _importPeriods() => run(() async {
    final store = ref.read(storeProvider);
    final (status, result) = await importApplePeriods(
      ref.read(healthDataProvider),
      store,
      ref.read(todayProvider),
    );
    if (status.authorization != 'unavailable') {
      await recordHealthDecision(
        store,
        status.authorization,
        ref.read(clockProvider)(),
      );
    }
    ref.invalidate(deviceFactsProvider);
    if (result == null) {
      return status.reason ?? 'Apple Health period import is unavailable.';
    }
    if (mounted) setState(() => _conflicts = result.skippedConflicts);
    return result.samplesReceived == 0
        ? 'Apple Health returned no period records. For privacy, iOS does not reveal whether access was denied or Health has no menstrual-flow history.'
        : _reviewed(
            result,
            'Apple Health period record',
            'manually entered period value',
          );
  }, failure: 'Apple Health period import failed.');

  Future<void> _importHealth() => run(() async {
    final store = ref.read(storeProvider);
    final health = ref.read(healthDataProvider);
    final today = ref.read(todayProvider);
    var status = await health.status();
    if (!status.available) {
      return status.reason ??
          'Health data import is not available on this device.';
    }
    status = await health.requestAccess(healthDataTypes);
    await recordHealthDecision(
      store,
      status.authorization,
      ref.read(clockProvider)(),
    );
    ref.invalidate(deviceFactsProvider);
    if (const {'denied', 'unavailable'}.contains(status.authorization)) {
      return status.reason ?? 'Health permission was not granted.';
    }
    final samples = await health.importSamples(
      types: status.grantedTypes.isEmpty
          ? status.supportedTypes
          : status.grantedTypes,
      startDate: addDays(today, -365),
      endDate: today,
    );
    final result = await store.applyHealthSamples(samples, 'apple-health');
    if (mounted) setState(() => _conflicts = result.skippedConflicts);
    return samples.isEmpty
        ? 'Apple Health returned no records. For privacy, iOS does not reveal whether access was denied or the selected categories are empty.'
        : _reviewed(result, 'health sample', 'manually entered value');
  }, failure: 'Health import failed.');

  Future<void> _clearImports() => run(() async {
    final result = await ref.read(storeProvider).clearHealthImports();
    if (mounted) setState(() => _conflicts = const []);
    return clearedMessage(result);
  }, failure: 'Could not clear imported health data.');

  @override
  Widget build(BuildContext context) {
    final health = ref.watch(deviceFactsProvider).value?.health;
    final available = health?.available ?? false;
    return SubScreen(
      title: 'Apple Health',
      children: [
        RowsCard(
          rows: [
            CardRow(
              title: 'Import period history from Apple Health',
              text: busy
                  ? 'Working…'
                  : available
                  ? 'Up to 2 years'
                  : 'Unavailable',
              glyph: Glyphs.flow,
              onTap: busy ? null : _importPeriods,
            ),
            CardRow(
              title: 'Import other Apple Health data',
              text: busy
                  ? 'Working…'
                  : !available
                  ? 'Unavailable'
                  : switch (health!.authorization) {
                      'granted' => 'Connected',
                      'requested' => 'Requested',
                      _ => 'Connect',
                    },
              glyph: Glyphs.heart,
              onTap: busy ? null : _importHealth,
            ),
          ],
        ),
        if (_conflicts.isNotEmpty) _conflictCard(),
        RowsCard(
          rows: [
            CardRow(
              title: 'Clear imported health data',
              text: 'Keeps your own entries',
              glyph: Glyphs.delete,
              onTap: busy ? null : _clearImports,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Health imports are read-only, permission-scoped, and copied into your local Selenya timeline. Manual entries are never silently replaced, and nothing is uploaded by this step.',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
      ],
    );
  }

  Widget _conflictCard() {
    const names = {
      'flow': 'Flow',
      'bbt': 'Basal body temperature',
      'opk': 'Ovulation test',
      'weightKg': 'Weight',
      'sleepMinutes': 'Sleep',
      'steps': 'Steps',
    };
    final day = DateFormat.MMMd(Localizations.localeOf(context).toString());
    final hidden = _conflicts.length - 20;
    return NoticeCard(
      title: 'Kept your entry over the import',
      text: 'These days already had a value you entered yourself, so the imported value was not applied:',
      points: [
        for (final conflict in _conflicts.take(20))
          '${day.format(dateOf(conflict.date))}: ${names[conflict.field] ?? conflict.field}',
      ],
      small: hidden > 0 ? 'and $hidden more.' : null,
    );
  }
}
