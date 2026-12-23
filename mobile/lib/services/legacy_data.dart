import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The original app's database as it was stored: rows still encrypted.
class LegacyDatabase {
  const LegacyDatabase({
    required this.version,
    required this.counts,
    required this.tables,
  });

  /// IndexedDB version: ten times the version in app/src/db/schema.ts.
  final int version;

  /// Rows per table as counted by the database, to check [tables] against.
  final Map<String, int> counts;
  final Map<String, List<Map<String, Object?>>> tables;
}

/// The original app's data could not be read. [code] never holds user data.
class LegacyReadFailed implements Exception {
  const LegacyReadFailed(this.code);
  final String code;
  @override
  String toString() => 'LegacyReadFailed ($code)';
}

/// Reads what the original app left on this phone. Never changes it.
abstract interface class LegacyDataSource {
  /// Whether the original app may have left data. Cheap.
  Future<bool> exists();

  /// Null when the original was never opened, so it saved nothing.
  Future<LegacyDatabase?> read();
}

/// The native side is LegacyWebData.kt. Android only: the original was never
/// released on iOS.
class PlatformLegacyData implements LegacyDataSource {
  const PlatformLegacyData();
  static const _channel = MethodChannel('app.lunara.mobile/legacy');

  @override
  Future<bool> exists() async =>
      Platform.isAndroid && await _channel.invokeMethod<bool>('exists') == true;

  @override
  Future<LegacyDatabase?> read() async {
    final Map<String, Object?>? reply;
    try {
      reply = await _channel.invokeMapMethod<String, Object?>('read');
    } on PlatformException catch (error) {
      throw LegacyReadFailed(error.message ?? error.code);
    }
    if (reply == null) return null;
    final counts = (jsonDecode(reply['counts']! as String) as Map)
        .cast<String, int>();
    final tables = {
      for (final table in counts.keys) table: <Map<String, Object?>>[],
    };
    for (final chunk in (reply['chunks']! as List).cast<Map>()) {
      final rows = jsonDecode(chunk['rows'] as String) as List;
      tables[chunk['table']]!.addAll(rows.cast<Map<String, Object?>>());
    }
    return LegacyDatabase(
      version: reply['version']! as int,
      counts: counts,
      tables: tables,
    );
  }
}
