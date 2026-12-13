import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_application_1/features/documents/data/local/documents_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DocumentsDatabase account isolation', () {
    late DocumentsDatabase database;

    setUp(() {
      database = DocumentsDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'uses a composite cache key for the same document in two accounts',
      () async {
        await database.savePdf(
          ownerId: 'account-a',
          id: 'shared-document',
          filePath: 'a/shared-document.pdf',
          bytes: Uint8List.fromList([1, 2, 3]),
        );
        await database.savePdf(
          ownerId: 'account-b',
          id: 'shared-document',
          filePath: 'b/shared-document.pdf',
          bytes: Uint8List.fromList([4, 5, 6]),
        );

        expect(await database.readPdf('account-a', 'shared-document'), [
          1,
          2,
          3,
        ]);
        expect(await database.readPdf('account-b', 'shared-document'), [
          4,
          5,
          6,
        ]);
        expect(await database.cachedDocumentIds('account-a'), {
          'shared-document',
        });
        expect(await database.cachedDocumentIds('account-b'), {
          'shared-document',
        });
        expect(await database.getCachedDocuments('account-a'), hasLength(1));
        expect(await database.getCachedDocuments('account-b'), hasLength(1));
      },
    );

    test(
      'returns pending sync operations only for the requested account',
      () async {
        await database.enqueueSyncOperation(
          ownerId: 'account-a',
          entityType: 'document_progress',
          entityId: 'doc-a',
          operation: 'upsert',
          payload: '{}',
          updatedAt: DateTime.utc(2026, 11, 23),
        );
        await database.enqueueSyncOperation(
          ownerId: 'account-b',
          entityType: 'document_progress',
          entityId: 'doc-b',
          operation: 'upsert',
          payload: '{}',
          updatedAt: DateTime.utc(2026, 11, 23),
        );

        expect(
          (await database.getPendingSyncOperations('account-a'))
              .map((operation) => operation.entityId),
          ['doc-a'],
        );
        expect(
          (await database.getPendingSyncOperations('account-b'))
              .map((operation) => operation.entityId),
          ['doc-b'],
        );
      },
    );
  });

  test(
    'isolates v4 cache and outbox rows whose owner cannot be verified',
    () async {
      const legacyId = 'legacy-document';
      final executor = NativeDatabase.memory(
        setup: (db) {
          db.execute('''
          CREATE TABLE cached_documents (
            id TEXT NOT NULL PRIMARY KEY,
            file_path TEXT NOT NULL,
            bytes BLOB NOT NULL,
            downloaded_at INTEGER NOT NULL,
            title TEXT NULL,
            subject TEXT NULL,
            author TEXT NULL,
            type TEXT NULL,
            size TEXT NULL,
            pages INTEGER NULL,
            thumbnail TEXT NULL,
            category TEXT NULL,
            downloads INTEGER NULL,
            updated_at TEXT NULL,
            is_saved INTEGER NOT NULL DEFAULT 0,
            progress REAL NOT NULL DEFAULT 1.0
          )
        ''');
          db.execute('''
          CREATE TABLE document_sync_operations (
            id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            operation TEXT NOT NULL,
            payload TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            next_retry_at INTEGER NULL,
            attempts INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'pending'
          )
        ''');
          db.execute('''
          INSERT INTO cached_documents (id, file_path, bytes, downloaded_at)
          VALUES ('legacy-document', 'old.pdf', X'0102', 0)
        ''');
          db.execute('''
          INSERT INTO document_sync_operations (
            entity_type, entity_id, operation, payload, updated_at
          ) VALUES ('document_progress', 'legacy-document', 'upsert', '{}', 0)
        ''');
          db.execute('PRAGMA user_version = 4');
        },
      );
      final migratedDatabase = DocumentsDatabase(executor);
      addTearDown(migratedDatabase.close);

      expect(await migratedDatabase.cachedDocumentIds('account-a'), isEmpty);
      expect(await migratedDatabase.getCachedDocuments('account-a'), isEmpty);
      expect(
        await migratedDatabase.getPendingSyncOperations('account-a'),
        isEmpty,
      );

      final cachedOwner = await migratedDatabase
          .customSelect(
            'SELECT owner_id FROM cached_documents WHERE id = ?',
            variables: [Variable.withString(legacyId)],
          )
          .map((row) => row.read<String>('owner_id'))
          .getSingle();
      final operationOwner = await migratedDatabase
          .customSelect(
            'SELECT owner_id FROM document_sync_operations WHERE entity_id = ?',
            variables: [Variable.withString(legacyId)],
          )
          .map((row) => row.read<String>('owner_id'))
          .getSingle();

      expect(cachedOwner, DocumentsDatabase.legacyOwnerId);
      expect(operationOwner, DocumentsDatabase.legacyOwnerId);
    },
  );
}
