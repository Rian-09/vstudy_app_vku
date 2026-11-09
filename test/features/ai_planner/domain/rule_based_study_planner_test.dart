import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/ai_planner/domain/entities/ai_study_plan.dart';
import 'package:flutter_application_1/features/ai_planner/domain/services/rule_based_study_planner.dart';

void main() {
  const planner = RuleBasedStudyPlanner();
  final now = DateTime(2026, 11, 10, 10);

  test('schedules preparation before upcoming deadlines', () {
    final plan = planner.generate(
      AiPlanInputs(
        deadlines: [
          AiPlanDeadlineInput(
            id: 'deadline-1',
            title: 'Bài tập chương 2',
            subject: 'Triết học',
            dueAt: DateTime(2026, 11, 12, 12),
            priority: 'high',
          ),
        ],
      ),
      now: now,
    );

    expect(plan.dailyPlan, hasLength(1));
    expect(plan.dailyPlan.single.date, DateTime(2026, 11, 11));
    expect(plan.dailyPlan.single.items.single.relatedDeadlineId, 'deadline-1');
    expect(plan.deadlineAnalysis.single.urgency, 'medium');
  });

  test('recommends content for weak subjects and avoids strong subjects', () {
    final plan = planner.generate(
      AiPlanInputs(
        quizResults: [
          AiPlanQuizResultInput(
            quizId: 'quiz-low',
            subject: 'Pháp luật',
            score: 55,
            completedAt: now,
          ),
          AiPlanQuizResultInput(
            quizId: 'quiz-high',
            subject: 'Triết học',
            score: 90,
            completedAt: now,
          ),
        ],
        quizzes: const [
          AiPlanContentInput(
            id: 'quiz-recommended',
            title: 'Ôn tập Pháp luật',
            subject: 'Pháp luật',
          ),
        ],
        documents: const [
          AiPlanContentInput(
            id: 'document-recommended',
            title: 'Đề cương Pháp luật',
            subject: 'Pháp luật',
          ),
        ],
      ),
      now: now,
    );

    expect(plan.recommendedQuizzes.single.id, 'quiz-recommended');
    expect(plan.suitableDocuments.single.id, 'document-recommended');
    expect(plan.dailyPlan.single.items.single.subject, 'Pháp luật');
    expect(plan.dailyPlan.single.items.single.durationMinutes, 30);
  });

  test('omits completed and past deadlines and returns an empty plan', () {
    final plan = planner.generate(const AiPlanInputs(), now: now);

    expect(plan.dailyPlan, isEmpty);
    expect(plan.deadlineAnalysis, isEmpty);
    expect(plan.recommendedQuizzes, isEmpty);
    expect(plan.suitableDocuments, isEmpty);
  });

  test('caps a day at five deadline preparation sessions', () {
    final plan = planner.generate(
      AiPlanInputs(
        deadlines: [
          for (var index = 0; index < 6; index++)
            AiPlanDeadlineInput(
              id: 'deadline-$index',
              title: 'Bài tập $index',
              subject: 'Triết học',
              dueAt: DateTime(2026, 11, 12, 12),
              priority: 'medium',
            ),
        ],
      ),
      now: now,
    );

    expect(plan.dailyPlan.single.items, hasLength(5));
    expect(plan.deadlineAnalysis, hasLength(6));
  });
}
