import '../repositories/document_repository.dart';

class GetOfflineDocumentPathUseCase {
  const GetOfflineDocumentPathUseCase(this._repository);

  final DocumentRepositoryContract _repository;

  Future<String?> call(String documentId) =>
      _repository.getOfflinePdfPath(documentId);
}
