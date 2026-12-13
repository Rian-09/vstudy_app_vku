import 'package:flutter_application_1/features/schedule/domain/services/deadline_voice_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = DeadlineVoiceParser();
  final now = DateTime(2026, 12, 13, 11, 30);

  test('parses task and the next named weekday from Vietnamese speech', () {
    final result = parser.parse('Nhắc tôi nộp báo cáo thứ 6', now: now);

    expect(result.title, 'Nộp báo cáo');
    expect(result.dueDate, DateTime(2026, 12, 18));
  });

  test('weekday with tuần sau resolves to that calendar week', () {
    final result = parser.parse(
      'Tạo deadline nộp báo cáo thứ sáu tuần sau',
      now: DateTime(2026, 12, 16, 11, 30),
    );

    expect(result.title, 'Nộp báo cáo');
    expect(result.dueDate, DateTime(2026, 12, 25));
  });

  test('keeps the existing date when speech has no date phrase', () {
    final result = parser.parse('Nhắc tôi nộp báo cáo', now: now);

    expect(result.title, 'Nộp báo cáo');
    expect(result.dueDate, isNull);
  });
}
