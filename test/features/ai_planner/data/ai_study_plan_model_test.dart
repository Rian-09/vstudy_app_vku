import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/ai_planner/data/models/ai_study_plan_model.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ai_study_plan.dart';

void main() {
  test('round trips a plan with session and recommendation data', () {
    final plan = AiStudyPlanModel(
      id: 'plan-1',
      title: 'Lộ trình học 7 ngày',
      generatedAt: DateTime.utc(2026, 11, 10, 8),
      dailyPlan: [
        AiStudyDay(
          date: DateTime(2026, 11, 11),
          items: const [
            AiStudyTask(
              title: 'Ôn tập deadline',
              subject: 'Triết học',
              startTime: '19:00',
              durationMinutes: 45,
              reason: 'Chuẩn bị trước hạn.',
              relatedDeadlineId: 'deadline-1',
            ),
          ],
        ),
      ],
      deadlineAnalysis: [
        AiDeadlineAdvice(
          deadlineId: 'deadline-1',
          title: 'Bài tập',
          dueAt: DateTime(2026, 11, 12, 12),
          urgency: 'medium',
          advice: 'Bắt đầu hôm nay.',
        ),
      ],
      recommendedQuizzes: const [
        AiPlanRecommendation(
          id: 'quiz-1',
          title: 'Quiz Triết học',
          subject: 'Triết học',
          reason: 'Ôn tập môn yếu.',
        ),
      ],
      suitableDocuments: const [],
    );

    final decoded = AiStudyPlanModel.fromJson(plan.toJson());

    expect(decoded.id, plan.id);
    expect(decoded.title, plan.title);
    expect(decoded.dailyPlan.single.items.single.relatedDeadlineId, 'deadline-1');
    expect(decoded.deadlineAnalysis.single.dueAt, plan.deadlineAnalysis.single.dueAt);
    expect(decoded.recommendedQuizzes.single.id, 'quiz-1');
  });
}
