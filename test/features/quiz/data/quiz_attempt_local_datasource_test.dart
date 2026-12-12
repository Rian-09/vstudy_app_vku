import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_local_datasource.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/domain/entities/quiz_attempt_sync_payload.dart';

void main() {
  late AppDatabase database;
  late QuizLocalDataSource dataSource;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    dataSource = QuizLocalDataSource(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('saves quiz result and answers locally before syncing', () async {
    await dataSource.saveAttempt(
      ownerId: _ownerId,
      result: _result,
      exam: _exam,
      startedAt: DateTime.utc(2026, 11, 9, 10),
      queueForSync: true,
    );

    final history = await dataSource.loadAttempts(_ownerId);
    final pending = await dataSource.pendingAttempts(_ownerId);
    final payload = QuizAttemptSyncPayload.fromJson(
      Map<String, dynamic>.from(jsonDecode(pending.single.payloadJson!) as Map),
    );

    expect(history.single.attemptId, _attemptId);
    expect(history.single.answers, [1]);
    expect(history.single.score, 100);
    expect(pending, hasLength(1));
    expect(payload.ownerId, _ownerId);
    expect(payload.quizId, _exam.id);
    expect(payload.answers.single.questionId, _exam.questions.single.id);
    expect(payload.answers.single.selectedOptionIndex, 1);
    expect(payload.answers.single.isCorrect, isTrue);
    expect(await dataSource.loadAttempts('another-owner'), isEmpty);
  });

  test('does not queue local-only attempts for remote sync', () async {
    await dataSource.saveAttempt(
      ownerId: 'local',
      result: _result,
      exam: _exam,
      startedAt: DateTime.utc(2026, 11, 9, 10),
      queueForSync: false,
    );

    expect(await dataSource.pendingAttemptCount('local'), 0);
    expect(await dataSource.loadAttempts('local'), hasLength(1));
  });

  test(
    'marks a quiz result synced and removes its queue entry atomically',
    () async {
      await dataSource.saveAttempt(
        ownerId: _ownerId,
        result: _result,
        exam: _exam,
        startedAt: DateTime.utc(2026, 11, 9, 10),
        queueForSync: true,
      );
      final pending = (await dataSource.pendingAttempts(_ownerId)).single;

      await dataSource.markAttemptSynced(
        ownerId: _ownerId,
        attemptId: _attemptId,
        operationId: pending.id,
      );

      expect(await dataSource.pendingAttemptCount(_ownerId), 0);
      final row = (await database.getCachedQuizAttempts(_ownerId)).single;
      expect(row.syncStatus, 'synced');
    },
  );

  test('records failed sync attempts and schedules a retry', () async {
    await dataSource.saveAttempt(
      ownerId: _ownerId,
      result: _result,
      exam: _exam,
      startedAt: DateTime.utc(2026, 11, 9, 10),
      queueForSync: true,
    );
    final pending = (await dataSource.pendingAttempts(_ownerId)).single;

    await dataSource.recordAttemptSyncFailure(pending, StateError('offline'));

    final updated = (await dataSource.pendingAttempts(_ownerId)).isEmpty;
    final stored = await (database.select(
      database.pendingSyncOperations,
    )..where((operation) => operation.id.equals(pending.id))).getSingle();
    expect(updated, isTrue);
    expect(stored.attempts, 1);
    expect(stored.lastError, contains('offline'));
    expect(stored.nextAttemptAt, isNotNull);
  });
}

const _ownerId = 'c0a80123-4567-489a-8abc-123456789abc';
const _attemptId = 'a0a80123-4567-489a-8abc-123456789abc';

final _exam = Exam(
  id: 'b0a80123-4567-489a-8abc-123456789abc',
  subjectId: 'subject-1',
  title: 'Đề ngoại tuyến',
  chapterTitle: 'Chương 1',
  questionCount: 1,
  durationMinutes: 10,
  difficulty: 1,
  questions: [
    Question(
      id: 'd0a80123-4567-489a-8abc-123456789abc',
      examId: 'b0a80123-4567-489a-8abc-123456789abc',
      topic: 'Chương 1',
      chapterTitle: 'Chương 1',
      text: 'Đáp án đúng là?',
      options: const ['A', 'B', 'C', 'D'],
      correctIndex: 1,
      explanation: 'Đáp án B.',
    ),
  ],
);

final _result = QuizResult(
  attemptId: _attemptId,
  examId: _exam.id,
  correctCount: 1,
  wrongCount: 0,
  skippedCount: 0,
  durationMinutes: 1,
  durationSeconds: 60,
  score: 100,
  completedAt: DateTime.utc(2026, 11, 9, 10, 1),
  answers: const [1],
  checkedQuestions: const [true],
);
