import 'package:flutter_application_1/features/schedule/domain/services/intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = IntentParser();
  final now = DateTime(2026, 12, 16);
  final cases = <(String, VoiceQuestionType, int?)>[
    ('Mai mình có tiết gì', VoiceQuestionType.schedule, 17),
    ('Ngày mai có lịch học không', VoiceQuestionType.schedule, 17),
    ('Hôm nay mình học gì', VoiceQuestionType.schedule, 16),
    ('Ngày kia có tiết nào', VoiceQuestionType.schedule, 18),
    ('Hôm qua có tiết gì', VoiceQuestionType.schedule, 15),
    ('Thứ 2 có lịch học không', VoiceQuestionType.schedule, 21),
    ('Thứ 3 mình có tiết gì', VoiceQuestionType.schedule, 22),
    ('Thứ 4 có buổi học nào', VoiceQuestionType.schedule, 23),
    ('Thứ 5 có tiết không', VoiceQuestionType.schedule, 17),
    ('Thứ 6 học môn gì', VoiceQuestionType.schedule, 18),
    ('Thứ 7 có lịch học không', VoiceQuestionType.schedule, 19),
    ('Ngày 20/12 mình học gì', VoiceQuestionType.schedule, 20),
    ('Có deadline nào ngày mai', VoiceQuestionType.deadline, 17),
    ('Mai cần nộp bài gì', VoiceQuestionType.deadline, 17),
    ('Hôm nay có hạn nộp nào', VoiceQuestionType.deadline, 16),
    ('Ngày kia có deadline không', VoiceQuestionType.deadline, 18),
    ('Ngày 20/12 phải nộp gì', VoiceQuestionType.deadline, 20),
    ('Mai có tiết học và deadline nào', VoiceQuestionType.both, 17),
    ('Hôm nay có lịch và bài tập gì', VoiceQuestionType.both, 16),
    ('Ngày 20/12 có tiết và hạn nộp gì', VoiceQuestionType.both, 20),
    ('Cho mình biết tình hình ngày mai', VoiceQuestionType.unknown, 17),
  ];

  test('parses Vietnamese question type and date', () {
    for (final (phrase, type, day) in cases) {
      final result = parser.parse(phrase, now: now);
      expect(result.type, type, reason: phrase);
      expect(result.date?.day, day, reason: phrase);
    }
  });

  test('normalizes Vietnamese tone variants for intent recognition', () {
    expect(
      parser.parse('Mai co lich hoc?', now: now).type,
      VoiceQuestionType.schedule,
    );
    expect(
      parser.parse('Mai co deadline nop bai?', now: now).type,
      VoiceQuestionType.deadline,
    );
  });

  test('recognizes requests to open slides and documents', () {
    final cases = <(String, VoiceIntentAction, String)>[
      (
        'Mở slide Lịch sử tư tưởng',
        VoiceIntentAction.openDocument,
        'lich su tu tuong',
      ),
      ('Đọc slide môn Triết học', VoiceIntentAction.openDocument, 'triet hoc'),
      (
        'Xem tài liệu Lập trình web',
        VoiceIntentAction.openDocument,
        'lap trinh web',
      ),
      (
        'Mở bài giảng Cơ sở dữ liệu',
        VoiceIntentAction.openDocument,
        'co so du lieu',
      ),
      ('Mở thư viện tài liệu', VoiceIntentAction.openDocuments, ''),
    ];
    for (final (phrase, action, target) in cases) {
      final result = parser.parse(phrase, now: now);
      expect(result.action, action, reason: phrase);
      expect(result.target, target, reason: phrase);
    }
  });

  test('recognizes requests to open or start quizzes', () {
    final cases = <(String, VoiceIntentAction, String)>[
      ('Mở quiz Triết học', VoiceIntentAction.openQuiz, 'triet hoc'),
      ('Mở bài luyện tập môn Triết', VoiceIntentAction.openQuiz, 'triet'),
      ('Cho mình luyện tập Triết học', VoiceIntentAction.openQuiz, 'triet hoc'),
      ('Làm quiz môn Pháp luật', VoiceIntentAction.openQuiz, 'phap luat'),
      ('Chơi bài trắc nghiệm Đại số', VoiceIntentAction.openQuiz, 'dai so'),
      ('Mở quiz bất kỳ', VoiceIntentAction.openQuizzes, ''),
    ];
    for (final (phrase, action, target) in cases) {
      final result = parser.parse(phrase, now: now);
      expect(result.action, action, reason: phrase);
      expect(result.target, target, reason: phrase);
    }
  });
}
