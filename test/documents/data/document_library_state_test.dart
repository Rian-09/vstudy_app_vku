import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/document_library_fixtures.dart';

void main() {
  group('document library favorite state', () {
    test('add and remove favorite without changing reading progress', () async {
      final repository = DocumentRepository.forTesting(
        initialDocuments: [catalogDocument(id: 'doc-1', progress: 0.4)],
        mutationEnqueuer: (document) async {},
      );
      addTearDown(repository.dispose);

      repository.toggleSaved('doc-1');
      await Future<void>.delayed(Duration.zero);
      expect(repository.findById('doc-1')?.isSaved, isTrue);
      expect(repository.findById('doc-1')?.progress, 0.4);
      expect(
        repository.findById('doc-1')?.syncStatus,
        DocumentSyncStatus.pending,
      );

      repository.toggleSaved('doc-1');
      await Future<void>.delayed(Duration.zero);
      expect(repository.findById('doc-1')?.isSaved, isFalse);
      expect(repository.findById('doc-1')?.progress, 0.4);
    });

    test('restores persisted favorite and progress after hydration', () async {
      final repository = DocumentRepository.forTesting(
        documentsLoader: (userId) async => [catalogDocument(id: 'doc-1')],
        libraryStateLoader: (userId) async => [
          {'document_id': 'doc-1', 'is_saved': true, 'is_downloaded': false},
        ],
        progressLoader: (userId) async => [
          {
            'document_id': 'doc-1',
            'current_page': 4,
            'total_pages': 10,
            'percent': 40,
          },
        ],
        cachedDocumentIdsLoader: (userId) async => <String>{},
      );
      addTearDown(repository.dispose);

      await repository.hydrateForUser('account-a');
      await repository.clearAccountState();
      await repository.hydrateForUser('account-a');

      expect(repository.findById('doc-1')?.isSaved, isTrue);
      expect(repository.findById('doc-1')?.progress, 0.4);
    });

    test('surfaces a local queue failure on the updated document', () async {
      final repository = DocumentRepository.forTesting(
        initialDocuments: [catalogDocument(id: 'doc-1')],
        mutationEnqueuer: (document) async {
          throw StateError('offline queue unavailable');
        },
      );
      addTearDown(repository.dispose);

      repository.toggleSaved('doc-1');
      await Future<void>.delayed(Duration.zero);

      expect(repository.findById('doc-1')?.isSaved, isTrue);
      expect(
        repository.findById('doc-1')?.syncStatus,
        DocumentSyncStatus.failed,
      );
      expect(
        repository.findById('doc-1')?.syncError,
        contains('offline queue unavailable'),
      );
    });
  });
}
