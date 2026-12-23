import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/legacy_migration.dart';
import '../../data/transfer.dart';
import '../../domain/setting_keys.dart';
import '../components/dialogs.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'page_actions.dart';
import 'settings_actions.dart';

String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> with PageActions {
  Future<void> _export({required bool encrypted}) => run(
    () async {
      final store = ref.read(storeProvider);
      final device = ref.read(deviceProvider);
      final today = ref.read(todayProvider);
      const type = 'application/json';
      if (!encrypted) {
        await device.shareFile(
          'lunara-backup-$today.json',
          await exportFile(store),
          type,
        );
        return 'Exported. Save it somewhere safe.';
      }
      final passphrase = await promptDialog(
        context,
        title: 'Choose a passphrase',
        message: 'It encrypts this file. You will need it to import, and it cannot be recovered.',
        confirm: 'Export',
        secret: true,
      );
      if (passphrase == null) return null;
      await device.shareFile(
        'lunara-encrypted-$today.json',
        await encryptedExportFile(store, passphrase),
        type,
      );
      return 'Encrypted export saved.';
    },
    failure: 'The export could not be created.',
    celebrates: true,
  );

  /// A file can be older than what is on the phone.
  Future<ImportChoice?> _confirmImport(ImportPreview preview) async {
    if (!mounted) return null;
    return choiceDialog(
      context,
      title: 'Import ${_days(preview.days)}?',
      message:
          '${_days(preview.added)} would be added. '
          '${_days(preview.changed)} ${preview.changed == 1 ? 'differs' : 'differ'} '
          'from this phone.\n\n'
          '“Keep mine” adds what is missing. Where both have a date of change, '
          'the newer one stays. Without both dates, yours stays.\n\n'
          '“Replace with the file” takes every day, answer and setting from '
          'the file, even if yours is newer.\n\n'
          'A copy of what is here now is saved first, so you can undo this.',
      choices: const [
        (label: 'Keep mine', value: ImportChoice.keepNewer, danger: false),
        (
          label: 'Replace with the file',
          value: ImportChoice.useFile,
          danger: true,
        ),
      ],
    );
  }

  Future<bool?> _confirmDeleted(int days) async {
    if (!mounted) return null;
    return choiceDialog(
      context,
      title: 'Bring back ${_days(days)}?',
      message:
          'The file has ${_days(days)} that you deleted on this phone. They stay '
          'deleted unless you bring them back.',
      choices: const [
        (label: 'Keep them deleted', value: false, danger: false),
        (label: 'Bring them back', value: true, danger: false),
      ],
    );
  }

  Future<void> _undoImport(String when) => run(() async {
    final sure = await confirmDialog(
      context,
      title: 'Undo the last import?',
      message:
          'Everything goes back to how it was on $when. What you logged after '
          'that is removed. This cannot be undone.',
      confirm: 'Undo the import',
      danger: true,
    );
    if (!sure) return null;
    return await undoLastImport(ref.read(storeProvider))
        ? 'The import was undone.'
        : 'There is no import to undo.';
  }, failure: 'The import could not be undone. Nothing changed.');

  Future<void> _import() => run(
    () async {
      final text = await ref.read(deviceProvider).pickTextFile();
      if (text == null || !mounted) return null;
      final file = parseExportFile(text);
      final store = ref.read(storeProvider);
      if (!isEncryptedExport(file)) {
        final days = await applyImport(
          store,
          file,
          confirm: _confirmImport,
          confirmDeleted: _confirmDeleted,
        );
        return 'Imported ${_days(days)}.';
      }
      final passphrase = await promptDialog(
        context,
        title: 'Passphrase for this file',
        confirm: 'Import',
        secret: true,
      );
      if (passphrase == null) return null;
      final days = await decryptImport(
        store,
        file,
        passphrase,
        confirm: _confirmImport,
        confirmDeleted: _confirmDeleted,
      );
      return 'Imported ${_days(days)} from encrypted file.';
    },
    failure: 'Import failed.',
    celebrates: true,
  );

  Future<void> _restore(Map<String, String> settings) => run(
    () async {
      final endpoint = await promptDialog(
        context,
        title: 'Backup server address',
        message: 'The address you used when the backup was created.',
        initial: settings[SK.backupEndpoint] ?? '',
        keyboardType: TextInputType.url,
      );
      if (endpoint == null || !mounted) return null;
      final code = await promptDialog(
        context,
        title: 'Recovery code',
        confirm: 'Restore',
      );
      if (code == null) return null;
      return restoreCloudBackup(
        ref.read(storeProvider),
        ref.read(relayProvider),
        endpoint,
        code,
        confirm: _confirmImport,
        confirmDeleted: _confirmDeleted,
      );
    },
    failure: 'Restore failed.',
    celebrates: true,
  );

  Future<void> _clearImports() => run(
    () async =>
        clearedMessage(await ref.read(storeProvider).clearHealthImports()),
    failure: 'Could not clear imported health data.',
  );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const LoadingPage(label: 'Loading backup and export');
    }
    final unreadable = leftBehind(settings).length;
    // On iPhone this is on the Apple Health page.
    final imported =
        defaultTargetPlatform != TargetPlatform.iOS &&
        (ref.watch(logsProvider).value ?? const []).any(
          (log) => log.healthImports?.isNotEmpty ?? false,
        );
    final soft = Palette.of(context).soft;
    final undo = switch (ref.watch(importCopyProvider).value) {
      final time? => DateFormat.yMMMd(
        Localizations.localeOf(context).toString(),
      ).add_jm().format(time),
      null => null,
    };
    return SubScreen(
      title: 'Backup and export',
      children: [
        if (unreadable > 0)
          RowsCard(
            rows: [
              CardRow(
                title: unreadableTitle(unreadable),
                text: 'They are still in the old copy on this phone.',
                glyph: Glyphs.warning,
                onTap: () => context.push(Routes.unreadable),
              ),
            ],
          ),
        DesignCard(
          title: 'Save a copy',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s8,
            children: [
              PillButton(
                'Export encrypted',
                glyph: Glyphs.lock,
                look: ButtonLook.dark,
                onTap: busy ? null : () => _export(encrypted: true),
              ),
              PillButton(
                'Export a backup file',
                look: ButtonLook.plain,
                onTap: busy ? null : () => _export(encrypted: false),
              ),
              Text(
                'The backup file is not encrypted. Anyone who opens it can read it.',
                style: TypeScale.small.copyWith(color: soft),
              ),
            ],
          ),
        ),
        RowsCard(
          title: 'Bring it back',
          rows: [
            CardRow(
              title: 'Import from file',
              text: 'A file exported earlier',
              glyph: Glyphs.article,
              onTap: _import,
            ),
            CardRow(
              title: 'Restore from cloud backup',
              text: 'With your recovery code',
              glyph: Glyphs.backup,
              onTap: () => _restore(settings),
            ),
            if (undo != null)
              CardRow(
                title: 'Undo the last import',
                text: 'Goes back to how it was on $undo',
                glyph: Glyphs.back,
                onTap: () => _undoImport(undo),
              ),
          ],
        ),
        if (imported)
          RowsCard(
            title: 'Imported health data',
            rows: [
              CardRow(
                title: 'Clear imported health data',
                text: 'Keeps your own entries',
                glyph: Glyphs.delete,
                onTap: _clearImports,
              ),
            ],
          ),
      ],
    );
  }
}

String unreadableTitle(int count) => count == 1
    ? '1 record could not be read'
    : '$count records could not be read';

String clearedMessage(({int daysChanged, int fieldsCleared}) result) {
  if (result.fieldsCleared == 0) return 'No imported values to clear.';
  String counted(int count, String word) =>
      '$count $word${count == 1 ? '' : 's'}';
  return 'Cleared ${counted(result.fieldsCleared, 'imported value')} across ${counted(result.daysChanged, 'day')}. Manually entered values were not touched.';
}

/// Old records that could not be read when the data moved.
class UnreadableScreen extends ConsumerStatefulWidget {
  const UnreadableScreen({super.key});
  @override
  ConsumerState<UnreadableScreen> createState() => _UnreadableScreenState();
}

class _UnreadableScreenState extends ConsumerState<UnreadableScreen>
    with PageActions {
  Future<void> _retry() => run(() async {
    final result = await retryLeftBehind(
      ref.read(storeProvider),
      ref.read(vaultProvider),
      ref.read(legacyDataProvider),
    );
    return switch (result) {
      (recovered: 0, remaining: _) =>
        'They still cannot be read. Nothing changed.',
      (recovered: final count, remaining: 0) =>
        'Everything was recovered: $count ${count == 1 ? 'record' : 'records'}.',
      (:final recovered, :final remaining) =>
        'Recovered $recovered. $remaining still cannot be read.',
    };
  }, failure: 'The old copy could not be opened. Nothing changed.');

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const LoadingPage(label: 'Loading records');
    }
    final records = leftBehind(settings);
    return SubScreen(
      title: 'Unreadable records',
      wraps: true,
      children: records.isEmpty
          ? const [
              NoticeCard(
                title: 'Nothing left behind',
                text: 'There are no unreadable records.',
              ),
            ]
          : [
              NoticeCard(
                title: 'Records left behind',
                text:
                    '${describeUnreadable(records)} They are still in the old copy on this phone. '
                    'Uninstalling Selenya or clearing its storage would delete that copy.',
                glyph: Glyphs.warning,
              ),
              PillButton(
                'Try to read them again',
                look: ButtonLook.dark,
                onTap: busy ? null : _retry,
              ),
            ],
    );
  }
}
