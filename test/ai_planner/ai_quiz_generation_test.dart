import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_remote_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';

void main() {
  late AiRemoteDataSource dataSource;

  setUp(() {
    dataSource = AiRemoteDataSource(
      SupabaseClient('https://example.supabase.co', 'test-anon-key'),
    );
  });

  test('requires exactly one selected source', () async {
    await expectLater(
      dataSource.generateQuiz(
        sourceName: 'Tài liệu',
        questionCount: 10,
        difficulty: 'Vừa',
      ),
      throwsArgumentError,
    );
    await expectLater(
      dataSource.generateQuiz(
        sourceName: 'Tài liệu',
        documentId: 'document-id',
        bytes: Uint8List.fromList([1]),
        fileName: 'source.pdf',
        questionCount: 10,
        difficulty: 'Vừa',
      ),
      throwsArgumentError,
    );
  });

  test('rejects upload larger than 15 MiB before making a request', () async {
    await expectLater(
      dataSource.generateQuiz(
        sourceName: 'source.pdf',
        bytes: Uint8List(15 * 1024 * 1024 + 1),
        fileName: 'source.pdf',
        questionCount: 10,
        difficulty: 'Vừa',
      ),
      throwsFormatException,
    );
  });

  test('rejects malformed or incomplete generated questions', () {
    expect(
      () => AiQuizDraft.fromResponse(
        sourceName: 'Giáo trình',
        ownerId: 'user-1',
        sourceType: 'saved',
        expectedQuestionCount: 1,
        response: {
          'questions': [
            {
              'question': 'Câu hỏi?',
              'options': ['A', 'B', 'C'],
              'correctIndex': 4,
              'explanation': '',
            },
          ],
        },
      ),
      throwsFormatException,
    );
    expect(
      () => AiQuizDraft.fromResponse(
        sourceName: 'Giáo trình',
        ownerId: 'user-1',
        sourceType: 'saved',
        expectedQuestionCount: 2,
        response: {
          'questions': [
            {
              'question': 'Câu hỏi?',
              'options': ['A', 'B', 'C', 'D'],
              'correctIndex': 2,
              'explanation': 'Giải thích',
            },
          ],
        },
      ),
      throwsFormatException,
    );
  });
}
