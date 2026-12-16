import 'package:material_ui/material_ui.dart';

class ParsedDeadlineVoiceCommand {
  const ParsedDeadlineVoiceCommand({
    required this.title,
    required this.dueDate,
    required this.startTime,
    required this.reminder,
  });

  final String title;
  final DateTime? dueDate;
  final TimeOfDay? startTime;
  final String? reminder;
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
    final dueDate =
        _explicitDate(spoken, todayDate) ??
        (weekday == null
            ? _relativeDate(spoken, todayDate, weekAfter)
            : _dateForWeekday(weekday, todayDate, weekAfter));
    final startTime = _timeFrom(spoken);
    final reminder = _reminderFrom(spoken);
    final title = _taskTitle(spoken);
    return ParsedDeadlineVoiceCommand(
      title: title.isEmpty ? 'Lịch mới' : title,
      dueDate: dueDate,
      startTime: startTime,
      reminder: reminder,
    );
  }

  DateTime? _explicitDate(String spoken, DateTime today) {
    final numeric = RegExp(r'\b(\d{1,2})[/-](\d{1,2})(?:[/-](\d{2,4}))?\b')
        .firstMatch(spoken);
    final natural = RegExp(
      r'ngày\s+(\d{1,2})\s+tháng\s+(\d{1,2})(?:\s+năm\s+(\d{4}))?',
      caseSensitive: false,
    ).firstMatch(spoken);
    final match = numeric ?? natural;
    if (match == null) return null;
    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    var year = int.tryParse(match.group(3) ?? '') ?? today.year;
    if (year < 100) year += 2000;
    if (day == null || month == null || month < 1 || month > 12) return null;
    if (match.group(3) == null && DateTime(year, month, day).isBefore(today)) {
      year++;
    }
    final result = DateTime(year, month, day);
    if (result.day != day || result.month != month) return null;
    return result;
  }

  TimeOfDay? _timeFrom(String spoken) {
    final match = RegExp(
      r'(?:lúc\s*)?(\d{1,2})(?:\s*:\s*(\d{2})|\s*h\s*(\d{0,2})|\s+giờ(?:\s+(\d{1,2}))?)\s*(sáng|chiều|tối|đêm)?',
      caseSensitive: false,
    ).firstMatch(spoken);
    if (match == null) return null;
    var hour = int.tryParse(match.group(1)!) ?? -1;
    final minute =
        int.tryParse(
          match.group(2) ?? match.group(3) ?? match.group(4) ?? '0',
        ) ??
        0;
    final period = (match.group(5) ?? '').toLowerCase();
    if (hour < 0 || hour > 24 || minute > 59 || (hour == 24 && minute != 0)) {
      return null;
    }
    if (period == 'chiều' || period == 'tối' || period == 'đêm') {
      if (hour < 12) hour += 12;
    } else if (period == 'sáng' && hour == 12) {
      hour = 0;
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  String? _reminderFrom(String spoken) {
    final normalized = spoken.toLowerCase();
    if (RegExp(
      r'(?:không|ko|k)\s*(?:cần\s*)?(?:nhắc|nhac)|đừng\s+nhắc|khỏi\s+nhắc',
    ).hasMatch(normalized)) {
      return 'Không nhắc trước';
    }
    final match = RegExp(
      r"(?:nhắc(?:\s+trước)?|nhac(?:\s+truoc)?|thông báo(?:\s+trước)?|trước|truoc)\s+([^\s]+(?:\s+[^\s]+)?)\s*(phút|phut|'|tiếng|tieng|giờ|gio|ngày|ngay)",
      caseSensitive: false,
    ).firstMatch(normalized);
    if (match == null) return null;
    final amount = _spokenNumber(match.group(1)!);
    if (amount == null || amount <= 0) return null;
    final unit = match.group(2)!;
    if (unit == 'phút' || unit == 'phut' || unit == "'") {
      return 'Trước $amount phút';
    }
    if (unit == 'ngày' || unit == 'ngay') return 'Trước $amount ngày';
    return 'Trước $amount tiếng';
  }

  int? _spokenNumber(String value) {
    final normalized = value.trim().toLowerCase();
    final numeric = int.tryParse(normalized);
    if (numeric != null) return numeric;
    const numbers = <String, int>{
      'một': 1,
      'mot': 1,
      'mốt': 1,
      'hai': 2,
      'ba': 3,
      'bốn': 4,
      'bon': 4,
      'tư': 4,
      'tu': 4,
      'năm': 5,
      'nam': 5,
      'sáu': 6,
      'sau': 6,
      'bảy': 7,
      'bay': 7,
      'tám': 8,
      'tam': 8,
      'chín': 9,
      'chin': 9,
      'mười': 10,
      'muoi': 10,
      'mười lăm': 15,
      'muoi lam': 15,
      'mười một': 11,
      'mười hai': 12,
      'mười ba': 13,
      'mười bốn': 14,
      'mười sáu': 16,
      'mười bảy': 17,
      'mười tám': 18,
      'mười chín': 19,
      'hai mươi': 20,
      'hai mươi lăm': 25,
      'ba mươi': 30,
      'bốn mươi lăm': 45,
      'nửa': 30,
    };
    return numbers[normalized];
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
            r'^\s*(?:nhắc|nhac|tạo|tao|thêm|them|đặt|dat|lên)\s+(?:(?:vào|lên)\s+)?(?:(?:lịch)\s+)?(?:(?:(?:cho\s+)?(?:tôi|toi|mình|minh|em|anh|chị|chi))\s+)?(?:(?:deadline|lịch|việc)\s+)?',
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
            r'\bngày\s+\d{1,2}\s+tháng\s+\d{1,2}(?:\s+năm\s+\d{4})?\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'\bngày\s+\d{1,2}(?:[/-]\d{1,2})?(?:[/-]\d{2,4})?\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'\b\d{1,2}\s+tháng\s+\d{1,2}(?:\s+năm\s+\d{4})?\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b'), ' ')
        .replaceAll(
          RegExp(
            r'\blúc\s+\d{1,2}(?:(?:\s*:\s*|\s*h\s*)\d{0,2}|\s+giờ(?:\s+\d{1,2})?)\s*(?:sáng|chiều|tối|đêm)?',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'\b\d{1,2}(?:(?:\s*:\s*|\s*h\s*)\d{0,2}|\s+giờ(?:\s+\d{1,2})?)\s*(?:sáng|chiều|tối|đêm)?\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r"(?:không|ko|k)\s*(?:cần\s*)?(?:nhắc|nhac)(?:\s+trước)?|đừng\s+nhắc(?:\s+trước)?|khỏi\s+nhắc(?:\s+trước)?|(?:nhắc|nhac)(?:\s+trước)?\s+(?:\d+|một|mot|mốt|hai|ba|bốn|bon|năm|nam|mười|muoi|nửa|mười\s+lăm|muoi\s+lam)(?:\s+(?:mươi|lăm|lam))?\s*(?:phút|phut|tiếng|tieng|giờ|gio|ngày|ngay|')",
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'^\s*môn\s+', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\b(?:cho\s+)?(?:tôi|mình|em|anh|chị)\s*$'), ' ')
        .replaceAll(
          RegExp(r'\b(?:vào|lúc|ngày|tháng|năm|trước)\b', caseSensitive: false),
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
