import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/domain/entities/offline_pdf.dart';
import 'package:flutter_application_1/features/documents/domain/repositories/document_repository.dart';
import 'package:flutter_application_1/features/documents/domain/usecases/document_usecases.dart';
import 'package:flutter_application_1/features/documents/domain/usecases/download_document_usecase.dart';
import 'package:flutter_application_1/features/documents/domain/usecases/get_offline_document_path_usecase.dart';

class _DocumentRepository implements DocumentRepositoryContract {
  final List<StudyDocument> items = [_document];
  String? downloadedId;
  String? markedId;
  String? savedId;
  String? toggledId;
  String? progressId;
  double? progressValue;

  @override
  List<StudyDocument> get documents => items;

  @override
  List<StudyDocument> get savedOrDownloaded =>
      items.where((item) => item.isSaved || item.isDownloaded).toList();

  @override
  StudyDocument? findById(String id) =>
      items.where((item) => item.id == id).isEmpty
      ? null
      : items.firstWhere((item) => item.id == id);

  @override
  Future<OfflinePdf> downloadPdf(String id) async {
    downloadedId = id;
    return const OfflinePdf(filePath: '/cache/document.pdf');
  }

  @override
  Future<OfflinePdf?> getOfflinePdf(String id) async =>
      const OfflinePdf(filePath: '/cache/document.pdf');

  @override
  void markDownloaded(String id) => markedId = id;

  @override
  void saveToLibrary(String id) => savedId = id;

  @override
  void toggleSaved(String id) => toggledId = id;

  @override
  void updateProgress(String id, double progress) {
    progressId = id;
    progressValue = progress;
  }
}

void main() {
  test('document use cases expose library state and forward mutations', () {
    final repository = _DocumentRepository();
    final useCases = DocumentUseCases(repository);

    expect(useCases.documents, [_document]);
    expect(useCases.savedOrDownloaded, isEmpty);
    expect(useCases.findById('document-1'), _document);
    expect(useCases.findById('missing'), isNull);

    useCases.markDownloaded('document-1');
    useCases.saveToLibrary('document-1');
    useCases.toggleSaved('document-1');
    useCases.updateProgress('document-1', 0.75);
    expect(repository.markedId, 'document-1');
    expect(repository.savedId, 'document-1');
    expect(repository.toggledId, 'document-1');
    expect(repository.progressId, 'document-1');
    expect(repository.progressValue, 0.75);
  });

  test('download use case caches the returned document', () async {
    final repository = _DocumentRepository();
    final offlinePdf = await DownloadDocumentUseCase(repository)('document-1');

    expect(repository.downloadedId, 'document-1');
    expect(repository.markedId, 'document-1');
    expect(offlinePdf.filePath, '/cache/document.pdf');
  });

  test('offline path use case returns the cached PDF path', () async {
    final repository = _DocumentRepository();
    final result = await GetOfflineDocumentPathUseCase(repository)(
      'document-1',
    );

    expect(result?.filePath, '/cache/document.pdf');
  });
}

const _document = StudyDocument(
  id: 'document-1',
  title: 'Course notes',
  subject: 'Triết học',
  author: 'VKU',
  type: 'PDF',
  size: '1MB',
  pages: 10,
  thumbnail: '',
  isDownloaded: false,
  isSaved: false,
  progress: 0,
  category: DocumentCategory.course,
  downloads: 0,
  updatedAt: '',
);
