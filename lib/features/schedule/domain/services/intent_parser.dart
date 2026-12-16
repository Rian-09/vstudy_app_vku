enum VoiceQuestionType { schedule, deadline, both, unknown }

class ParsedVoiceIntent {
  const ParsedVoiceIntent({required this.type, required this.date});
  final VoiceQuestionType type;
  final DateTime? date;
}

class IntentParser {
  const IntentParser();

  ParsedVoiceIntent parse(String input, {DateTime? now}) {
    final text = normalizeVietnamese(input);
    final date = _date(text, now ?? DateTime.now());
    final asksSchedule = RegExp(r'lich|tiet|hoc|buoi').hasMatch(text);
    final asksDeadline = RegExp(r'deadline|han|nop|bai tap|bai kiem tra')
        .hasMatch(text);
    final type = asksSchedule && asksDeadline
        ? VoiceQuestionType.both
        : asksSchedule
        ? VoiceQuestionType.schedule
        : asksDeadline
        ? VoiceQuestionType.deadline
        : VoiceQuestionType.unknown;
    return ParsedVoiceIntent(type: type, date: date);
  }

  DateTime? _date(String text, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (text.contains('hom nay')) return today;
    if (text.contains('ngay kia')) return today.add(const Duration(days: 2));
    if (RegExp(r'\b(hom qua|ngay truoc)\b').hasMatch(text)) {
      return today.subtract(const Duration(days: 1));
    }
    if (RegExp(r'\b(ngay mai|mai)\b').hasMatch(text)) {
      return today.add(const Duration(days: 1));
    }
    final numeric = RegExp(r'\bngay\s+(\d{1,2})[/-](\d{1,2})(?:[/-](\d{4}))?\b')
        .firstMatch(text);
    if (numeric != null) {
      final day = int.parse(numeric.group(1)!);
      final month = int.parse(numeric.group(2)!);
      final year = int.tryParse(numeric.group(3) ?? '') ?? now.year;
      final candidate = DateTime(year, month, day);
      if (candidate.day != day || candidate.month != month) return null;
      return candidate;
    }
    final weekdayMatch = RegExp(r'thu\s*(2|3|4|5|6|7)').firstMatch(text);
    if (weekdayMatch != null) {
      final weekday = int.parse(weekdayMatch.group(1)!) - 1;
      final delta = (weekday - today.weekday + 7) % 7;
      return today.add(Duration(days: delta == 0 ? 7 : delta));
    }
    return null;
  }
}

String normalizeVietnamese(String value) => value
    .toLowerCase()
    .replaceAll('đ', 'd')
    .replaceAll(RegExp(r'[áàảãạăắằẳẵặâấầẩẫậ]'), 'a')
    .replaceAll(RegExp(r'[éèẻẽẹêếềểễệ]'), 'e')
    .replaceAll(RegExp(r'[íìỉĩị]'), 'i')
    .replaceAll(RegExp(r'[óòỏõọôốồổỗộơớờởỡợ]'), 'o')
    .replaceAll(RegExp(r'[úùủũụưứừửữự]'), 'u')
    .replaceAll(RegExp(r'[ýỳỷỹỵ]'), 'y')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
