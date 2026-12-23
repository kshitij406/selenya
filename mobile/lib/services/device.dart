import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The app icons to choose from. Names match AppIcon.kt and AppDelegate.swift.
enum AppIconChoice {
  selenya('Selenya'),
  pride('Pride'),
  trans('Trans');

  const AppIconChoice(this.label);
  final String label;
}

/// Small platform services the screens need. Replaced as a whole in tests.
class DeviceServices {
  const DeviceServices();
  static const _channel = MethodChannel('app.lunara.mobile/device');
  static const _icon = MethodChannel('app.lunara.mobile/icon');

  /// The icon in use, or null where it cannot be changed. The system remembers
  /// it. Never save it, so it stays out of exports, backups and requests.
  Future<AppIconChoice?> appIcon() async => AppIconChoice.values
      .asNameMap()[await _icon.invokeMethod<String>('current')];

  Future<void> setAppIcon(AppIconChoice icon) =>
      _icon.invokeMethod<void>('set', {'name': icon.name});

  /// Time since the phone started. Changing the phone's clock does not touch it.
  Future<Duration> uptime() async =>
      Duration(milliseconds: (await _channel.invokeMethod<int>('uptime'))!);

  /// The IANA name of the device's time zone, such as `Europe/Paris`.
  Future<String> timeZone() async =>
      await _channel.invokeMethod<String>('timeZone') ?? 'UTC';

  /// Whether a reminder or the widget started the app. It then goes straight to
  /// what was tapped.
  Future<bool> openedDirectly() async => Platform.isIOS
      ? (await FlutterLocalNotificationsPlugin()
                    .getNotificationAppLaunchDetails())
                ?.didNotificationLaunchApp ??
            false
      : await _channel.invokeMethod<bool>('openedDirectly') ?? false;

  /// Keeps pages out of the app switcher while a PIN is set. Android 13 and
  /// later always does. Before that, it also blocks screenshots.
  Future<void> hidePages({required bool hide}) =>
      _channel.invokeMethod<void>('hidePages', hide);

  /// Sharing and picking leave readable copies in the app's temporary folder.
  /// Runs at every start and after "Delete all data", never right after sharing,
  /// because the other app may still be reading its copy.
  Future<void> clearTemporaryFiles() async {
    try {
      for (final folder in await _temporaryFolders()) {
        await for (final item in folder.list()) {
          await item.delete(recursive: true);
        }
      }
    } on Exception {
      // Must not keep the app from opening. Tried again at the next start.
    }
  }

  /// Empty on a computer, where every program shares the temporary folder.
  Future<List<Directory>> _temporaryFolders() async => [
    if (Platform.isAndroid || Platform.isIOS) await getTemporaryDirectory(),
    // On an iPhone the call above gives the cache, and picked files go here.
    if (Platform.isIOS) Directory.systemTemp,
  ];

  /// Hands a file to the system share sheet, where it can be saved.
  Future<void> shareFile(String name, String text, String mimeType) =>
      SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(utf8.encode(text), name: name, mimeType: mimeType),
          ],
          fileNameOverrides: [name],
        ),
      );

  /// The text of a file the user picks, or null when they cancel.
  Future<String?> pickTextFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'JSON',
          extensions: ['json'],
          // Some file providers report exports as plain text or as unknown.
          mimeTypes: [
            'application/json',
            'text/plain',
            'application/octet-stream',
          ],
          uniformTypeIdentifiers: ['public.json', 'public.text'],
        ),
      ],
    );
    if (file == null) return null;
    final text = await file.readAsString();
    // On a phone this is a copy, so it goes. A file elsewhere is the user's own.
    for (final folder in await _temporaryFolders()) {
      if (file.path.startsWith(folder.path)) {
        await File(file.path).delete();
        break;
      }
    }
    return text;
  }

  Future<bool> openLink(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
