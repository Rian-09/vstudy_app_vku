import 'package:flutter/material.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/user_quiz_history_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows separate created and attempted history tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UserQuizHistoryScreen(
          loadCreated: (_) async => const [],
          loadAttempts: (_) async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Đề đã tạo'), findsOneWidget);
    expect(find.text('Lượt đã làm'), findsOneWidget);
    expect(find.text('Bạn chưa tạo đề ôn nào.'), findsOneWidget);
    await tester.tap(find.text('Lượt đã làm'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa hoàn thành lượt làm nào.'), findsOneWidget);
  });

  testWidgets('opens the saved result when an attempt is tapped', (
    tester,
  ) async {
    final attempt = UserQuizAttemptRecord(
      id: 'attempt-1',
      quizId: 'quiz-1',
      quizTitle: 'Đề đã làm',
      score: 80,
      correctCount: 8,
      completedAt: DateTime.utc(2026, 12, 6),
    );
    UserQuizAttemptRecord? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: UserQuizHistoryScreen(
          loadCreated: (_) async => const [],
          loadAttempts: (_) async => [attempt],
          openAttempt: (record) async => opened = record,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lượt đã làm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đề đã làm'));
    await tester.pumpAndSettle();

    expect(opened?.id, attempt.id);
  });
}
