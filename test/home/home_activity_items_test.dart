import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_application_1/core/presentation/screens/home/home_data.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';

StudyDocument _document(String id, int downloads, String updatedAt) =>
    StudyDocument(
      id: id,
      title: id,
      subject: '',
      author: '',
      type: 'PDF',
      size: '1MB',
      pages: 1,
      thumbnail: '',
      isDownloaded: false,
      isSaved: false,
      progress: .6,
      category: DocumentCategory.course,
      downloads: downloads,
      updatedAt: updatedAt,
    );

void main() {
  test('recent unfinished items use descending update time and cap at five', () {
    final selected = selectRecentQuickAccessItems([
      for (var index = 0; index < 7; index++)
        QuickAccessItem(
          category: index.isEven ? 'Tài liệu' : 'Quiz',
          title: 'item-$index',
          detail: '',
          categoryColor: const Color(0xFFFFFFFF),
          categoryTextColor: const Color(0xFF000000),
          progressColor: const Color(0xFF000000),
          progress: 0.25,
          updatedAt: DateTime(2026, 12, 11, index),
          documentId: index.isEven ? 'doc-$index' : null,
          examId: index.isOdd ? 'quiz-$index' : null,
        ),
    ]);

    expect(selected, hasLength(5));
    expect(selected.map((item) => item.title), [
      'item-6',
      'item-5',
      'item-4',
      'item-3',
      'item-2',
    ]);
  });

  test('recent item selection has an explicit empty result', () {
    expect(selectRecentQuickAccessItems(const []), isEmpty);
  });

  test('popular first-use fallback sorts by downloads then recency and caps at five', () {
    final selected = popularHomeDocuments([
      _document('older-popular', 5, '01/12/2026'),
      _document('newer-popular', 5, '10/12/2026'),
      _document('most-popular', 7, '01/12/2026'),
      _document('four', 4, '01/12/2026'),
      _document('three', 3, '01/12/2026'),
      _document('two', 2, '01/12/2026'),
      _document('unpublished', 99, '11/12/2026').copyWith(isAvailable: false),
    ]);

    expect(selected.map((document) => document.id), [
      'most-popular',
      'newer-popular',
      'older-popular',
      'four',
      'three',
    ]);
  });
}
