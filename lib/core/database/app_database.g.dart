// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $OfflineDocumentsTable extends OfflineDocuments
    with TableInfo<$OfflineDocumentsTable, OfflineDocument> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineDocumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _documentIdMeta = const VerificationMeta(
    'documentId',
  );
  @override
  late final GeneratedColumn<String> documentId = GeneratedColumn<String>(
    'document_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
    'downloaded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    documentId,
    title,
    localPath,
    downloadedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_documents';
  @override
  VerificationContext validateIntegrity(
    Insertable<OfflineDocument> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('document_id')) {
      context.handle(
        _documentIdMeta,
        documentId.isAcceptableOrUnknown(data['document_id']!, _documentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_documentIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {documentId};
  @override
  OfflineDocument map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineDocument(
      documentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}downloaded_at'],
      )!,
    );
  }

  @override
  $OfflineDocumentsTable createAlias(String alias) {
    return $OfflineDocumentsTable(attachedDatabase, alias);
  }
}

class OfflineDocument extends DataClass implements Insertable<OfflineDocument> {
  final String documentId;
  final String title;
  final String localPath;
  final DateTime downloadedAt;
  const OfflineDocument({
    required this.documentId,
    required this.title,
    required this.localPath,
    required this.downloadedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['document_id'] = Variable<String>(documentId);
    map['title'] = Variable<String>(title);
    map['local_path'] = Variable<String>(localPath);
    map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    return map;
  }

  OfflineDocumentsCompanion toCompanion(bool nullToAbsent) {
    return OfflineDocumentsCompanion(
      documentId: Value(documentId),
      title: Value(title),
      localPath: Value(localPath),
      downloadedAt: Value(downloadedAt),
    );
  }

  factory OfflineDocument.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineDocument(
      documentId: serializer.fromJson<String>(json['documentId']),
      title: serializer.fromJson<String>(json['title']),
      localPath: serializer.fromJson<String>(json['localPath']),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'documentId': serializer.toJson<String>(documentId),
      'title': serializer.toJson<String>(title),
      'localPath': serializer.toJson<String>(localPath),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
    };
  }

  OfflineDocument copyWith({
    String? documentId,
    String? title,
    String? localPath,
    DateTime? downloadedAt,
  }) => OfflineDocument(
    documentId: documentId ?? this.documentId,
    title: title ?? this.title,
    localPath: localPath ?? this.localPath,
    downloadedAt: downloadedAt ?? this.downloadedAt,
  );
  OfflineDocument copyWithCompanion(OfflineDocumentsCompanion data) {
    return OfflineDocument(
      documentId: data.documentId.present
          ? data.documentId.value
          : this.documentId,
      title: data.title.present ? data.title.value : this.title,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineDocument(')
          ..write('documentId: $documentId, ')
          ..write('title: $title, ')
          ..write('localPath: $localPath, ')
          ..write('downloadedAt: $downloadedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(documentId, title, localPath, downloadedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineDocument &&
          other.documentId == this.documentId &&
          other.title == this.title &&
          other.localPath == this.localPath &&
          other.downloadedAt == this.downloadedAt);
}

class OfflineDocumentsCompanion extends UpdateCompanion<OfflineDocument> {
  final Value<String> documentId;
  final Value<String> title;
  final Value<String> localPath;
  final Value<DateTime> downloadedAt;
  final Value<int> rowid;
  const OfflineDocumentsCompanion({
    this.documentId = const Value.absent(),
    this.title = const Value.absent(),
    this.localPath = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineDocumentsCompanion.insert({
    required String documentId,
    required String title,
    required String localPath,
    required DateTime downloadedAt,
    this.rowid = const Value.absent(),
  }) : documentId = Value(documentId),
       title = Value(title),
       localPath = Value(localPath),
       downloadedAt = Value(downloadedAt);
  static Insertable<OfflineDocument> custom({
    Expression<String>? documentId,
    Expression<String>? title,
    Expression<String>? localPath,
    Expression<DateTime>? downloadedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (documentId != null) 'document_id': documentId,
      if (title != null) 'title': title,
      if (localPath != null) 'local_path': localPath,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineDocumentsCompanion copyWith({
    Value<String>? documentId,
    Value<String>? title,
    Value<String>? localPath,
    Value<DateTime>? downloadedAt,
    Value<int>? rowid,
  }) {
    return OfflineDocumentsCompanion(
      documentId: documentId ?? this.documentId,
      title: title ?? this.title,
      localPath: localPath ?? this.localPath,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (documentId.present) {
      map['document_id'] = Variable<String>(documentId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineDocumentsCompanion(')
          ..write('documentId: $documentId, ')
          ..write('title: $title, ')
          ..write('localPath: $localPath, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $OfflineDocumentsTable offlineDocuments = $OfflineDocumentsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [offlineDocuments];
}

typedef $$OfflineDocumentsTableCreateCompanionBuilder =
    OfflineDocumentsCompanion Function({
      required String documentId,
      required String title,
      required String localPath,
      required DateTime downloadedAt,
      Value<int> rowid,
    });
typedef $$OfflineDocumentsTableUpdateCompanionBuilder =
    OfflineDocumentsCompanion Function({
      Value<String> documentId,
      Value<String> title,
      Value<String> localPath,
      Value<DateTime> downloadedAt,
      Value<int> rowid,
    });

class $$OfflineDocumentsTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineDocumentsTable> {
  $$OfflineDocumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OfflineDocumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineDocumentsTable> {
  $$OfflineDocumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OfflineDocumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineDocumentsTable> {
  $$OfflineDocumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );
}

class $$OfflineDocumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OfflineDocumentsTable,
          OfflineDocument,
          $$OfflineDocumentsTableFilterComposer,
          $$OfflineDocumentsTableOrderingComposer,
          $$OfflineDocumentsTableAnnotationComposer,
          $$OfflineDocumentsTableCreateCompanionBuilder,
          $$OfflineDocumentsTableUpdateCompanionBuilder,
          (
            OfflineDocument,
            BaseReferences<
              _$AppDatabase,
              $OfflineDocumentsTable,
              OfflineDocument
            >,
          ),
          OfflineDocument,
          PrefetchHooks Function()
        > {
  $$OfflineDocumentsTableTableManager(
    _$AppDatabase db,
    $OfflineDocumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineDocumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflineDocumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflineDocumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> documentId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<DateTime> downloadedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflineDocumentsCompanion(
                documentId: documentId,
                title: title,
                localPath: localPath,
                downloadedAt: downloadedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String documentId,
                required String title,
                required String localPath,
                required DateTime downloadedAt,
                Value<int> rowid = const Value.absent(),
              }) => OfflineDocumentsCompanion.insert(
                documentId: documentId,
                title: title,
                localPath: localPath,
                downloadedAt: downloadedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OfflineDocumentsTable, OfflineDocument>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OfflineDocumentsTable,
                    OfflineDocument
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OfflineDocumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OfflineDocumentsTable,
      OfflineDocument,
      $$OfflineDocumentsTableFilterComposer,
      $$OfflineDocumentsTableOrderingComposer,
      $$OfflineDocumentsTableAnnotationComposer,
      $$OfflineDocumentsTableCreateCompanionBuilder,
      $$OfflineDocumentsTableUpdateCompanionBuilder,
      (
        OfflineDocument,
        BaseReferences<_$AppDatabase, $OfflineDocumentsTable, OfflineDocument>,
      ),
      OfflineDocument,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$OfflineDocumentsTableTableManager get offlineDocuments =>
      $$OfflineDocumentsTableTableManager(_db, _db.offlineDocuments);
}
