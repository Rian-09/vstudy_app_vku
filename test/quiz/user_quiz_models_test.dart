import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';

void main() {
  test('maps creator quiz review states and nullable metadata', () {
    final record = UserQuizRecord.fromJson({
      'id': 'quiz-1',
      'title': 'Đề riêng',
      'subject_id': 'subject-1',
      'duration_minutes': 30,
      'mode': 'practice',
      'review_status': 'pending',
      'created_at': '2026-12-06T10:00:00Z',
      'submitted_at': '2026-12-06T10:01:00Z',
      'reviewed_at': null,
      'rejection_note': null,
    });

    expect(record.reviewStatus, UserQuizReviewStatus.pending);
    expect(record.submittedAt, DateTime.utc(2026, 12, 6, 10, 1));
    expect(record.reviewedAt, isNull);
    expect(record.rejectionNote, isNull);
  });

  test('unknown legacy review state safely maps to private', () {
    final record = UserQuizRecord.fromJson({
      'id': 'quiz-2',
      'title': 'Đề cũ',
      'subject_id': 'subject-1',
      'duration_minutes': 20,
      'mode': 'exam',
      'review_status': 'legacy',
      'created_at': '2026-12-06T10:00:00Z',
    });

    expect(record.reviewStatus, UserQuizReviewStatus.private);
    expect(record.mode, QuizMode.exam);
  });
}
