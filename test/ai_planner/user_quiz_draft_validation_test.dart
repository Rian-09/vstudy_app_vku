import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';

void main() {
  test('accepts complete four-option AI questions', () {
    final draft = AiQuizDraft.fromResponse(
      sourceName: 'Tài liệu môn học',
      ownerId: 'owner-1',
      sourceType: 'saved',
      sourceDocumentId: 'document-1',
      expectedQuestionCount: 1,
      response: {
        'questions': [
          {'question': 'Câu hỏi?', 'options': ['A', 'B', 'C', 'D'], 'correctIndex': 2, 'explanation': 'Giải thích'},
        ],
      },
    );

    expect(draft.questions.single.options, hasLength(4));
    expect(draft.questions.single.correctIndex, 2);
    expect(draft.sourceDocumentId, 'document-1');
  });

  test('rejects incomplete or malformed AI question sets', () {
    expect(
      () => AiQuizDraft.fromResponse(
        sourceName: 'Tài liệu', ownerId: 'owner-1', sourceType: 'uploaded',
        expectedQuestionCount: 1,
        response: {'questions': [{'question': 'Sai?', 'options': ['A', 'B'], 'correctIndex': 0, 'explanation': ''}]},
      ),
      throwsFormatException,
    );
  });
}
