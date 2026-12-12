import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_local_datasource.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';

void main() {
  late AppDatabase database;
  late QuizLocalDataSource localDataSource;
  late QuizService service;
  late List<Subject> originalSubjects;
  late List<Exam> originalExams;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    localDataSource = QuizLocalDataSource(database);
    service = QuizService.instance;
    originalSubjects = List.of(QuizService.subjects);
    originalExams = List.of(QuizService.exams);
  });

  tearDown(() async {
    QuizService.subjects = originalSubjects;
    QuizService.exams = originalExams;
    await database.close();
  });

  test('hydrates valid published quiz rows and caches the bank', () async {
    final client = _clientFor(_publishedRows);
    addTearDown(client.dispose);

    await service.hydrateFromSupabase(client, localDataSource: localDataSource);

    expect(QuizService.subjects, hasLength(1));
    expect(
      QuizService.subjects.single.imageAsset,
      contains('subject_philosophy'),
    );
    expect(QuizService.subjects.single.questionCount, 1);
    expect(QuizService.subjects.single.examCount, 1);
    expect(QuizService.exams, hasLength(1));
    expect(QuizService.exams.single.durationMinutes, 20);
    expect(QuizService.exams.single.questions.single.options, [
      'A',
      'B',
      'C',
      'D',
    ]);
    expect(QuizService.exams.single.questions.single.correctIndex, 2);

    final cachedBank = await localDataSource.loadPublishedBank();
    expect(cachedBank?.exams.single.id, 'remote-quiz');
  });

  test(
    'keeps the existing bank when Supabase has no valid quiz rows',
    () async {
      final existingSubjects = QuizService.subjects;
      final existingExams = QuizService.exams;
      final client = _clientFor(const {});
      addTearDown(client.dispose);

      await service.hydrateFromSupabase(
        client,
        localDataSource: localDataSource,
      );

      expect(QuizService.subjects, same(existingSubjects));
      expect(QuizService.exams, same(existingExams));
      expect(await localDataSource.loadPublishedBank(), isNull);
    },
  );
}

SupabaseClient _clientFor(
  Map<String, List<Map<String, dynamic>>> rowsByTable,
) => SupabaseClient(
  'http://localhost:54321',
  'test-anon-key',
  httpClient: MockClient((request) async {
    final rows = rowsByTable[request.url.pathSegments.last] ?? const [];
    return http.Response(
      jsonEncode(rows),
      200,
      request: request,
      headers: const {'content-type': 'application/json'},
    );
  }),
);

final _publishedRows = <String, List<Map<String, dynamic>>>{
  'subjects': [
    {'id': 'remote-subject', 'name': 'Triết học', 'code': 'TRIET'},
  ],
  'quizzes': [
    {
      'id': 'remote-quiz',
      'subject_id': 'remote-subject',
      'title': 'Remote quiz',
      'description': 'Chapter one',
      'duration_minutes': 20,
    },
  ],
  'quiz_questions': [
    {
      'id': 'remote-question',
      'quiz_id': 'remote-quiz',
      'chapter_title': 'Chapter one',
      'question_text': 'Which answer is correct?',
      'explanation': 'The third option is correct.',
    },
  ],
  'quiz_options': [
    {
      'question_id': 'remote-question',
      'option_index': 0,
      'option_text': 'A',
      'is_correct': false,
    },
    {
      'question_id': 'remote-question',
      'option_index': 1,
      'option_text': 'B',
      'is_correct': false,
    },
    {
      'question_id': 'remote-question',
      'option_index': 2,
      'option_text': 'C',
      'is_correct': true,
    },
    {
      'question_id': 'remote-question',
      'option_index': 3,
      'option_text': 'D',
      'is_correct': false,
    },
  ],
};
