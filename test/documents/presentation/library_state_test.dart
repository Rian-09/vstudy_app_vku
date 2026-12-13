import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_application_1/features/documents/data/local/documents_database.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('account A data is hidden from B and restored when A returns', () async {
    final database = DocumentsDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const document = StudyDocument(
      id: 'private-doc-a',
      title: 'Private document A',
      subject: 'Math',
      author: 'A',
      type: 'PDF',
      size: '10KB',
      pages: 10,
      thumbnail: '',
      isDownloaded: true,
      isSaved: true,
      progress: .4,
      category: DocumentCategory.course,
      downloads: 0,
      updatedAt: '',
    );
    await database.savePdf(
      ownerId: 'account-a',
      id: document.id,
      filePath: 'account-a/private.pdf',
      bytes: Uint8List.fromList([7, 8, 9]),
      document: document,
    );
    await database.enqueueSyncOperation(
      ownerId: 'account-a',
      entityType: 'document_progress',
      entityId: document.id,
      operation: 'upsert',
      payload: '{"is_saved":true}',
      updatedAt: DateTime.utc(2026, 11, 23),
    );
    await database.enqueueSyncOperation(
      ownerId: 'account-a',
      entityType: 'reading_progress',
      entityId: document.id,
      operation: 'save',
      payload: '{"current_page":4,"total_pages":10}',
      updatedAt: DateTime.utc(2026, 11, 23, 1),
    );
    var signedInAccount = 'account-b';
    expect(await database.readPdf(signedInAccount, document.id), isNull);
    expect(await database.getCachedDocuments(signedInAccount), isEmpty);
    expect(await database.getPendingSyncOperations(signedInAccount), isEmpty);

    signedInAccount = 'account-a';
    expect(await database.readPdf(signedInAccount, document.id), [7, 8, 9]);
    final restored = (await database.getCachedDocuments(signedInAccount))
        .single;
    expect(restored.isSaved, isTrue);
    expect(restored.progress, .4);
    final restoredOutbox = await database.getPendingSyncOperations(
      signedInAccount,
    );
    expect(restoredOutbox, hasLength(2));
    expect(restoredOutbox.map((operation) => operation.entityType), {
      'document_progress',
      'reading_progress',
    });
  });
}
