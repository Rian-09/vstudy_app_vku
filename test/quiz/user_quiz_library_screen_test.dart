import 'package:flutter/material.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/user_quiz_library_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final quiz = UserQuizRecord(
    id: 'quiz-1',
    title: 'Đề riêng',
    subjectId: 'subject-1',
    durationMinutes: 30,
    mode: QuizMode.practice,
    sourceType: 'uploaded',
    reviewStatus: UserQuizReviewStatus.private,
    createdAt: DateTime.utc(2026, 12, 6),
  );

  testWidgets('shows empty state for a new creator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UserQuizLibraryScreen(loadRecords: (_) async => const []),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa lưu đề ôn nào.'), findsOneWidget);
  });

  testWidgets('shows a recoverable error when the library cannot load', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UserQuizLibraryScreen(
          loadRecords: (_) async => throw Exception('offline'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Không tải được thư viện đề'), findsOneWidget);
  });

  testWidgets('opens a saved quiz when its card is tapped', (tester) async {
    UserQuizRecord? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: UserQuizLibraryScreen(
          loadRecords: (_) async => [quiz],
          onOpenQuiz: (record) async => opened = record,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đề riêng'));
    await tester.pumpAndSettle();

    expect(opened?.id, quiz.id);
  });
}
