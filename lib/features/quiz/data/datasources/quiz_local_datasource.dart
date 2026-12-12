import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../models/quiz_models.dart';

class QuizLocalDataSource {
  const QuizLocalDataSource(this._database);

  static const _publishedBankId = 'published';

  final AppDatabase _database;

  Future<void> savePublishedBank({
    required List<Subject> subjects,
    required List<Exam> exams,
  }) async {
    final payload = jsonEncode({
      'subjects': subjects.map(_subjectToJson).toList(growable: false),
      'exams': exams.map(_examToJson).toList(growable: false),
    });
    await _database.saveCachedQuizBank(
      bankId: _publishedBankId,
      payloadJson: payload,
    );
  }

  Future<({List<Subject> subjects, List<Exam> exams})?> loadPublishedBank()
  async {
    final payload = await _database.findCachedQuizBank(_publishedBankId);
    if (payload == null) return null;

    final json = Map<String, dynamic>.from(jsonDecode(payload) as Map);
    final subjects = (json['subjects'] as List)
        .map((item) => _subjectFromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
    final exams = (json['exams'] as List)
        .map((item) => _examFromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
    if (subjects.isEmpty || exams.isEmpty) return null;

    return (subjects: subjects, exams: exams);
  }

  Future<void> saveAttempt({
    required String ownerId,
    required QuizResult result,
    required Exam exam,
    required DateTime startedAt,
    required bool queueForSync,
  }) async {
    final attemptId = result.attemptId;
    if (attemptId == null) {
      throw StateError('Quiz attempt is missing its stable ID.');
    }

    final updatedAt = result.completedAt.toUtc();
    final resultJson = jsonEncode(_resultToJson(result));
    final syncStatus = queueForSync ? 'pending' : 'local_only';
    await _database.transaction(() async {
      await _database.saveCachedQuizAttempt(
        attemptId: attemptId,
        ownerId: ownerId,
        quizId: exam.id,
        resultJson: resultJson,
        updatedAt: updatedAt,
        syncStatus: syncStatus,
      );
      if (!queueForSync) return;

      await (_database.delete(_database.pendingSyncOperations)..where(
        (operation) =>
            operation.ownerId.equals(ownerId) &
            operation.entityType.equals('quiz_attempt') &
            operation.entityId.equals(attemptId),
      )).go();
      await _database.into(_database.pendingSyncOperations).insert(
        PendingSyncOperationsCompanion.insert(
          ownerId: ownerId,
          entityType: 'quiz_attempt',
          entityId: attemptId,
          operation: 'upsert',
          payloadJson: Value(
            jsonEncode({
              'attemptId': attemptId,
              'ownerId': ownerId,
              'quizId': exam.id,
              'startedAt': startedAt.toUtc().toIso8601String(),
              'completedAt': result.completedAt.toUtc().toIso8601String(),
              'score': result.score,
              'correctCount': result.correctCount,
              'wrongCount': result.wrongCount,
              'skippedCount': result.skippedCount,
              'durationSeconds': result.durationSeconds,
              'answers': [
                for (var index = 0; index < exam.questions.length; index++)
                  {
                    'questionId': exam.questions[index].id,
                    'selectedOptionIndex': index < result.answers.length
                        ? result.answers[index]
                        : null,
                    'isCorrect': index < result.answers.length &&
                            result.answers[index] != null
                        ? result.answers[index] ==
                              exam.questions[index].correctIndex
                        : null,
                  },
              ],
            }),
          ),
          updatedAt: updatedAt,
        ),
      );
    });
  }

  Future<List<QuizResult>> loadAttempts(String ownerId) async {
    final rows = await _database.getCachedQuizAttempts(ownerId);
    return rows
        .map((row) => _resultFromJson(row.resultJson))
        .toList(growable: false);
  }

  Future<void> saveRemoteAttempt({
    required String ownerId,
    required QuizResult result,
    required String quizId,
  }) => _database.saveCachedQuizAttempt(
    attemptId: result.attemptId!,
    ownerId: ownerId,
    quizId: quizId,
    resultJson: jsonEncode(_resultToJson(result)),
    updatedAt: result.completedAt.toUtc(),
    syncStatus: 'synced',
  );

  Future<List<PendingSyncOperation>> pendingAttempts(String ownerId) async {
    final rows =
        await (_database.select(_database.pendingSyncOperations)
              ..where(
                (operation) =>
                    operation.ownerId.equals(ownerId) &
                    operation.entityType.equals('quiz_attempt'),
              )
              ..orderBy([
                (operation) => OrderingTerm.asc(operation.updatedAt),
              ]))
            .get();
    final now = DateTime.now();
    return rows
        .where(
          (row) =>
              row.nextAttemptAt == null || !row.nextAttemptAt!.isAfter(now),
        )
        .toList(growable: false);
  }

  Future<int> pendingAttemptCount(String ownerId) async {
    final rows = await (_database.select(
      _database.pendingSyncOperations,
    )..where(
      (operation) =>
          operation.ownerId.equals(ownerId) &
          operation.entityType.equals('quiz_attempt'),
    )).get();
    return rows.length;
  }

  Future<void> markAttemptSynced({
    required String ownerId,
    required String attemptId,
    required int operationId,
  }) async {
    await _database.transaction(() async {
      await (_database.update(_database.cachedQuizAttempts)..where(
        (attempt) =>
            attempt.ownerId.equals(ownerId) &
            attempt.attemptId.equals(attemptId),
      )).write(const CachedQuizAttemptsCompanion(syncStatus: Value('synced')));
      await (_database.delete(_database.pendingSyncOperations)
        ..where((operation) => operation.id.equals(operationId))).go();
    });
  }

  Future<void> recordAttemptSyncFailure(
    PendingSyncOperation operation,
    Object error,
  ) async {
    final attempts = operation.attempts + 1;
    final delaySeconds = 1 << attempts.clamp(1, 8).toInt();
    await (_database.update(_database.pendingSyncOperations)
      ..where((row) => row.id.equals(operation.id))).write(
      PendingSyncOperationsCompanion(
        attempts: Value(attempts),
        lastError: Value(error.toString()),
        nextAttemptAt: Value(
          DateTime.now().add(Duration(seconds: delaySeconds)),
        ),
      ),
    );
  }

  Map<String, Object?> _resultToJson(QuizResult result) => {
    'attemptId': result.attemptId,
    'examId': result.examId,
    'correctCount': result.correctCount,
    'wrongCount': result.wrongCount,
    'skippedCount': result.skippedCount,
    'durationMinutes': result.durationMinutes,
    'score': result.score,
    'completedAt': result.completedAt.toUtc().toIso8601String(),
    'answers': result.answers,
    'checkedQuestions': result.checkedQuestions,
    'durationSeconds': result.durationSeconds,
    'topicCorrectCounts': result.topicCorrectCounts,
    'topicTotalCounts': result.topicTotalCounts,
  };

  QuizResult _resultFromJson(String resultJson) {
    final json = Map<String, dynamic>.from(jsonDecode(resultJson) as Map);
    return QuizResult(
      attemptId: json['attemptId'] as String?,
      examId: json['examId'] as String,
      correctCount: (json['correctCount'] as num).toInt(),
      wrongCount: (json['wrongCount'] as num).toInt(),
      skippedCount: (json['skippedCount'] as num).toInt(),
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      score: (json['score'] as num).toDouble(),
      completedAt: DateTime.parse(json['completedAt'] as String).toLocal(),
      answers: (json['answers'] as List).cast<int?>(),
      checkedQuestions: (json['checkedQuestions'] as List).cast<bool>(),
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      topicCorrectCounts: Map<String, int>.from(
        (json['topicCorrectCounts'] as Map).map(
          (key, value) => MapEntry(key as String, (value as num).toInt()),
        ),
      ),
      topicTotalCounts: Map<String, int>.from(
        (json['topicTotalCounts'] as Map).map(
          (key, value) => MapEntry(key as String, (value as num).toInt()),
        ),
      ),
    );
  }

  Map<String, Object?> _subjectToJson(Subject subject) => {
    'id': subject.id,
    'name': subject.name,
    'imageAsset': subject.imageAsset,
    'questionCount': subject.questionCount,
    'examCount': subject.examCount,
    'rating': subject.rating,
    'progress': subject.progress,
  };

  Subject _subjectFromJson(Map<String, dynamic> json) => Subject(
    id: json['id'] as String,
    name: json['name'] as String,
    imageAsset: json['imageAsset'] as String,
    questionCount: (json['questionCount'] as num).toInt(),
    examCount: (json['examCount'] as num).toInt(),
    rating: (json['rating'] as num).toDouble(),
    progress: (json['progress'] as num).toDouble(),
  );

  Map<String, Object?> _examToJson(Exam exam) => {
    'id': exam.id,
    'subjectId': exam.subjectId,
    'title': exam.title,
    'chapterTitle': exam.chapterTitle,
    'questionCount': exam.questionCount,
    'durationMinutes': exam.durationMinutes,
    'difficulty': exam.difficulty,
    'questions': exam.questions.map(_questionToJson).toList(growable: false),
  };

  Exam _examFromJson(Map<String, dynamic> json) {
    final questions = (json['questions'] as List)
        .map(
          (item) =>
              _questionFromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false);
    return Exam(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String,
      title: json['title'] as String,
      chapterTitle: json['chapterTitle'] as String,
      questionCount: (json['questionCount'] as num).toInt(),
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      difficulty: (json['difficulty'] as num).toInt(),
      questions: questions,
    );
  }

  Map<String, Object?> _questionToJson(Question question) => {
    'id': question.id,
    'examId': question.examId,
    'topic': question.topic,
    'chapterTitle': question.chapterTitle,
    'text': question.text,
    'options': question.options,
    'correctIndex': question.correctIndex,
    'explanation': question.explanation,
  };

  Question _questionFromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String,
    examId: json['examId'] as String,
    topic: json['topic'] as String,
    chapterTitle: json['chapterTitle'] as String,
    text: json['text'] as String,
    options: (json['options'] as List).cast<String>(),
    correctIndex: (json['correctIndex'] as num).toInt(),
    explanation: json['explanation'] as String,
  );
}
