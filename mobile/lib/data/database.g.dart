// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $EncryptedRecordsTable extends EncryptedRecords
    with TableInfo<$EncryptedRecordsTable, EncryptedRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EncryptedRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ivMeta = const VerificationMeta('iv');
  @override
  late final GeneratedColumn<Uint8List> iv = GeneratedColumn<Uint8List>(
    'iv',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<Uint8List> data = GeneratedColumn<Uint8List>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, id, iv, data];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'encrypted_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<EncryptedRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('iv')) {
      context.handle(_ivMeta, iv.isAcceptableOrUnknown(data['iv']!, _ivMeta));
    } else if (isInserting) {
      context.missing(_ivMeta);
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, id};
  @override
  EncryptedRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EncryptedRow(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      iv: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}iv'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}data'],
      )!,
    );
  }

  @override
  $EncryptedRecordsTable createAlias(String alias) {
    return $EncryptedRecordsTable(attachedDatabase, alias);
  }
}

class EncryptedRow extends DataClass implements Insertable<EncryptedRow> {
  final String kind;
  final String id;
  final Uint8List iv;
  final Uint8List data;
  const EncryptedRow({
    required this.kind,
    required this.id,
    required this.iv,
    required this.data,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['id'] = Variable<String>(id);
    map['iv'] = Variable<Uint8List>(iv);
    map['data'] = Variable<Uint8List>(data);
    return map;
  }

  EncryptedRecordsCompanion toCompanion(bool nullToAbsent) {
    return EncryptedRecordsCompanion(
      kind: Value(kind),
      id: Value(id),
      iv: Value(iv),
      data: Value(data),
    );
  }

  factory EncryptedRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EncryptedRow(
      kind: serializer.fromJson<String>(json['kind']),
      id: serializer.fromJson<String>(json['id']),
      iv: serializer.fromJson<Uint8List>(json['iv']),
      data: serializer.fromJson<Uint8List>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'id': serializer.toJson<String>(id),
      'iv': serializer.toJson<Uint8List>(iv),
      'data': serializer.toJson<Uint8List>(data),
    };
  }

  EncryptedRow copyWith({
    String? kind,
    String? id,
    Uint8List? iv,
    Uint8List? data,
  }) => EncryptedRow(
    kind: kind ?? this.kind,
    id: id ?? this.id,
    iv: iv ?? this.iv,
    data: data ?? this.data,
  );
  EncryptedRow copyWithCompanion(EncryptedRecordsCompanion data) {
    return EncryptedRow(
      kind: data.kind.present ? data.kind.value : this.kind,
      id: data.id.present ? data.id.value : this.id,
      iv: data.iv.present ? data.iv.value : this.iv,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EncryptedRow(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('iv: $iv, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    kind,
    id,
    $driftBlobEquality.hash(iv),
    $driftBlobEquality.hash(data),
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EncryptedRow &&
          other.kind == this.kind &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.iv, this.iv) &&
          $driftBlobEquality.equals(other.data, this.data));
}

class EncryptedRecordsCompanion extends UpdateCompanion<EncryptedRow> {
  final Value<String> kind;
  final Value<String> id;
  final Value<Uint8List> iv;
  final Value<Uint8List> data;
  final Value<int> rowid;
  const EncryptedRecordsCompanion({
    this.kind = const Value.absent(),
    this.id = const Value.absent(),
    this.iv = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EncryptedRecordsCompanion.insert({
    required String kind,
    required String id,
    required Uint8List iv,
    required Uint8List data,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       id = Value(id),
       iv = Value(iv),
       data = Value(data);
  static Insertable<EncryptedRow> custom({
    Expression<String>? kind,
    Expression<String>? id,
    Expression<Uint8List>? iv,
    Expression<Uint8List>? data,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (id != null) 'id': id,
      if (iv != null) 'iv': iv,
      if (data != null) 'data': data,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EncryptedRecordsCompanion copyWith({
    Value<String>? kind,
    Value<String>? id,
    Value<Uint8List>? iv,
    Value<Uint8List>? data,
    Value<int>? rowid,
  }) {
    return EncryptedRecordsCompanion(
      kind: kind ?? this.kind,
      id: id ?? this.id,
      iv: iv ?? this.iv,
      data: data ?? this.data,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (iv.present) {
      map['iv'] = Variable<Uint8List>(iv.value);
    }
    if (data.present) {
      map['data'] = Variable<Uint8List>(data.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EncryptedRecordsCompanion(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('iv: $iv, ')
          ..write('data: $data, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MilestonesTable extends Milestones
    with TableInfo<$MilestonesTable, Milestone> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MilestonesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  @override
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [name, outcome];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'milestones';
  @override
  VerificationContext validateIntegrity(
    Insertable<Milestone> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  Milestone map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Milestone(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
    );
  }

  @override
  $MilestonesTable createAlias(String alias) {
    return $MilestonesTable(attachedDatabase, alias);
  }
}

class Milestone extends DataClass implements Insertable<Milestone> {
  final String name;
  final String outcome;
  const Milestone({required this.name, required this.outcome});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['outcome'] = Variable<String>(outcome);
    return map;
  }

  MilestonesCompanion toCompanion(bool nullToAbsent) {
    return MilestonesCompanion(name: Value(name), outcome: Value(outcome));
  }

  factory Milestone.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Milestone(
      name: serializer.fromJson<String>(json['name']),
      outcome: serializer.fromJson<String>(json['outcome']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'outcome': serializer.toJson<String>(outcome),
    };
  }

  Milestone copyWith({String? name, String? outcome}) =>
      Milestone(name: name ?? this.name, outcome: outcome ?? this.outcome);
  Milestone copyWithCompanion(MilestonesCompanion data) {
    return Milestone(
      name: data.name.present ? data.name.value : this.name,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Milestone(')
          ..write('name: $name, ')
          ..write('outcome: $outcome')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, outcome);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Milestone &&
          other.name == this.name &&
          other.outcome == this.outcome);
}

class MilestonesCompanion extends UpdateCompanion<Milestone> {
  final Value<String> name;
  final Value<String> outcome;
  final Value<int> rowid;
  const MilestonesCompanion({
    this.name = const Value.absent(),
    this.outcome = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MilestonesCompanion.insert({
    required String name,
    required String outcome,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       outcome = Value(outcome);
  static Insertable<Milestone> custom({
    Expression<String>? name,
    Expression<String>? outcome,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (outcome != null) 'outcome': outcome,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MilestonesCompanion copyWith({
    Value<String>? name,
    Value<String>? outcome,
    Value<int>? rowid,
  }) {
    return MilestonesCompanion(
      name: name ?? this.name,
      outcome: outcome ?? this.outcome,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MilestonesCompanion(')
          ..write('name: $name, ')
          ..write('outcome: $outcome, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $EncryptedRecordsTable encryptedRecords = $EncryptedRecordsTable(
    this,
  );
  late final $MilestonesTable milestones = $MilestonesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    encryptedRecords,
    milestones,
  ];
}

typedef $$EncryptedRecordsTableCreateCompanionBuilder =
    EncryptedRecordsCompanion Function({
      required String kind,
      required String id,
      required Uint8List iv,
      required Uint8List data,
      Value<int> rowid,
    });
typedef $$EncryptedRecordsTableUpdateCompanionBuilder =
    EncryptedRecordsCompanion Function({
      Value<String> kind,
      Value<String> id,
      Value<Uint8List> iv,
      Value<Uint8List> data,
      Value<int> rowid,
    });

class $$EncryptedRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $EncryptedRecordsTable> {
  $$EncryptedRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get iv => $composableBuilder(
    column: $table.iv,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EncryptedRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $EncryptedRecordsTable> {
  $$EncryptedRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get iv => $composableBuilder(
    column: $table.iv,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EncryptedRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EncryptedRecordsTable> {
  $$EncryptedRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get iv =>
      $composableBuilder(column: $table.iv, builder: (column) => column);

  GeneratedColumn<Uint8List> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$EncryptedRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EncryptedRecordsTable,
          EncryptedRow,
          $$EncryptedRecordsTableFilterComposer,
          $$EncryptedRecordsTableOrderingComposer,
          $$EncryptedRecordsTableAnnotationComposer,
          $$EncryptedRecordsTableCreateCompanionBuilder,
          $$EncryptedRecordsTableUpdateCompanionBuilder,
          (
            EncryptedRow,
            BaseReferences<_$AppDatabase, $EncryptedRecordsTable, EncryptedRow>,
          ),
          EncryptedRow,
          PrefetchHooks Function()
        > {
  $$EncryptedRecordsTableTableManager(
    _$AppDatabase db,
    $EncryptedRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EncryptedRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EncryptedRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EncryptedRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kind = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<Uint8List> iv = const Value.absent(),
                Value<Uint8List> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EncryptedRecordsCompanion(
                kind: kind,
                id: id,
                iv: iv,
                data: data,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String kind,
                required String id,
                required Uint8List iv,
                required Uint8List data,
                Value<int> rowid = const Value.absent(),
              }) => EncryptedRecordsCompanion.insert(
                kind: kind,
                id: id,
                iv: iv,
                data: data,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EncryptedRecordsTable, EncryptedRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EncryptedRecordsTable,
                    EncryptedRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EncryptedRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EncryptedRecordsTable,
      EncryptedRow,
      $$EncryptedRecordsTableFilterComposer,
      $$EncryptedRecordsTableOrderingComposer,
      $$EncryptedRecordsTableAnnotationComposer,
      $$EncryptedRecordsTableCreateCompanionBuilder,
      $$EncryptedRecordsTableUpdateCompanionBuilder,
      (
        EncryptedRow,
        BaseReferences<_$AppDatabase, $EncryptedRecordsTable, EncryptedRow>,
      ),
      EncryptedRow,
      PrefetchHooks Function()
    >;
typedef $$MilestonesTableCreateCompanionBuilder = MilestonesCompanion Function({
  required String name,
  required String outcome,
  Value<int> rowid,
});
typedef $$MilestonesTableUpdateCompanionBuilder = MilestonesCompanion Function({
  Value<String> name,
  Value<String> outcome,
  Value<int> rowid,
});

class $$MilestonesTableFilterComposer
    extends Composer<_$AppDatabase, $MilestonesTable> {
  $$MilestonesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MilestonesTableOrderingComposer
    extends Composer<_$AppDatabase, $MilestonesTable> {
  $$MilestonesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MilestonesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MilestonesTable> {
  $$MilestonesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);
}

class $$MilestonesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MilestonesTable,
          Milestone,
          $$MilestonesTableFilterComposer,
          $$MilestonesTableOrderingComposer,
          $$MilestonesTableAnnotationComposer,
          $$MilestonesTableCreateCompanionBuilder,
          $$MilestonesTableUpdateCompanionBuilder,
          (
            Milestone,
            BaseReferences<_$AppDatabase, $MilestonesTable, Milestone>,
          ),
          Milestone,
          PrefetchHooks Function()
        > {
  $$MilestonesTableTableManager(_$AppDatabase db, $MilestonesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MilestonesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MilestonesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MilestonesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> name = const Value.absent(),
            Value<String> outcome = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MilestonesCompanion(name: name, outcome: outcome, rowid: rowid),
          createCompanionCallback:
              ({
                required String name,
                required String outcome,
                Value<int> rowid = const Value.absent(),
              }) => MilestonesCompanion.insert(
                name: name,
                outcome: outcome,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MilestonesTable, Milestone>(table),
                  BaseReferences<_$AppDatabase, $MilestonesTable, Milestone>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MilestonesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MilestonesTable,
      Milestone,
      $$MilestonesTableFilterComposer,
      $$MilestonesTableOrderingComposer,
      $$MilestonesTableAnnotationComposer,
      $$MilestonesTableCreateCompanionBuilder,
      $$MilestonesTableUpdateCompanionBuilder,
      (Milestone, BaseReferences<_$AppDatabase, $MilestonesTable, Milestone>),
      Milestone,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$EncryptedRecordsTableTableManager get encryptedRecords =>
      $$EncryptedRecordsTableTableManager(_db, _db.encryptedRecords);
  $$MilestonesTableTableManager get milestones =>
      $$MilestonesTableTableManager(_db, _db.milestones);
}
