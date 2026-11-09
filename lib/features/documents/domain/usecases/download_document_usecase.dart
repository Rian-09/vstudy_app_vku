import '../entities/offline_pdf.dart';
import '../repositories/document_repository.dart';

class DownloadDocumentUseCase {
  const DownloadDocumentUseCase(this._repository);

  final DocumentRepositoryContract _repository;

  Future<OfflinePdf> call(String documentId) async {
    final offlinePdf = await _repository.downloadPdf(documentId);
    _repository.markDownloaded(documentId);
    return offlinePdf;
  }
}
