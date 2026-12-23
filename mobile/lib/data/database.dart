import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// Every record of every kind, encrypted. Only the kind and the primary key
/// (a date, setting name or id) are readable, as in the original database.
@DataClassName('EncryptedRow')
class EncryptedRecords extends Table {
  TextColumn get kind => text()();
  TextColumn get id => text()();
  BlobColumn get iv => blob()();
  BlobColumn get data => blob()();

  @override
  Set<Column<Object>> get primaryKey => {kind, id};
}

/// Things this installation has done once, such as moving the original app's
/// data over. Holds no health data. "Delete all data" keeps it, or the next
/// start would bring the deleted data back.
@DataClassName('Milestone')
class Milestones extends Table {
  TextColumn get name => text()();
  TextColumn get outcome => text()();

  @override
  Set<Column<Object>> get primaryKey => {name};
}

@DriftDatabase(tables: [EncryptedRecords, Milestones])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// The database file in the app's private storage.
  factory AppDatabase.onDevice() => AppDatabase(
    LazyDatabase(() async {
      final directory = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
        File(p.join(directory.path, 'selenya.sqlite')),
      );
    }),
  );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(milestones);
    },
  );
}
