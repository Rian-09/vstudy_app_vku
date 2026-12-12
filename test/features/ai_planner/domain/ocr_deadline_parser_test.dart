import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/ai_planner/domain/services/ocr_deadline_parser.dart';

void main() {
  const parser = OcrDeadlineParser();
  final referenceDate = DateTime(2026, 11, 9);

  test('extracts title, subject, date, and time from a timetable line', () {
    final results = parser.parse(
      'Môn: Triết học - Thi giữa kỳ 25/11/2026 08:30',
      referenceDate: referenceDate,
      subjectNames: const ['Triết học'],
    );

    expect(results, hasLength(1));
    expect(results.single.title, 'Môn Triết học Thi giữa kỳ');
    expect(results.single.subject, 'Triết học');
    expect(results.single.dueAt, DateTime(2026, 11, 25, 8, 30));
  });

  test('parses Vietnamese date words and defaults missing time to 9 AM', () {
    final results = parser.parse(
      'Hạn nộp báo cáo ngày 25 tháng 11 năm 2026',
      referenceDate: referenceDate,
    );

    expect(results, hasLength(1));
    expect(results.single.title, 'báo cáo');
    expect(results.single.dueAt, DateTime(2026, 11, 25, 9));
  });

  test('rolls a yearless date forward when it has already passed', () {
    final results = parser.parse(
      'Kiểm tra 02/11 lúc 13h45',
      referenceDate: referenceDate,
    );

    expect(results, hasLength(1));
    expect(results.single.dueAt, DateTime(2027, 11, 2, 13, 45));
  });

  test('removes time correctly when it appears before the date', () {
    final results = parser.parse(
      '08:30 25/11/2026 Thi giữa kỳ',
      referenceDate: referenceDate,
    );

    expect(results, hasLength(1));
    expect(results.single.title, 'Thi giữa kỳ');
    expect(results.single.dueAt, DateTime(2026, 11, 25, 8, 30));
  });

  test('ignores invalid dates and lines without a date', () {
    final results = parser.parse(
      'Lịch kiểm tra\nNộp bài 31/02/2026\nThảo luận 12/12/2026',
      referenceDate: referenceDate,
    );

    expect(results, hasLength(1));
    expect(results.single.title, 'Thảo luận');
  });
}
