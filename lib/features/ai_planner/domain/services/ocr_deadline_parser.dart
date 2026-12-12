import '../entities/ocr_deadline_candidate.dart';

class OcrDeadlineParser {
  const OcrDeadlineParser();

  static final _isoDate = RegExp(
    r'\b(\d{4})[./-](\d{1,2})[./-](\d{1,2})\b',
  );
  static final _dayFirstDate = RegExp(
    r'\b(\d{1,2})[./-](\d{1,2})(?:[./-](\d{2,4}))?\b',
  );
  static final _vietnameseDate = RegExp(
    r'ngày\s+(\d{1,2})\s+tháng\s+(\d{1,2})(?:\s+năm\s+(\d{4}))?',
    caseSensitive: false,
  );
  static final _time = RegExp(
    r'\b([01]?\d|2[0-3])\s*(?::\s*([0-5]\d)|h\s*([0-5]\d)?)\b',
    caseSensitive: false,
  );

  List<OcrDeadlineCandidate> parse(
    String text, {
    DateTime? referenceDate,
    List<String> subjectNames = const [],
  }) {
    final reference = referenceDate ?? DateTime.now();
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .toList(growable: false);
    final candidates = <OcrDeadlineCandidate>[];

    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final date = _dateIn(line, reference);
      if (line.isEmpty || date == null) continue;

      final timeMatch = _time.firstMatch(line);
      final hour = int.tryParse(timeMatch?.group(1) ?? '') ?? 9;
      final minute = int.tryParse(
            timeMatch?.group(2) ?? timeMatch?.group(3) ?? '',
          ) ??
          0;
      final dueAt = DateTime(date.year, date.month, date.day, hour, minute);
      final title = _cleanTitle(line, timeMatch);
      final context = index > 0 ? lines[index - 1] : '';
      final resolvedTitle = title.isEmpty
          ? _cleanTitle(context, null)
          : title;
      final subject = _findSubject('$context $line', subjectNames) ??
          _subjectFromLine(line) ??
          'Chưa xác định';

      candidates.add(
        OcrDeadlineCandidate(
          title: resolvedTitle.isEmpty ? 'Deadline học tập' : resolvedTitle,
          subject: subject,
          dueAt: dueAt,
        ),
      );
    }

    return candidates;
  }

  DateTime? _dateIn(String line, DateTime reference) {
    final isoMatch = _isoDate.firstMatch(line);
    if (isoMatch != null) {
      return _validDate(
        int.parse(isoMatch.group(1)!),
        int.parse(isoMatch.group(2)!),
        int.parse(isoMatch.group(3)!),
      );
    }

    final wordMatch = _vietnameseDate.firstMatch(line);
    final dateMatch = wordMatch ?? _dayFirstDate.firstMatch(line);
    if (dateMatch == null) return null;

    final day = int.parse(dateMatch.group(1)!);
    final month = int.parse(dateMatch.group(2)!);
    final yearGroup = wordMatch != null
        ? wordMatch.group(3)
        : dateMatch.group(3);
    var year = yearGroup == null
        ? reference.year
        : int.parse(yearGroup);
    if (year < 100) year += 2000;

    var date = _validDate(year, month, day);
    if (date == null) return null;
    if (yearGroup == null &&
        date.isBefore(DateTime(reference.year, reference.month, reference.day))) {
      date = _validDate(year + 1, month, day);
    }
    return date;
  }

  DateTime? _validDate(int year, int month, int day) {
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  String _cleanTitle(String value, RegExpMatch? timeMatch) {
        final dateMatch =
            _isoDate.firstMatch(value) ??
            _vietnameseDate.firstMatch(value) ??
            _dayFirstDate.firstMatch(value);
        var title = value;
        final matches = [dateMatch, timeMatch].whereType<RegExpMatch>().toList()
          ..sort((first, second) => second.start.compareTo(first.start));
        for (final match in matches) {
          title = title.replaceRange(match.start, match.end, ' ');
        }
    return title
        .replaceAll(
          RegExp(r'\b(ngày|tháng|năm|hạn nộp|deadline)\b', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'[\s:|,;–—-]+'), ' ')
        .trim();
  }

  String? _findSubject(String text, List<String> subjectNames) {
    final normalized = text.toLowerCase();
    for (final subject in subjectNames) {
      if (subject.trim().isNotEmpty &&
          normalized.contains(subject.trim().toLowerCase())) {
        return subject.trim();
      }
    }
    return null;
  }

  String? _subjectFromLine(String line) {
    final match = RegExp(
      r'(?:môn|subject)\s*:\s*([^,;|]+)',
      caseSensitive: false,
    ).firstMatch(line);
    final subject = match?.group(1)?.trim();
    if (subject == null || subject.isEmpty) return null;
    return subject.replaceAll(_dayFirstDate, '').trim();
  }
}
