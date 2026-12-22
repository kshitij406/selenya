import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Loads `test/fixtures/<name>.json` written by app/scripts/fixtures.
List<Map<String, dynamic>> loadFixtureCases(String name) =>
    ((jsonDecode(File('test/fixtures/$name.json').readAsStringSync())
                as Map)['cases']
            as List)
        .cast<Map<String, dynamic>>();

/// Deep JSON equality; numbers compare within [tolerance] (float drift only).
/// Keys absent in [expected] (JS `undefined`) must be absent or null in
/// [actual].
void expectJsonMatches(
  Object? actual,
  Object? expected, {
  String path = r'$',
  double tolerance = 1e-9,
}) {
  if (expected is num && actual is num) {
    expect(actual, closeTo(expected, tolerance), reason: path);
  } else if (expected is Map) {
    expect(actual, isA<Map>(), reason: path);
    final a = actual as Map;
    for (final key in {...expected.keys, ...a.keys}) {
      if (!expected.containsKey(key)) {
        expect(a[key], isNull, reason: '$path.$key (absent in TS output)');
        continue;
      }
      expectJsonMatches(
        a[key],
        expected[key],
        path: '$path.$key',
        tolerance: tolerance,
      );
    }
  } else if (expected is List) {
    expect(actual, isA<List>(), reason: path);
    final a = actual as List;
    expect(a.length, expected.length, reason: '$path.length');
    for (var i = 0; i < expected.length; i++) {
      expectJsonMatches(
        a[i],
        expected[i],
        path: '$path[$i]',
        tolerance: tolerance,
      );
    }
  } else {
    expect(actual, expected, reason: path);
  }
}
