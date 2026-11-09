import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

class OfflineDocuments extends Table {
  TextColumn get documentId => text()();
  TextColumn get title => text()();
  TextColumn get localPath => text()();
  BlobColumn get fileBytes => blob().nullable()();
  DateTimeColumn get downloadedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {documentId};
}

class CachedScheduleEvents extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('synced'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PendingSyncOperations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get ownerId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
}

class CachedQuizBanks extends Table {
  TextColumn get bankId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {bankId};
}

class CachedQuizAttempts extends Table {
  TextColumn get attemptId => text()();
  TextColumn get ownerId => text()();
  TextColumn get quizId => text()();
  TextColumn get resultJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get syncStatus => text()();

  @override
  Set<Column<Object>> get primaryKey => {attemptId};
}

class CachedAiStudyPlans extends Table {
  TextColumn get ownerId => text()();
  TextColumn get planJson => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {ownerId};
}

@DriftDatabase(
  tables: [
    OfflineDocuments,
    CachedScheduleEvents,
    PendingSyncOperations,
    CachedQuizBanks,
    CachedQuizAttempts,
    CachedAiStudyPlans,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({QueryExecutor? executor})
    : super(
        executor ??
            driftDatabase(
              name: 'vstudy_app',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
      );

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(cachedScheduleEvents);
        await m.createTable(pendingSyncOperations);
      }
      if (from < 3) {
        await m.addColumn(offlineDocuments, offlineDocuments.fileBytes);
      }
      if (from < 4) {
        await m.createTable(cachedQuizBanks);
      }
      if (from < 5) {
        await m.createTable(cachedQuizAttempts);
      }
      if (from < 6) {
        await m.createTable(cachedAiStudyPlans);
      }
    },
  );

  Future<OfflineDocument?> findOfflineDocument(String documentId) =>
      (select(offlineDocuments)
        ..where((row) => row.documentId.equals(documentId))).getSingleOrNull();

  Future<void> saveOfflineDocument({
    required String documentId,
    required String title,
    required String localPath,
    Uint8List? fileBytes,
  }) => into(offlineDocuments).insertOnConflictUpdate(
    OfflineDocumentsCompanion.insert(
      documentId: documentId,
      title: title,
      localPath: localPath,
      fileBytes: Value(fileBytes),
      downloadedAt: DateTime.now(),
    ),
  );

  Future<void> removeOfflineDocument(String documentId) =>
      (delete(offlineDocuments)
        ..where((row) => row.documentId.equals(documentId))).go();

  Future<String?> findCachedQuizBank(String bankId) async {
    final row = await (select(
      cachedQuizBanks,
    )..where((bank) => bank.bankId.equals(bankId))).getSingleOrNull();
    return row?.payloadJson;
  }

  Future<void> saveCachedQuizBank({
    required String bankId,
    required String payloadJson,
  }) => into(cachedQuizBanks).insertOnConflictUpdate(
    CachedQuizBanksCompanion.insert(
      bankId: bankId,
      payloadJson: payloadJson,
      updatedAt: DateTime.now(),
    ),
  );

  Future<void> saveCachedQuizAttempt({
    required String attemptId,
    required String ownerId,
    required String quizId,
    required String resultJson,
    required DateTime updatedAt,
    required String syncStatus,
  }) => into(cachedQuizAttempts).insertOnConflictUpdate(
    CachedQuizAttemptsCompanion.insert(
      attemptId: attemptId,
      ownerId: ownerId,
      quizId: quizId,
      resultJson: resultJson,
      updatedAt: updatedAt,
      syncStatus: syncStatus,
    ),
  );

  Future<List<CachedQuizAttempt>> getCachedQuizAttempts(String ownerId) =>
      (select(cachedQuizAttempts)
        ..where((attempt) => attempt.ownerId.equals(ownerId))
        ..orderBy([(attempt) => OrderingTerm.desc(attempt.updatedAt)])).get();

  Future<String?> findCachedAiStudyPlan(String ownerId) async {
    final row = await (select(
      cachedAiStudyPlans,
    )..where((plan) => plan.ownerId.equals(ownerId))).getSingleOrNull();
    return row?.planJson;
  }

  Future<void> saveCachedAiStudyPlan({
    required String ownerId,
    required String planJson,
  }) => into(cachedAiStudyPlans).insertOnConflictUpdate(
    CachedAiStudyPlansCompanion.insert(
      ownerId: ownerId,
      planJson: planJson,
      updatedAt: DateTime.now(),
    ),
  );
}
