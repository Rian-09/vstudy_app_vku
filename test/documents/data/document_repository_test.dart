import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/document_library_fixtures.dart';

void main() {
  group('DocumentRepository hydration', () {
    test(
      'keeps all authorized documents and merges duplicate IDs once',
      () async {
        final repository = DocumentRepository.forTesting(
          documentsLoader: (userId) async => [
            catalogDocument(id: 'course-1', title: 'Môn học'),
            catalogDocument(
              id: 'course-1',
              title: 'Môn học cùng nguồn khác',
              filePath: null,
            ),
            catalogDocument(
              id: 'exam-1',
              title: 'Đề thi',
              category: DocumentCategory.exam,
            ),
          ],
          libraryStateLoader: (userId) async => [
            {
              'document_id': 'course-1',
              'is_saved': true,
              'is_downloaded': false,
            },
          ],
          progressLoader: (userId) async => [
            {
              'document_id': 'course-1',
              'current_page': 3,
              'total_pages': 12,
              'percent': 25,
            },
          ],
          cachedDocumentIdsLoader: (userId) async => <String>{},
        );
        addTearDown(repository.dispose);

        await repository.hydrateForUser('account-a');

        expect(repository.documents, hasLength(2));
        expect(repository.documents.map((document) => document.id).toSet(), {
          'course-1',
          'exam-1',
        });
        expect(repository.findById('course-1')?.isSaved, isTrue);
        expect(repository.findById('course-1')?.progress, 0.25);
        expect(repository.findById('exam-1')?.category, DocumentCategory.exam);
        expect(repository.loadError, isNull);
      },
    );

    test(
      'exposes an empty result after a successful empty hydration',
      () async {
        final repository = DocumentRepository.forTesting(
          documentsLoader: (userId) async => const [],
          libraryStateLoader: (userId) async => const [],
          progressLoader: (userId) async => const [],
          cachedDocumentIdsLoader: (userId) async => <String>{},
        );
        addTearDown(repository.dispose);

        await repository.hydrateForUser('account-a');

        expect(repository.documents, isEmpty);
        expect(repository.isLoading, isFalse);
        expect(repository.loadError, isNull);
      },
    );

    test(
      'renders an unavailable snapshot once when its document is absent',
      () async {
        final repository = DocumentRepository.forTesting(
          documentsLoader: (userId) async => [catalogDocument(id: 'available')],
          libraryStateLoader: (userId) async => [
            {
              'document_id': 'available',
              'is_saved': false,
              'is_downloaded': false,
            },
            {
              'document_id': 'unavailable',
              'is_saved': true,
              'is_downloaded': false,
              'document_title_snapshot': 'Tài liệu không khả dụng',
              'document_subject_snapshot': 'Triết học',
              'document_category_snapshot': 'course',
              'updated_at': '2026-11-23T00:00:00Z',
            },
          ],
          progressLoader: (userId) async => [
            {
              'document_id': 'unavailable',
              'current_page': 3,
              'total_pages': 12,
              'percent': 25,
            },
          ],
          cachedDocumentIdsLoader: (userId) async => <String>{},
        );
        addTearDown(repository.dispose);

        await repository.hydrateForUser('account-a');

        final unavailable = repository.findById('unavailable');
        expect(repository.documents, hasLength(2));
        expect(unavailable?.title, 'Tài liệu không khả dụng');
        expect(unavailable?.isSaved, isTrue);
        expect(unavailable?.isAvailable, isFalse);
        expect(unavailable?.progress, 0.25);
        expect(repository.continueReadingDocuments, isEmpty);
      },
    );

    test('retains an explicit error state when hydration fails', () async {
      final repository = DocumentRepository.forTesting(
        documentsLoader: (userId) async =>
            throw StateError('network unavailable'),
        libraryStateLoader: (userId) async => const [],
        progressLoader: (userId) async => const [],
        cachedDocumentIdsLoader: (userId) async => <String>{},
      );
      addTearDown(repository.dispose);

      await expectLater(
        repository.hydrateForUser('account-a'),
        throwsA(isA<StateError>()),
      );

      expect(repository.documents, isEmpty);
      expect(repository.loadError, contains('network unavailable'));
      expect(repository.isLoading, isFalse);
    });
  });
}
