import '../entities/offline_pdf.dart';
import '../repositories/document_repository.dart';

class GetOfflineDocumentPathUseCase {
  const GetOfflineDocumentPathUseCase(this._repository);

  final DocumentRepositoryContract _repository;

  Future<OfflinePdf?> call(String documentId) =>
      _repository.getOfflinePdf(documentId);
}
