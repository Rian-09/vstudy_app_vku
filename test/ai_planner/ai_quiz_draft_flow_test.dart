import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/screens/ai_quiz_draft_screen.dart';

void main() {
  testWidgets('shows editable generated questions before confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    const draft = AiQuizDraft(
      title: 'Đề ôn · Tài liệu VKU',
      sourceName: 'Tài liệu VKU',
      ownerId: 'user-1',
      sourceType: 'saved',
      questions: [
        AiQuizQuestion(
          question: 'Câu hỏi ban đầu?',
          options: ['Đáp án A', 'Đáp án B', 'Đáp án C', 'Đáp án D'],
          correctIndex: 1,
          explanation: 'Vì nội dung trong tài liệu nêu như vậy.',
        ),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Material(child: AiQuizDraftScreen(draft: draft)),
      ),
    );

    expect(find.text('Nguồn: Tài liệu VKU'), findsOneWidget);
    expect(find.text('Xác nhận và bắt đầu làm'), findsOneWidget);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.first.controller?.text, 'Câu hỏi ban đầu?');
    expect(fields[2].controller?.text, 'Đáp án B');
    expect(
      fields.last.controller?.text,
      'Vì nội dung trong tài liệu nêu như vậy.',
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
