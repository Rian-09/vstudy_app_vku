import 'package:flutter_application_1/features/ai_planner/domain/services/ocr_schedule_parser.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = OcrScheduleParser();

  test('parses Vietnamese timetable line with subject and room', () {
    final drafts = parser.parse(
      '''Môn học: Triết học\n15/10/2026 12:00 - 14:30\nPhòng: A101''',
    );

    expect(drafts, hasLength(1));
    expect(drafts.single.subject, 'Triết học');
    expect(drafts.single.startsAt, DateTime(2026, 10, 15, 12));
    expect(drafts.single.endsAt, DateTime(2026, 10, 15, 14, 30));
    expect(drafts.single.location, 'A101');
  });

  test('handles a two-digit year and overnight end time', () {
    final draft = parser.parse('23/12/26 23:00-01:00').single;

    expect(draft.startsAt, DateTime(2026, 12, 23, 23));
    expect(draft.endsAt, DateTime(2026, 12, 24, 1));
  });

  test(
    'keeps a recognized date when the time is missing for later editing',
    () {
      final draft = parser.parse('Triết học\n15/10/2026').single;

      expect(draft.startsAt, DateTime(2026, 10, 15, 9));
      expect(draft.endsAt, DateTime(2026, 10, 15, 10));
      expect(draft.timeDetected, isFalse);
    },
  );

  test('finds a time range on a neighboring OCR line', () {
    final draft = parser.parse('15/10/2026\n08:30 - 10:00').single;

    expect(draft.startsAt, DateTime(2026, 10, 15, 8, 30));
    expect(draft.endsAt, DateTime(2026, 10, 15, 10));
    expect(draft.timeDetected, isTrue);
  });

  test('maps day-column headers and period rows to class blocks', () {
    final result = parser.parseWeekly([
      const RecognizedTimetableBlock(
        text: 'HAI',
        left: 100,
        top: 10,
        right: 150,
        bottom: 30,
        readingOrder: 0,
      ),
      const RecognizedTimetableBlock(
        text: 'BA',
        left: 250,
        top: 10,
        right: 300,
        bottom: 30,
        readingOrder: 1,
      ),
      const RecognizedTimetableBlock(
        text: 'TIET 1',
        left: 0,
        top: 100,
        right: 60,
        bottom: 120,
        readingOrder: 2,
      ),
      const RecognizedTimetableBlock(
        text: 'Giai tich 1\nV.A301',
        left: 100,
        top: 95,
        right: 195,
        bottom: 130,
        readingOrder: 3,
      ),
      const RecognizedTimetableBlock(
        text: 'TIET 2',
        left: 0,
        top: 150,
        right: 60,
        bottom: 170,
        readingOrder: 4,
      ),
      const RecognizedTimetableBlock(
        text: 'Lap trinh mang',
        left: 250,
        top: 145,
        right: 340,
        bottom: 180,
        readingOrder: 5,
      ),
    ]);

    expect(result.draft.entries, hasLength(2));
    expect(result.draft.entries[0].weekday, 1);
    expect(result.draft.entries[0].periods, [1]);
    expect(result.draft.entries[0].subject, 'Giai tich 1');
    expect(result.draft.entries[0].location, 'V.A301');
    expect(result.draft.entries[1].weekday, 2);
    expect(result.draft.entries[1].periods, [2]);
  });

  test('reports missing day columns and period labels instead of guessing', () {
    final result = parser.parseWeekly([
      const RecognizedTimetableBlock(
        text: 'HAI',
        left: 100,
        top: 10,
        right: 150,
        bottom: 30,
        readingOrder: 0,
      ),
      const RecognizedTimetableBlock(
        text: 'Giai tich',
        left: 100,
        top: 100,
        right: 190,
        bottom: 130,
        readingOrder: 1,
      ),
    ]);

    expect(result.draft.entries, isEmpty);
    expect(result.diagnostics, isNotEmpty);
  });

  test(
    'warns when two class blocks overlap on the same weekday and period',
    () {
      final result = parser.parseWeekly([
        const RecognizedTimetableBlock(
          text: 'HAI',
          left: 100,
          top: 10,
          right: 150,
          bottom: 30,
          readingOrder: 0,
        ),
        const RecognizedTimetableBlock(
          text: 'TIET 1',
          left: 0,
          top: 100,
          right: 60,
          bottom: 120,
          readingOrder: 1,
        ),
        const RecognizedTimetableBlock(
          text: 'Giai tich',
          left: 100,
          top: 95,
          right: 190,
          bottom: 130,
          readingOrder: 2,
        ),
        const RecognizedTimetableBlock(
          text: 'Lap trinh',
          left: 100,
          top: 96,
          right: 190,
          bottom: 132,
          readingOrder: 3,
        ),
      ]);

      expect(result.draft.entries, hasLength(2));
      expect(result.draft.validationIssues, hasLength(1));
      expect(result.draft.validationIssues.single, contains('trùng giờ'));
    },
  );

  test('maps Vietnamese diacritics and a class spanning adjacent periods', () {
    final result = parser.parseWeekly([
      const RecognizedTimetableBlock(
        text: 'THỨ TƯ',
        left: 200,
        top: 10,
        right: 260,
        bottom: 30,
        readingOrder: 0,
      ),
      const RecognizedTimetableBlock(
        text: 'TIẾT 1',
        left: 0,
        top: 100,
        right: 60,
        bottom: 120,
        readingOrder: 1,
      ),
      const RecognizedTimetableBlock(
        text: 'TIẾT 2',
        left: 0,
        top: 150,
        right: 60,
        bottom: 170,
        readingOrder: 2,
      ),
      const RecognizedTimetableBlock(
        text: 'Cơ sở dữ liệu',
        left: 200,
        top: 90,
        right: 270,
        bottom: 180,
        readingOrder: 3,
      ),
    ]);

    expect(result.draft.entries.single.weekday, 3);
    expect(result.draft.entries.single.periods, [1, 2]);
  });

  test('does not guess a class from unaligned or unusable OCR text', () {
    final result = parser.parseWeekly(const [
      RecognizedTimetableBlock(
        text: 'Lich hoc tuan nay - Phong dao tao',
        left: 12,
        top: 10,
        right: 260,
        bottom: 30,
        readingOrder: 0,
      ),
    ]);

    expect(result.draft.entries, isEmpty);
    expect(result.diagnostics, isNotEmpty);
  });
}
