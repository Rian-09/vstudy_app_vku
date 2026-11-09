import 'dart:convert';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/ai_study_plan.dart';
import '../models/ai_study_plan_model.dart';

class AiPlanLocalDataSource {
  const AiPlanLocalDataSource(this._database);

  final AppDatabase _database;

  Future<AiStudyPlan?> loadLatestPlan(String ownerId) async {
    final json = await _database.findCachedAiStudyPlan(ownerId);
    if (json == null) return null;
    return AiStudyPlanModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(json) as Map),
    );
  }

  Future<void> savePlan(String ownerId, AiStudyPlan plan) =>
      _database.saveCachedAiStudyPlan(
        ownerId: ownerId,
        planJson: jsonEncode(AiStudyPlanModel(
          id: plan.id,
          title: plan.title,
          generatedAt: plan.generatedAt,
          dailyPlan: plan.dailyPlan,
          deadlineAnalysis: plan.deadlineAnalysis,
          recommendedQuizzes: plan.recommendedQuizzes,
          suitableDocuments: plan.suitableDocuments,
        ).toJson()),
      );

  Future<AiPlanInputs> loadInputs(String ownerId) async {
    final scheduleRows = await (_database.select(
      _database.cachedScheduleEvents,
    )..where((row) => row.ownerId.equals(ownerId))).get();
    final deadlines = <AiPlanDeadlineInput>[];
    for (final row in scheduleRows) {
      final payload = _decodeMap(row.payloadJson);
      if (payload['type'] != 'deadline' || payload['status'] == 'done') {
        continue;
      }
      final dueAt = DateTime.tryParse(
        payload['endsAt'] as String? ?? payload['startsAt'] as String? ?? '',
      );
      if (dueAt == null) continue;
      deadlines.add(
        AiPlanDeadlineInput(
          id: row.id,
          title: payload['title'] as String? ?? '',
          subject: payload['subject'] as String? ?? '',
          dueAt: dueAt.toLocal(),
          priority: payload['priority'] as String? ?? 'normal',
        ),
      );
    }

    final attempts = await _database.getCachedQuizAttempts(ownerId);
    final results = <AiPlanQuizResultInput>[];
    for (final attempt in attempts) {
      final result = _decodeMap(attempt.resultJson);
      final completedAt = DateTime.tryParse(
        result['completedAt'] as String? ?? '',
      );
      final score = result['score'];
      if (completedAt == null || score is! num) continue;
      results.add(
        AiPlanQuizResultInput(
          quizId: attempt.quizId,
          subject: '',
          score: score.toDouble(),
          completedAt: completedAt.toLocal(),
        ),
      );
    }

    var quizzes = <AiPlanContentInput>[];
    final bankJson = await _database.findCachedQuizBank('published');
    if (bankJson != null) {
      final bank = _decodeMap(bankJson);
      final subjectNames = <String, String>{};
      for (final value in bank['subjects'] as List? ?? const []) {
        final subject = Map<String, dynamic>.from(value as Map);
        subjectNames[subject['id'] as String] = subject['name'] as String;
      }
      quizzes = [
        for (final value in bank['exams'] as List? ?? const [])
          _quizInput(
            Map<String, dynamic>.from(value as Map),
            subjectNames,
          ),
      ];
      final quizSubjects = {
        for (final quiz in quizzes) quiz.id: quiz.subject,
      };
      for (var index = 0; index < results.length; index++) {
        final result = results[index];
        results[index] = AiPlanQuizResultInput(
          quizId: result.quizId,
          subject: quizSubjects[result.quizId] ?? '',
          score: result.score,
          completedAt: result.completedAt,
        );
      }
    }

    final documents = await _database.select(_database.offlineDocuments).get();
    return AiPlanInputs(
      deadlines: deadlines,
      quizResults: results,
      quizzes: quizzes,
      documents: [
        for (final document in documents)
          AiPlanContentInput(
            id: document.documentId,
            title: document.title,
            subject: '',
          ),
      ],
    );
  }

  Map<String, dynamic> _decodeMap(String json) =>
      Map<String, dynamic>.from(jsonDecode(json) as Map);

  AiPlanContentInput _quizInput(
    Map<String, dynamic> json,
    Map<String, String> subjectNames,
  ) => AiPlanContentInput(
    id: json['id'] as String,
    title: json['title'] as String,
    subject: subjectNames[json['subjectId']] ?? '',
  );
}
