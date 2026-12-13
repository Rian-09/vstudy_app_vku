import 'package:flutter_application_1/core/presentation/screens/home/home_data.dart';
import 'package:flutter_application_1/core/presentation/screens/home/home_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('mixed Home cards forward their stable document and quiz IDs', (
    tester,
  ) async {
    final tapped = <QuickAccessItem>[];
    final items = [
      QuickAccessItem(
        category: 'Tài liệu',
        title: 'Đang đọc',
        detail: 'PDF · 10 trang',
        categoryColor: const Color(0xFFFFE062),
        categoryTextColor: const Color(0xFF340D6E),
        progressColor: const Color(0xFFF4D87F),
        progress: .4,
        documentId: 'document-stable-id',
      ),
      QuickAccessItem(
        category: 'Quiz',
        title: 'Đang làm quiz',
        detail: 'Câu 2/5',
        categoryColor: const Color(0xFFFFE062),
        categoryTextColor: const Color(0xFF340D6E),
        progressColor: const Color(0xFFF4D87F),
        progress: .4,
        examId: 'quiz-stable-id',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuickAccessList(
            items: items,
            onItemTap: tapped.add,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Đang đọc'));
    await tester.tap(find.text('Đang làm quiz'));
    expect(tapped.map((item) => item.documentId), [
      'document-stable-id',
      null,
    ]);
    expect(tapped.map((item) => item.examId), [null, 'quiz-stable-id']);
    expect(tapped.map((item) => item.progress), [.4, .4]);
  });
}
