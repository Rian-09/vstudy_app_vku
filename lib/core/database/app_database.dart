import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

class OfflineDocuments extends Table {
  TextColumn get documentId => text()();
  TextColumn get title => text()();
  TextColumn get localPath => text()();
  DateTimeColumn get downloadedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {documentId};
}

@DriftDatabase(tables: [OfflineDocuments])
class AppDatabase extends _$AppDatabase {
  AppDatabase({QueryExecutor? executor})
    : super(executor ?? driftDatabase(name: 'vstudy_app'));

  @override
  int get schemaVersion => 1;

  Future<OfflineDocument?> findOfflineDocument(String documentId) =>
      (select(offlineDocuments)
        ..where((row) => row.documentId.equals(documentId))).getSingleOrNull();

  Future<void> saveOfflineDocument({
    required String documentId,
    required String title,
    required String localPath,
  }) => into(offlineDocuments).insertOnConflictUpdate(
    OfflineDocumentsCompanion.insert(
      documentId: documentId,
      title: title,
      localPath: localPath,
      downloadedAt: DateTime.now(),
    ),
  );

  Future<void> removeOfflineDocument(String documentId) =>
      (delete(offlineDocuments)
        ..where((row) => row.documentId.equals(documentId))).go();
}
