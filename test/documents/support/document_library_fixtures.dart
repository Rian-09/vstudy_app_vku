import 'package:flutter_application_1/features/documents/data/models/document.dart';

StudyDocument catalogDocument({
  String id = 'document-1',
  String title = 'Tài liệu mẫu',
  String subject = 'Triết học',
  DocumentCategory category = DocumentCategory.course,
  int pages = 12,
  bool isSaved = false,
  bool isDownloaded = false,
  double progress = 0,
  String? filePath = 'documents/document-1.pdf',
  String? userId,
}) {
  return StudyDocument(
    id: id,
    title: title,
    subject: subject,
    author: 'V-Study',
    type: 'PDF',
    size: '128KB',
    pages: pages,
    thumbnail: 'assets/images/documents/slide_history.png',
    isDownloaded: isDownloaded,
    isSaved: isSaved,
    progress: progress,
    category: category,
    downloads: 0,
    updatedAt: '23/11/2026',
    filePath: filePath,
    userId: userId,
  );
}

Map<String, dynamic> catalogDocumentRow({
  String id = 'document-1',
  String title = 'Tài liệu mẫu',
  String subject = 'Triết học',
  String category = 'course',
  int pageCount = 12,
  String? filePath = 'documents/document-1.pdf',
  String? userId,
  bool isPublished = true,
  DateTime? deletedAt,
}) {
  return {
    'id': id,
    'title': title,
    'subject': subject,
    'category': category,
    'page_count': pageCount,
    'file_path': filePath,
    'file_type': 'pdf',
    'file_size_bytes': 131072,
    'user_id': userId,
    'is_published': isPublished,
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
  };
}

Map<String, dynamic> libraryStateRow({
  String ownerId = 'account-a',
  String documentId = 'document-1',
  bool isSaved = false,
  bool isDownloaded = false,
  String title = 'Tài liệu mẫu',
  String subject = 'Triết học',
  String category = 'course',
  DateTime? updatedAt,
}) {
  return {
    'owner_id': ownerId,
    'document_id': documentId,
    'is_saved': isSaved,
    'is_downloaded': isDownloaded,
    'document_title_snapshot': title,
    'document_subject_snapshot': subject,
    'document_category_snapshot': category,
    'updated_at': (updatedAt ?? DateTime.utc(2026, 11, 23)).toIso8601String(),
  };
}

Map<String, dynamic> readingProgressRow({
  String userId = 'account-a',
  String documentId = 'document-1',
  int currentPage = 4,
  int totalPages = 12,
  double? percent,
  bool? isFinished,
  DateTime? lastOpenedAt,
}) {
  final calculatedPercent = totalPages > 0
      ? currentPage * 100 / totalPages
      : 0.0;
  return {
    'user_id': userId,
    'document_id': documentId,
    'current_page': currentPage,
    'total_pages': totalPages,
    'percent': percent ?? calculatedPercent,
    'is_finished': isFinished ?? (totalPages > 0 && currentPage >= totalPages),
    'last_opened_at': (lastOpenedAt ?? DateTime.utc(2026, 11, 23))
        .toIso8601String(),
  };
}
