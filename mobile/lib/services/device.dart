import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Small platform services the screens need. Replaced as a whole in tests.
class DeviceServices {
  const DeviceServices();
  static const _channel = MethodChannel('app.lunara.mobile/device');

  /// The IANA name of the device's time zone, such as `Europe/Paris`.
  Future<String> timeZone() async =>
      await _channel.invokeMethod<String>('timeZone') ?? 'UTC';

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
    return file?.readAsString();
  }

  Future<bool> openLink(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
