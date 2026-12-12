import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_local_datasource.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';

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

  test(
    'caches published exams with questions and correct-answer data',
    () async {
      await dataSource.savePublishedBank(
        subjects: const [_subject],
        exams: [_exam],
      );

      final bank = await dataSource.loadPublishedBank();

      expect(bank, isNotNull);
      expect(bank!.subjects.single.name, 'Triết học');
      expect(bank.exams.single.title, 'Đề ngoại tuyến');
      expect(bank.exams.single.questions.single.options, ['A', 'B', 'C', 'D']);
      expect(bank.exams.single.questions.single.correctIndex, 2);
      expect(bank.exams.single.questions.single.explanation, 'Vì lý do C.');
    },
  );

  test('replaces cached published bank with newest content', () async {
    await dataSource.savePublishedBank(
      subjects: const [_subject],
      exams: [_exam],
    );
    await dataSource.savePublishedBank(
      subjects: const [_subject],
      exams: [_updatedExam],
    );

    final bank = await dataSource.loadPublishedBank();

    expect(bank!.exams, hasLength(1));
    expect(bank.exams.single.title, 'Đề cập nhật');
  });

  test('returns null when no quiz bank has been cached', () async {
    expect(await dataSource.loadPublishedBank(), isNull);
  });
}

const _subject = Subject(
  id: 'subject-1',
  name: 'Triết học',
  imageAsset: 'subject.png',
  questionCount: 1,
  examCount: 1,
  rating: 4,
  progress: 0.5,
);

final _exam = Exam(
  id: 'quiz-1',
  subjectId: 'subject-1',
  title: 'Đề ngoại tuyến',
  chapterTitle: 'Chương 1',
  questionCount: 1,
  durationMinutes: 10,
  difficulty: 1,
  questions: [
    Question(
      id: 'question-1',
      examId: 'quiz-1',
      topic: 'Chương 1',
      chapterTitle: 'Chương 1',
      text: 'Đáp án đúng là?',
      options: const ['A', 'B', 'C', 'D'],
      correctIndex: 2,
      explanation: 'Vì lý do C.',
    ),
  ],
);

final _updatedExam = Exam(
  id: 'quiz-1',
  subjectId: 'subject-1',
  title: 'Đề cập nhật',
  chapterTitle: 'Chương 1',
  questionCount: 1,
  durationMinutes: 10,
  difficulty: 1,
  questions: [
    Question(
      id: 'question-1',
      examId: 'quiz-1',
      topic: 'Chương 1',
      chapterTitle: 'Chương 1',
      text: 'Đáp án đúng là?',
      options: const ['A', 'B', 'C', 'D'],
      correctIndex: 2,
      explanation: 'Vì lý do C.',
    ),
  ],
);
