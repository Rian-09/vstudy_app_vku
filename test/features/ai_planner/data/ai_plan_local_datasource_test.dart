import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_plan_local_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ai_study_plan.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_local_datasource.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_local_datasource.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

void main() {
  late AppDatabase database;
  late AiPlanLocalDataSource dataSource;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    dataSource = AiPlanLocalDataSource(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('caches the latest plan separately for each owner', () async {
    final plan = AiStudyPlan(
      title: 'Lộ trình',
      generatedAt: DateTime.utc(2026, 11, 10),
      dailyPlan: [],
      deadlineAnalysis: [],
      recommendedQuizzes: [],
      suitableDocuments: [],
    );

    await dataSource.savePlan('owner-1', plan);

    expect((await dataSource.loadLatestPlan('owner-1'))?.title, 'Lộ trình');
    expect(await dataSource.loadLatestPlan('owner-2'), isNull);
  });

  test('builds owner-scoped planning inputs from cached app data', () async {
    final schedule = ScheduleLocalDataSource(database);
    final quizBank = QuizLocalDataSource(database);
    final startsAt = DateTime.utc(2026, 11, 12, 9);
    await schedule.saveRemoteEvent(
      'owner-1',
      _event('deadline-1', startsAt, ScheduleEventType.deadline),
    );
    await schedule.saveRemoteEvent(
      'owner-1',
      _event(
        'deadline-done',
        startsAt,
        ScheduleEventType.deadline,
        status: ScheduleEventStatus.done,
      ),
    );
    await schedule.saveRemoteEvent(
      'owner-1',
      _event('study-session', startsAt, ScheduleEventType.selfStudy),
    );
    await schedule.saveRemoteEvent(
      'owner-2',
      _event('other-owner', startsAt, ScheduleEventType.deadline),
    );
    await quizBank.savePublishedBank(
      subjects: const [
        Subject(
          id: 'subject-1',
          name: 'Triết học',
          imageAsset: '',
          questionCount: 1,
          examCount: 1,
          rating: 0,
          progress: 0,
        ),
      ],
      exams: [
        Exam(
          id: 'quiz-1',
          subjectId: 'subject-1',
          title: 'Quiz Triết học',
          chapterTitle: 'Chương 1',
          questionCount: 1,
          durationMinutes: 10,
          difficulty: 1,
          questions: [],
        ),
      ],
    );
    await database.saveCachedQuizAttempt(
      attemptId: 'attempt-valid',
      ownerId: 'owner-1',
      quizId: 'quiz-1',
      resultJson: jsonEncode({
        'completedAt': DateTime.utc(2026, 11, 10).toIso8601String(),
        'score': 65,
      }),
      updatedAt: DateTime.utc(2026, 11, 10),
      syncStatus: 'local_only',
    );
    await database.saveCachedQuizAttempt(
      attemptId: 'attempt-invalid',
      ownerId: 'owner-1',
      quizId: 'quiz-1',
      resultJson: jsonEncode({'completedAt': 'invalid', 'score': 'unknown'}),
      updatedAt: DateTime.utc(2026, 11, 10),
      syncStatus: 'local_only',
    );
    await database.saveOfflineDocument(
      documentId: 'document-1',
      title: 'Slide Triết học',
      localPath: '',
    );

    final inputs = await dataSource.loadInputs('owner-1');

    expect(inputs.deadlines, hasLength(1));
    expect(inputs.deadlines.single.id, 'deadline-1');
    expect(inputs.deadlines.single.priority, 'normal');
    expect(inputs.quizResults, hasLength(1));
    expect(inputs.quizResults.single.subject, 'Triết học');
    expect(inputs.quizResults.single.score, 65);
    expect(inputs.quizzes.single.title, 'Quiz Triết học');
    expect(inputs.quizzes.single.subject, 'Triết học');
    expect(inputs.documents.single.id, 'document-1');
  });
}

ScheduleEvent _event(
  String id,
  DateTime startsAt,
  ScheduleEventType type, {
  ScheduleEventStatus status = ScheduleEventStatus.todo,
}) => ScheduleEvent(
  id: id,
  title: id,
  subject: 'Triết học',
  type: type,
  format: ScheduleEventFormat.free,
  startsAt: startsAt,
  endsAt: startsAt.add(const Duration(hours: 1)),
  location: '',
  note: '',
  repeat: '',
  reminder: '',
  checklist: const [],
  status: status,
);
