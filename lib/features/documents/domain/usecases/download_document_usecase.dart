import '../repositories/document_repository.dart';

class DownloadDocumentUseCase {
  const DownloadDocumentUseCase(this._repository);

  final DocumentRepositoryContract _repository;

  Future<String> call(String documentId) async {
    final localPath = await _repository.downloadPdf(documentId);
    _repository.markDownloaded(documentId);
    return localPath;
  }
}
