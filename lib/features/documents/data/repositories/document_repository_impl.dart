import '../../domain/repositories/document_repository.dart';
import '../../domain/entities/offline_pdf.dart';
import '../datasources/document_local_datasource.dart';
import '../datasources/document_remote_datasource.dart';
import '../models/document.dart';

class DocumentRepositoryImpl implements DocumentRepositoryContract {
  DocumentRepositoryImpl(
    this._dataSource,
    this._remoteDataSource,
    this._localDataSource,
  );

  final DocumentRepository _dataSource;
  final DocumentRemoteDataSource _remoteDataSource;
  final DocumentLocalDataSource _localDataSource;

  @override
  List<StudyDocument> get documents => _dataSource.documents;

  @override
  List<StudyDocument> get savedOrDownloaded => _dataSource.savedOrDownloaded;

  @override
  StudyDocument? findById(String id) => _dataSource.findById(id);

  @override
  Future<OfflinePdf> downloadPdf(String id) async {
    final document = _dataSource.findById(id);
    if (document == null) {
      throw StateError('Không tìm thấy tài liệu cần tải.');
    }
    if (!document.type.toLowerCase().contains('pdf')) {
      throw StateError('Chỉ hỗ trợ tải tài liệu PDF ở bước này.');
    }

    final filePath = document.filePath?.trim();
    if (filePath == null || filePath.isEmpty) {
      throw StateError('Tài liệu này chưa có tệp PDF trên hệ thống.');
    }

    final cachedPdf = await _localDataSource.findPdf(id);
    if (cachedPdf != null) return cachedPdf;

    final bytes = await _remoteDataSource.downloadPublishedPdf(filePath);
    return _localDataSource.savePdf(
      documentId: id,
      title: document.title,
      bytes: bytes,
    );
  }

  @override
  Future<OfflinePdf?> getOfflinePdf(String id) => _localDataSource.findPdf(id);

  @override
  void markDownloaded(String id) => _dataSource.markDownloaded(id);

  @override
  void saveToLibrary(String id) => _dataSource.saveToLibrary(id);

  @override
  void toggleSaved(String id) => _dataSource.toggleSaved(id);

  @override
  void updateProgress(String id, double progress) =>
      _dataSource.updateProgress(id, progress);
}
