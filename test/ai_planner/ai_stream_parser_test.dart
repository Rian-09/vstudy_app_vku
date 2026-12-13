import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_stream_parser.dart';

void main() {
  test('collects streamed tokens and completion metadata', () {
    final parser = AiStreamParser();
    final tokens = <String>[];
    parser
      ..addLine('data: {"token":"Xin "}', onToken: tokens.add)
      ..addLine('data: {"token":"chào"}', onToken: tokens.add)
      ..addLine('data: {"done":true,"model":"test-model","chat_id":"chat-1"}');

    final answer = parser.finish();

    expect(tokens, ['Xin ', 'chào']);
    expect(answer.answer, 'Xin chào');
    expect(answer.model, 'test-model');
    expect(answer.chatId, 'chat-1');
  });

  test('parses a buffered SSE response when the HTTP client returns text', () {
    final parser = AiStreamParser();
    final tokens = <String>[];
    parser.addText(
      'data: {"token":"Câu trả lời"}\n\n'
      'data: {"done":true,"model":"test-model","chat_id":"chat-2"}\n\n',
      onToken: tokens.add,
    );

    final answer = parser.finish();

    expect(tokens, ['Câu trả lời']);
    expect(answer.answer, 'Câu trả lời');
    expect(answer.chatId, 'chat-2');
  });

  test('reports streamed server errors and incomplete responses', () {
    final failed = AiStreamParser();
    expect(
      () => failed.addLine('data: {"error":"Hết quota","code":"quota"}'),
      throwsFormatException,
    );

    expect(() => AiStreamParser().finish(), throwsFormatException);
  });
}
