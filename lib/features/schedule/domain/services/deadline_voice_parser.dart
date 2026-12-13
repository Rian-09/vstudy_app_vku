class ParsedDeadlineVoiceCommand {
  const ParsedDeadlineVoiceCommand({
    required this.title,
    required this.dueDate,
  });

  final String title;
  final DateTime? dueDate;
}

class DeadlineVoiceParser {
  const DeadlineVoiceParser();

  ParsedDeadlineVoiceCommand parse(String transcript, {DateTime? now}) {
    final spoken = transcript.trim();
    if (spoken.isEmpty) {
      throw const FormatException('Chưa nhận được nội dung giọng nói.');
    }

    final today = now ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final weekAfter = RegExp(
      r'(?:tuần|tuan)\s+sau',
      caseSensitive: false,
    ).hasMatch(spoken);
    final weekday = _weekdayFrom(spoken);
    final dueDate = weekday == null
        ? _relativeDate(spoken, todayDate, weekAfter)
        : _dateForWeekday(weekday, todayDate, weekAfter);
    final title = _taskTitle(spoken);
    if (title.isEmpty) {
      throw const FormatException('Không nhận diện được tên deadline.');
    }
    return ParsedDeadlineVoiceCommand(title: title, dueDate: dueDate);
  }

  DateTime? _relativeDate(String spoken, DateTime today, bool weekAfter) {
    if (RegExp(r'(?:hôm nay|hom nay)', caseSensitive: false).hasMatch(spoken)) {
      return today;
    }
    if (RegExp(
      r'(?:ngày mai|ngay mai|\bmai\b)',
      caseSensitive: false,
    ).hasMatch(spoken)) {
      return today.add(const Duration(days: 1));
    }
    return weekAfter ? today.add(const Duration(days: 7)) : null;
  }

  DateTime _dateForWeekday(int weekday, DateTime today, bool weekAfter) {
    if (weekAfter) {
      final nextMonday = today
          .subtract(Duration(days: today.weekday - DateTime.monday))
          .add(const Duration(days: 7));
      return nextMonday.add(Duration(days: weekday - DateTime.monday));
    }
    final daysAhead =
        (weekday - today.weekday + DateTime.daysPerWeek) % DateTime.daysPerWeek;
    return today.add(Duration(days: daysAhead == 0 ? 7 : daysAhead));
  }

  int? _weekdayFrom(String spoken) {
    const patterns = <(int, String)>[
      (DateTime.monday, r'(?:thứ|thu)\s*(?:2|hai)'),
      (DateTime.tuesday, r'(?:thứ|thu)\s*(?:3|ba)'),
      (DateTime.wednesday, r'(?:thứ|thu)\s*(?:4|tư|tu)'),
      (DateTime.thursday, r'(?:thứ|thu)\s*(?:5|năm|nam)'),
      (DateTime.friday, r'(?:thứ|thu)\s*(?:6|sáu|sau)'),
      (DateTime.saturday, r'(?:thứ|thu)\s*(?:7|bảy|bay)'),
      (DateTime.sunday, r'(?:chủ|chu)\s*(?:nhật|nhat)'),
    ];
    for (final (weekday, expression) in patterns) {
      if (RegExp(expression, caseSensitive: false).hasMatch(spoken)) {
        return weekday;
      }
    }
    return null;
  }

  String _taskTitle(String spoken) {
    final title = spoken
        .replaceFirst(
          RegExp(
            r'^\s*(?:nhắc|nhac|tạo|tao|thêm|them|đặt|dat)\s+(?:(?:tôi|toi|mình|minh|em|anh|chị|chi)\s+)?(?:(?:deadline|lịch|việc)\s+)?',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(r'^\s*(?:deadline|lịch)\s*[:\-]?\s*', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(
            r'(?:thứ|thu)\s*(?:2|hai|3|ba|4|tư|tu|5|năm|nam|6|sáu|sau|7|bảy|bay)|(?:chủ|chu)\s*(?:nhật|nhat)',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'(?:ngày\s+mai|ngay\s+mai|\bmai\b|hôm\s+nay|hom\s+nay|tuần\s+sau|tuan\s+sau)',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[,.;!?]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (title.isEmpty) return title;
    return '${title.substring(0, 1).toUpperCase()}${title.substring(1)}';
  }
}
