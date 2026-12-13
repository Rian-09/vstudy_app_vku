import '../entities/ocr_schedule_draft.dart';

class WeeklyOcrParseResult {
  const WeeklyOcrParseResult({required this.draft, required this.diagnostics});

  final WeeklyScheduleDraft draft;
  final List<String> diagnostics;
}

/// Parses common timetable OCR lines into drafts for user confirmation.
/// It deliberately does not save anything: the confirmation screen decides
/// whether a draft becomes a schedule event.
class OcrScheduleParser {
  const OcrScheduleParser();

  static const _dayLabels = <int, List<String>>{
    1: ['thứ hai', 'thu hai', 'hai', 't2', 'monday', 'mon'],
    2: ['thứ ba', 'thu ba', 'ba', 't3', 'tuesday', 'tue'],
    3: ['thứ tư', 'thu tu', 'tư', 'tu', 't4', 'wednesday', 'wed'],
    4: ['thứ năm', 'thu nam', 'năm', 'nam', 't5', 'thursday', 'thu'],
    5: ['thứ sáu', 'thu sau', 'sáu', 'sau', 't6', 'friday', 'fri'],
    6: ['thứ bảy', 'thu bay', 'bảy', 'bay', 't7', 'saturday', 'sat'],
    7: ['chủ nhật', 'chu nhat', 'cn', 'sunday', 'sun'],
  };
  static final _datePattern = RegExp(
    r'(?<!\d)(\d{1,2})\s*[/-]\s*(\d{1,2})(?:\s*[/-]\s*(\d{2,4}))?(?!\d)',
  );
  static final _timePattern = RegExp(
    r'(?<!\d)([01]?\d|2[0-3])\s*[:.]\s*([0-5]\d)\s*[-–—]\s*'
    r'([01]?\d|2[0-3])\s*[:.]\s*([0-5]\d)(?!\d)',
  );
  static final _subjectPattern = RegExp(
    r'(?:môn(?: học)?|subject)\s*[:：-]\s*(.+)',
    caseSensitive: false,
  );
  static final _locationPattern = RegExp(
    r'(?:phòng|room|địa điểm)\s*[:：-]\s*(.+)',
    caseSensitive: false,
  );

  List<OcrScheduleDraft> parse(String text, {int? defaultYear}) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    final drafts = <OcrScheduleDraft>[];
    for (var index = 0; index < lines.length; index++) {
      final date = _datePattern.firstMatch(lines[index]);
      final sameLineTime = _timePattern.firstMatch(lines[index]);
      if (date == null ||
          (sameLineTime != null && date.start > sameLineTime.start)) {
        continue;
      }
      final time = _findMatch(lines, _timePattern, index);

      final yearValue = int.tryParse(date.group(3) ?? '');
      final now = DateTime.now();
      var year = yearValue == null
          ? (defaultYear ?? now.year)
          : yearValue < 100
          ? 2000 + yearValue
          : yearValue;
      final month = int.parse(date.group(2)!);
      final day = int.parse(date.group(1)!);
      if (yearValue == null &&
          DateTime(
            year,
            month,
            day,
          ).isBefore(DateTime(now.year, now.month, now.day))) {
        year++;
      }
      final startHour = int.parse(time?.group(1) ?? '9');
      final startMinute = int.parse(time?.group(2) ?? '0');
      final endHour = int.parse(time?.group(3) ?? '10');
      final endMinute = int.parse(time?.group(4) ?? '0');
      final startsAt = DateTime(year, month, day, startHour, startMinute);
      var endsAt = DateTime(year, month, day, endHour, endMinute);
      if (!endsAt.isAfter(startsAt)) {
        endsAt = endsAt.add(const Duration(days: 1));
      }

      final subject =
          _findValue(lines, _subjectPattern, index) ?? 'Chưa xác định';
      final location = _findValue(lines, _locationPattern, index) ?? '';
      final title = subject == 'Chưa xác định'
          ? 'Lịch học ${_formatDate(startsAt)}'
          : subject;
      drafts.add(
        OcrScheduleDraft(
          title: title,
          subject: subject,
          startsAt: startsAt,
          endsAt: endsAt,
          location: location,
          note: time == null
              ? '${lines[index]} (OCR chưa nhận diện giờ; vui lòng chọn giờ trong biểu mẫu.)'
              : lines[index],
          timeDetected: time != null,
        ),
      );
    }
    return drafts;
  }

  /// Maps OCR boxes to the VKU weekday/period grid. Missing grid labels are
  /// reported instead of guessed so the learner can retry or enter manually.
  WeeklyOcrParseResult parseWeekly(List<RecognizedTimetableBlock> blocks) {
    final ordered = [...blocks]
      ..sort((a, b) => a.readingOrder.compareTo(b.readingOrder));
    final dayHeaders = <int, RecognizedTimetableBlock>{};
    final periodHeaders = <int, RecognizedTimetableBlock>{};
    for (final block in ordered) {
      final day = _dayFor(block.text);
      if (day != null) dayHeaders.putIfAbsent(day, () => block);
      final period = _periodFor(block.text);
      if (period != null) periodHeaders.putIfAbsent(period, () => block);
    }

    final diagnostics = <String>[];
    if (dayHeaders.isEmpty) {
      diagnostics.add('Không nhận diện được hàng ngày trong tuần.');
    }
    if (periodHeaders.isEmpty) {
      diagnostics.add('Không nhận diện được cột tiết học.');
    }
    final missingDays = [
      for (var day = 1; day <= 7; day++)
        if (!dayHeaders.containsKey(day)) day,
    ];
    if (missingDays.isNotEmpty && dayHeaders.isNotEmpty) {
      diagnostics.add(
        'Thiếu nhãn một số ngày; vui lòng kiểm tra ảnh hoặc nhập thủ công.',
      );
    }
    final missingPeriods = [
      for (var period = 1; period <= 10; period++)
        if (!periodHeaders.containsKey(period)) period,
    ];
    if (missingPeriods.isNotEmpty && periodHeaders.isNotEmpty) {
      diagnostics.add(
        'Thiếu nhãn một số tiết; các ô chưa xác định sẽ không được tự gán.',
      );
    }

    final headerMaxY = dayHeaders.values.fold<double>(
      0,
      (value, block) => value > block.bottom ? value : block.bottom,
    );
    final daysByX = dayHeaders.entries.toList()
      ..sort((a, b) => a.value.centerX.compareTo(b.value.centerX));
    final periodsByY = periodHeaders.entries.toList()
      ..sort((a, b) => a.value.centerY.compareTo(b.value.centerY));
    final entries = <ScheduleEntryDraft>[];
    final labels = <RecognizedTimetableBlock>{
      ...dayHeaders.values,
      ...periodHeaders.values,
    };

    for (final block in ordered) {
      if (labels.contains(block) || block.text.trim().isEmpty) continue;
      if (block.centerY <= headerMaxY ||
          daysByX.isEmpty ||
          periodsByY.isEmpty) {
        continue;
      }
      final dayHeader = _nearestX(block.centerX, daysByX);
      final dayIndex = daysByX.indexOf(dayHeader);
      final dayDistance = (block.centerX - dayHeader.value.centerX).abs();
      final dayTolerance = _columnTolerance(daysByX, dayIndex);
      if (dayDistance > dayTolerance) continue;

      final overlappingPeriods = <int>[];
      for (var index = 0; index < periodsByY.length; index++) {
        final row = periodsByY[index];
        final halfGap = _rowHalfGap(periodsByY, index);
        if (block.bottom >= row.value.centerY - halfGap &&
            block.top <= row.value.centerY + halfGap) {
          overlappingPeriods.add(row.key);
        }
      }
      if (overlappingPeriods.isEmpty) {
        final nearest = _nearestY(block.centerY, periodsByY);
        if ((block.centerY - nearest.value.centerY).abs() <=
            _rowHalfGap(periodsByY, periodsByY.indexOf(nearest))) {
          overlappingPeriods.add(nearest.key);
        }
      }
      if (overlappingPeriods.isEmpty) continue;
      overlappingPeriods.sort();

      final lines = block.text
          .split(RegExp(r'[\r\n]+'))
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      final room = _extractRoom(lines);
      final subjectLines = lines
          .where((line) => !_looksLikeRoom(line))
          .toList();
      final subject = subjectLines.join(' ').trim();
      final entryIssues = <String>[];
      if (subject.isEmpty || subject.length < 3) {
        entryIssues.add('Tên môn học chưa rõ.');
      }
      if (overlappingPeriods.length > 1 &&
          !_spansAdjacent(overlappingPeriods)) {
        entryIssues.add('Vị trí tiết nhận diện chưa chắc chắn.');
      }
      entries.add(
        ScheduleEntryDraft(
          weekday: dayHeader.key,
          periods: overlappingPeriods,
          subject: subject.isEmpty ? 'Chưa xác định' : subject,
          location: room,
          note: block.text,
          confidence: entryIssues.isEmpty ? 0.9 : 0.5,
          diagnostics: entryIssues,
        ),
      );
    }

    final conflicts = <String>[];
    for (var first = 0; first < entries.length; first++) {
      for (var second = first + 1; second < entries.length; second++) {
        final a = entries[first];
        final b = entries[second];
        if (a.weekday == b.weekday && a.periods.any(b.periods.contains)) {
          conflicts.add(
            'Có lớp trùng giờ vào ${WeeklyScheduleDraft.weekdays[a.weekday - 1]}, tiết ${a.periods.where(b.periods.contains).join(', ')}.',
          );
        }
      }
    }
    final duplicateKeys = <String>{};
    final duplicateIssues = <String>[];
    for (var first = 0; first < entries.length; first++) {
      for (var second = first + 1; second < entries.length; second++) {
        final a = entries[first];
        final b = entries[second];
        if (a.weekday == b.weekday &&
            a.periods.toSet().difference(b.periods.toSet()).isEmpty &&
            b.periods.toSet().difference(a.periods.toSet()).isEmpty &&
            _normalizedSubject(a.subject) == _normalizedSubject(b.subject)) {
          duplicateKeys.add('$first:$second');
          duplicateIssues.add(
            'Có thể trùng lớp ${a.subject} vào ${WeeklyScheduleDraft.weekdays[a.weekday - 1]}.',
          );
        }
      }
    }
    diagnostics.addAll(conflicts);
    diagnostics.addAll(duplicateIssues);
    if (entries.isEmpty && diagnostics.isEmpty) {
      diagnostics.add('Không nhận diện được lớp học nào từ ảnh.');
    }
    return WeeklyOcrParseResult(
      draft: WeeklyScheduleDraft(
        entries: entries,
        validationIssues: [...conflicts, ...duplicateIssues],
      ),
      diagnostics: diagnostics,
    );
  }

  int? _dayFor(String text) {
    final normalized = _normalize(text);
    for (final entry in _dayLabels.entries) {
      if (entry.value.any(
        (label) => normalized == label || normalized.contains('$label '),
      )) {
        return entry.key;
      }
    }
    return null;
  }

  int? _periodFor(String text) {
    final match = RegExp(
      r'(?:ti[eế]t|period|p)\s*([1-9]|10)\b',
      caseSensitive: false,
    ).firstMatch(_normalize(text));
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  String _normalize(String value) {
    var result = value.toLowerCase().trim();
    const from =
        'áàảãạăắằẳẵặâấầẩẫậéèẻẽẹêếềểễệíìỉĩịóòỏõọôốồổỗộơớờởỡợúùủũụưứừửữựýỳỷỹỵđ';
    const to =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var index = 0; index < from.length; index++) {
      result = result.replaceAll(from[index], to[index]);
    }
    return result.replaceAll(RegExp(r'\s+'), ' ');
  }

  String _normalizedSubject(String value) =>
      _normalize(value).replaceAll(RegExp(r'\s+'), '');

  bool _looksLikeRoom(String line) => RegExp(
    r'\b(?:[A-Z]\.?[A-Z]?\s*\d{2,4}|K\.?\s*\d{3})\b',
    caseSensitive: false,
  ).hasMatch(line.trim());

  String _extractRoom(List<String> lines) {
    for (final line in lines.reversed) {
      final match = RegExp(
        r'\b([A-Z]\.?[A-Z]?\s*\d{2,4}|K\.?\s*\d{3})\b',
        caseSensitive: false,
      ).firstMatch(line.trim());
      if (match != null) {
        return match.group(1)!.replaceAll(RegExp(r'\s+'), '').toUpperCase();
      }
    }
    return '';
  }

  bool _spansAdjacent(List<int> periods) {
    for (var index = 1; index < periods.length; index++) {
      if (periods[index] != periods[index - 1] + 1) return false;
    }
    return true;
  }

  MapEntry<int, RecognizedTimetableBlock> _nearestX(
    double x,
    List<MapEntry<int, RecognizedTimetableBlock>> headers,
  ) => headers.reduce(
    (a, b) =>
        (x - a.value.centerX).abs() <= (x - b.value.centerX).abs() ? a : b,
  );

  MapEntry<int, RecognizedTimetableBlock> _nearestY(
    double y,
    List<MapEntry<int, RecognizedTimetableBlock>> headers,
  ) => headers.reduce(
    (a, b) =>
        (y - a.value.centerY).abs() <= (y - b.value.centerY).abs() ? a : b,
  );

  double _columnTolerance(
    List<MapEntry<int, RecognizedTimetableBlock>> headers,
    int index,
  ) {
    final gaps = <double>[];
    if (index > 0) {
      gaps.add(headers[index].value.centerX - headers[index - 1].value.centerX);
    }
    if (index < headers.length - 1) {
      gaps.add(headers[index + 1].value.centerX - headers[index].value.centerX);
    }
    return gaps.isEmpty
        ? double.infinity
        : gaps.reduce((a, b) => a < b ? a : b) / 2;
  }

  double _rowHalfGap(
    List<MapEntry<int, RecognizedTimetableBlock>> headers,
    int index,
  ) {
    if (headers.length == 1) {
      return (headers.single.value.bottom - headers.single.value.top).abs() +
          20;
    }
    final gaps = <double>[];
    if (index > 0) {
      gaps.add(headers[index].value.centerY - headers[index - 1].value.centerY);
    }
    if (index < headers.length - 1) {
      gaps.add(headers[index + 1].value.centerY - headers[index].value.centerY);
    }
    return gaps.reduce((a, b) => a < b ? a : b) / 2;
  }

  RegExpMatch? _findMatch(
    List<String> lines,
    RegExp pattern,
    int currentIndex,
  ) {
    for (final index in [currentIndex, currentIndex - 1, currentIndex + 1]) {
      if (index < 0 || index >= lines.length) continue;
      final match = pattern.firstMatch(lines[index]);
      if (match != null) return match;
    }
    return null;
  }

  String? _findValue(List<String> lines, RegExp pattern, int currentIndex) {
    for (final index in [currentIndex, currentIndex - 1, currentIndex + 1]) {
      if (index < 0 || index >= lines.length) continue;
      final match = pattern.firstMatch(lines[index]);
      final value = match?.group(1)?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
