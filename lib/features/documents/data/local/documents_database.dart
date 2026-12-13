import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../models/document.dart';

part 'documents_database.g.dart';

class CachedDocuments extends Table {
  TextColumn get ownerId => text()();
  TextColumn get id => text()();
  TextColumn get filePath => text()();
  BlobColumn get bytes => blob()();
  DateTimeColumn get downloadedAt => dateTime()();
  TextColumn get title => text().nullable()();
  TextColumn get subject => text().nullable()();
  TextColumn get author => text().nullable()();
  TextColumn get type => text().nullable()();
  TextColumn get size => text().nullable()();
  IntColumn get pages => integer().nullable()();
  TextColumn get thumbnail => text().nullable()();
  TextColumn get category => text().nullable()();
  IntColumn get downloads => integer().nullable()();
  TextColumn get updatedAt => text().nullable()();
  BoolColumn get isSaved => boolean().withDefault(const Constant(false))();
  RealColumn get progress => real().withDefault(const Constant(1.0))();

  @override
  Set<Column<Object>> get primaryKey => {ownerId, id};
}

@TableIndex(
  name: 'document_sync_owner_status_updated_idx',
  columns: {#ownerId, #status, #updatedAt},
)
class DocumentSyncOperations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get ownerId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
}

@DriftDatabase(tables: [CachedDocuments, DocumentSyncOperations])
class DocumentsDatabase extends _$DocumentsDatabase {
  static final instance = DocumentsDatabase();
  static const legacyOwnerId = '__legacy_unowned__';

  DocumentsDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'vstudy_documents',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
      );

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(cachedDocuments, cachedDocuments.title);
        await m.addColumn(cachedDocuments, cachedDocuments.subject);
        await m.addColumn(cachedDocuments, cachedDocuments.author);
        await m.addColumn(cachedDocuments, cachedDocuments.type);
        await m.addColumn(cachedDocuments, cachedDocuments.size);
        await m.addColumn(cachedDocuments, cachedDocuments.pages);
        await m.addColumn(cachedDocuments, cachedDocuments.thumbnail);
        await m.addColumn(cachedDocuments, cachedDocuments.category);
        await m.addColumn(cachedDocuments, cachedDocuments.downloads);
        await m.addColumn(cachedDocuments, cachedDocuments.updatedAt);
        await m.addColumn(cachedDocuments, cachedDocuments.isSaved);
        await m.addColumn(cachedDocuments, cachedDocuments.progress);
      }
      if (from < 3) {
        await m.createTable(documentSyncOperations);
      }
      if (from < 4) {
        await m.addColumn(
          documentSyncOperations,
          documentSyncOperations.nextRetryAt,
        );
      }
      if (from < 5) {
        await m.alterTable(
          TableMigration(
            cachedDocuments,
            newColumns: [cachedDocuments.ownerId],
            columnTransformer: {
              cachedDocuments.ownerId: const Constant(legacyOwnerId),
            },
          ),
        );
        await m.alterTable(
          TableMigration(
            documentSyncOperations,
            newColumns: [documentSyncOperations.ownerId],
            columnTransformer: {
              documentSyncOperations.ownerId: const Constant(legacyOwnerId),
            },
          ),
        );
      }
    },
  );

  Future<void> savePdf({
    required String ownerId,
    required String id,
    required String filePath,
    required Uint8List bytes,
    StudyDocument? document,
  }) async {
    await into(cachedDocuments).insertOnConflictUpdate(
      CachedDocumentsCompanion.insert(
        ownerId: ownerId,
        id: id,
        filePath: filePath,
        bytes: bytes,
        downloadedAt: DateTime.now(),
        title: Value(document?.title),
        subject: Value(document?.subject),
        author: Value(document?.author),
        type: Value(document?.type),
        size: Value(document?.size),
        pages: Value(document?.pages),
        thumbnail: Value(document?.thumbnail),
        category: Value(document?.category.name),
        downloads: Value(document?.downloads),
        updatedAt: Value(document?.updatedAt),
        isSaved: Value(document?.isSaved ?? false),
        progress: Value(document?.progress ?? 0),
      ),
    );
  }

  Future<Uint8List?> readPdf(String ownerId, String id) async {
    final row =
        await (select(cachedDocuments)..where(
              (table) => table.ownerId.equals(ownerId) & table.id.equals(id),
            ))
            .getSingleOrNull();
    return row?.bytes;
  }

  Future<bool> hasPdf(String ownerId, String id) async {
    final row =
        await (select(cachedDocuments)..where(
              (table) => table.ownerId.equals(ownerId) & table.id.equals(id),
            ))
            .getSingleOrNull();
    return row != null;
  }

  Future<Set<String>> cachedDocumentIds(String ownerId) async {
    final rows = await (select(
      cachedDocuments,
    )..where((table) => table.ownerId.equals(ownerId))).get();
    return rows.map((row) => row.id).toSet();
  }

  Future<List<CachedDocument>> getCachedDocuments(String ownerId) {
    return (select(
      cachedDocuments,
    )..where((table) => table.ownerId.equals(ownerId))).get();
  }

  Future<int> enqueueSyncOperation({
    required String ownerId,
    required String entityType,
    required String entityId,
    required String operation,
    required String payload,
    required DateTime updatedAt,
  }) {
    return into(documentSyncOperations).insert(
      DocumentSyncOperationsCompanion.insert(
        ownerId: ownerId,
        entityType: entityType,
        entityId: entityId,
        operation: operation,
        payload: payload,
        updatedAt: updatedAt,
      ),
    );
  }

  Future<List<DocumentSyncOperation>> getPendingSyncOperations(String ownerId) {
    return (select(documentSyncOperations)
          ..where(
            (row) => row.ownerId.equals(ownerId) & row.status.equals('pending'),
          )
          ..orderBy([(row) => OrderingTerm(expression: row.updatedAt)]))
        .get();
  }

  Future<void> removeSyncOperation(int id) {
    return (delete(
      documentSyncOperations,
    )..where((row) => row.id.equals(id))).go();
  }

  Future<void> markSyncOperationFailed(int id, {required int attempts}) async {
    final delaySeconds = (1 << attempts.clamp(0, 5)).clamp(1, 30);
    await (update(
      documentSyncOperations,
    )..where((row) => row.id.equals(id))).write(
      DocumentSyncOperationsCompanion(
        status: Value('pending'),
        attempts: Value(attempts + 1),
        nextRetryAt: Value(
          DateTime.now().toUtc().add(Duration(seconds: delaySeconds)),
        ),
      ),
    );
  }
}
