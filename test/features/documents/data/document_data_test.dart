import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/documents/data/datasources/document_local_datasource.dart';
import 'package:flutter_application_1/features/documents/data/datasources/document_remote_datasource.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/data/repositories/document_repository_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps published document rows and formats file metadata', () {
    final document = StudyDocument.fromSupabase({
      'id': 'doc-1',
      'title': 'Bài giảng',
      'category': 'course',
      'file_type': 'pdf',
      'file_size_bytes': 1572864,
      'page_count': 12,
      'file_path': 'published/doc-1.pdf',
      'updated_at': '2026-11-09T10:00:00Z',
      'subjects': {'name': 'Triết học'},
    });

    expect(document.title, 'Bài giảng');
    expect(document.subject, 'Triết học');
    expect(document.type, 'PDF');
    expect(document.size, '1.5MB');
    expect(document.pages, 12);
    expect(document.filePath, 'published/doc-1.pdf');
    expect(document.category, DocumentCategory.course);
    expect(document.updatedAt, '09/11/2026');

    final missingFields = StudyDocument.fromSupabase({
      'id': 'doc-2',
      'category': 'unknown',
      'file_size_bytes': 512,
    });
    expect(missingFields.subject, 'Chưa phân loại');
    expect(missingFields.title, 'Tài liệu chưa đặt tên');
    expect(missingFields.size, '1KB');
    expect(missingFields.category, DocumentCategory.exam);
    expect(missingFields.updatedAt, isEmpty);
    expect(missingFields.copyWith(progress: 2).progress, 2);
  });

  test('rejects invalid PDFs and reports no cached document', () async {
    final database = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(database.close);
    final local = DocumentLocalDataSource(database);

    expect(await local.findPdf('missing'), isNull);
    await expectLater(
      local.savePdf(
        documentId: 'bad-pdf',
        title: 'Not a PDF',
        bytes: Uint8List.fromList([1, 2, 3, 4, 5]),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(await local.findPdf('bad-pdf'), isNull);

    await database.saveOfflineDocument(
      documentId: 'stale-cache',
      title: 'Cached PDF',
      localPath: '',
    );
    expect(await local.findPdf('stale-cache'), isNull);
    expect(await database.findOfflineDocument('stale-cache'), isNull);

    await database.saveOfflineDocument(
      documentId: 'missing-file',
      title: 'Missing file',
      localPath: r'C:\vstudy-test-files\missing.pdf',
    );
    expect(await local.findPdf('missing-file'), isNull);
    expect(await database.findOfflineDocument('missing-file'), isNull);

    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'vstudy-document-test',
    );
    addTearDown(() => temporaryDirectory.delete(recursive: true));
    final cachedFile = File(path.join(temporaryDirectory.path, 'cached.pdf'));
    await cachedFile.writeAsBytes('%PDF-test'.codeUnits);
    await database.saveOfflineDocument(
      documentId: 'cached-file',
      title: 'Cached file',
      localPath: cachedFile.path,
    );
    expect((await local.findPdf('cached-file'))?.filePath, cachedFile.path);
  });

  test(
    'saves valid PDFs atomically to the application support directory',
    () async {
      final database = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(database.close);
      final supportDirectory = await Directory.systemTemp.createTemp(
        'vstudy-support-test',
      );
      addTearDown(() => supportDirectory.delete(recursive: true));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => supportDirectory.path,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final local = DocumentLocalDataSource(database);
      final saved = await local.savePdf(
        documentId: 'published/doc-3',
        title: 'Published document',
        bytes: Uint8List.fromList('%PDF-test-content'.codeUnits),
      );

      expect(saved.filePath, isNotNull);
      expect(
        await File(saved.filePath!).readAsBytes(),
        '%PDF-test-content'.codeUnits,
      );
      expect(
        (await local.findPdf('published/doc-3'))?.filePath,
        saved.filePath,
      );
      await local.savePdf(
        documentId: 'published/doc-3',
        title: 'Updated document',
        bytes: Uint8List.fromList('%PDF-updated'.codeUnits),
      );
      expect(
        await File(saved.filePath!).readAsBytes(),
        '%PDF-updated'.codeUnits,
      );
    },
  );

  test(
    'document repository updates library state and rejects unsupported PDFs',
    () async {
      final database = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DocumentRepositoryImpl(
        DocumentRepository.instance,
        const DocumentRemoteDataSource.lazy(null),
        DocumentLocalDataSource(database),
      );
      const documentId = 'philosophy-exam';

      expect(repository.documents, isNotEmpty);
      expect(repository.findById(documentId), isNotNull);
      expect(await repository.getOfflinePdf('not-cached'), isNull);
      await expectLater(
        repository.downloadPdf('missing'),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.downloadPdf(documentId),
        throwsA(isA<StateError>()),
      );

      repository.markDownloaded(documentId);
      repository.saveToLibrary(documentId);
      expect(repository.findById(documentId)?.isDownloaded, isTrue);
      expect(
        repository.savedOrDownloaded,
        contains(repository.findById(documentId)),
      );
      repository.toggleSaved(documentId);
      repository.updateProgress(documentId, 0.4);
      expect(repository.findById(documentId)?.isSaved, isFalse);
      expect(repository.findById(documentId)?.progress, 0.4);
    },
  );
}
