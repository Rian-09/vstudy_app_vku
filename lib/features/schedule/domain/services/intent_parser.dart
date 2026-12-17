enum VoiceQuestionType { schedule, deadline, both, unknown }

enum VoiceIntentAction {
  ask,
  openDocuments,
  openDocument,
  openQuizzes,
  openQuiz,
}

class ParsedVoiceIntent {
  const ParsedVoiceIntent({
    required this.type,
    required this.date,
    this.action = VoiceIntentAction.ask,
    this.target = '',
  });
  final VoiceQuestionType type;
  final DateTime? date;
  final VoiceIntentAction action;
  final String target;
}

class IntentParser {
  const IntentParser();

  ParsedVoiceIntent parse(String input, {DateTime? now}) {
    final text = normalizeVietnamese(input);
    final openVerb = RegExp(r'\b(mo|doc|xem|bat|lam|choi|luyen)\b')
        .hasMatch(text);
    final asksDocument = RegExp(
      r'\b(slide|tai lieu|bai giang|giao trinh|thu vien)\b',
    ).hasMatch(text);
    final asksQuiz = RegExp(
      r'\b(quiz|bai quiz|bai trac nghiem|de thi|luyen tap|luyen)\b',
    )
        .hasMatch(text);
    if (openVerb && asksDocument) {
      if (RegExp(r'\bthu vien\b').hasMatch(text)) {
        return const ParsedVoiceIntent(
          type: VoiceQuestionType.unknown,
          date: null,
          action: VoiceIntentAction.openDocuments,
        );
      }
      final target = text
          .replaceFirst(RegExp(r'\b(mo|doc|xem)\b'), '')
          .replaceFirst(
            RegExp(r'\b(slide|tai lieu|bai giang|giao trinh|thu vien)\b'),
            '',
          )
          .replaceAll(
            RegExp(
              r'\b(thu vien|mon|lop|nao|bat ky|giup|cho toi|cho minh|len|nhe|di)\b',
            ),
            '',
          )
          .trim();
      return ParsedVoiceIntent(
        type: VoiceQuestionType.unknown,
        date: null,
        action: target.isEmpty
            ? VoiceIntentAction.openDocuments
            : VoiceIntentAction.openDocument,
        target: target,
      );
    }
    if (openVerb && asksQuiz) {
      final target = text
          .replaceFirst(RegExp(r'\b(mo|xem|bat|lam|choi)\b'), '')
          .replaceFirst(
            RegExp(
              r'\b(bai trac nghiem|bai quiz|bai luyen tap|bai luyen|luyen tap|luyen|de thi|quiz)\b',
            ),
            '',
          )
          .replaceAll(
            RegExp(
              r'\b(mon|lop|nao|bat ky|ten|giup|cho toi|cho minh|len|nhe|di)\b',
            ),
            '',
          )
          .trim();
      return ParsedVoiceIntent(
        type: VoiceQuestionType.unknown,
        date: null,
        action: target.isEmpty
            ? VoiceIntentAction.openQuizzes
            : VoiceIntentAction.openQuiz,
        target: target,
      );
    }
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
