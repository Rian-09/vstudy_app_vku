import '../entities/schedule_event.dart';
import '../repositories/schedule_repository.dart';
import '../../../ai_planner/domain/entities/ocr_schedule_draft.dart';
import '../../data/models/schedule_event_id.dart';

class GetScheduleEventsUseCase {
  const GetScheduleEventsUseCase(this._repository);
  final ScheduleRepository _repository;
  Future<List<ScheduleEvent>> call() => _repository.getEvents();
}

class GetScheduleEventUseCase {
  const GetScheduleEventUseCase(this._repository);
  final ScheduleRepository _repository;
  Future<ScheduleEvent?> call(String id) => _repository.getEventById(id);
}

class AddScheduleEventUseCase {
  const AddScheduleEventUseCase(this._repository);
  final ScheduleRepository _repository;
  Future<void> call(ScheduleEvent event) => _repository.addEvent(event);
}

class UpdateScheduleEventUseCase {
  const UpdateScheduleEventUseCase(this._repository);
  final ScheduleRepository _repository;
  Future<void> call(ScheduleEvent event) => _repository.updateEvent(event);
}

class DeleteScheduleEventUseCase {
  const DeleteScheduleEventUseCase(this._repository);
  final ScheduleRepository _repository;
  Future<void> call(String id) => _repository.deleteEvent(id);
}

class UpdateScheduleStatusUseCase {
  const UpdateScheduleStatusUseCase(this._repository);

  final ScheduleRepository _repository;

  Future<void> call(String id, ScheduleEventStatus status) =>
      _repository.updateStatus(id, status);
}

enum ScheduleConflictKind { overlap, duplicate }

class ScheduleConflict {
  const ScheduleConflict({
    required this.kind,
    required this.draftIndex,
    required this.message,
    this.eventId,
  });

  final ScheduleConflictKind kind;
  final int draftIndex;
  final String message;
  final String? eventId;
}

/// Uses weekday, time range, and normalized subject to identify duplicate
/// classes. Any time intersection on the same applicable day is an overlap.
class CompareScheduleDraftUseCase {
  const CompareScheduleDraftUseCase();

  List<ScheduleConflict> call(
    WeeklyScheduleDraft draft,
    List<ScheduleEvent> savedEvents, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final conflicts = <ScheduleConflict>[];
    for (var first = 0; first < draft.entries.length; first++) {
      for (var second = first + 1; second < draft.entries.length; second++) {
        final a = draft.entries[first];
        final b = draft.entries[second];
        if (a.weekday == b.weekday && a.periods.any(b.periods.contains)) {
          final exactDuplicate =
              _normalize(a.subject) == _normalize(b.subject) &&
              a.periods.toSet().difference(b.periods.toSet()).isEmpty &&
              b.periods.toSet().difference(a.periods.toSet()).isEmpty;
          conflicts.add(
            ScheduleConflict(
              kind: exactDuplicate
                  ? ScheduleConflictKind.duplicate
                  : ScheduleConflictKind.overlap,
              draftIndex: second,
              message: exactDuplicate
                  ? 'Có thể trùng lớp ${b.subject} trong bản thời khóa biểu.'
                  : 'Giờ học ${a.subject} và ${b.subject} bị trùng.',
            ),
          );
        }
      }
    }
    for (var index = 0; index < draft.entries.length; index++) {
      final entry = draft.entries[index];
      if (entry.periods.isEmpty ||
          entry.periods.any((period) => period < 1 || period > 10)) {
        continue;
      }
      final periods = [...entry.periods]..sort();
      final startMinute = vkuPeriodStartMinute(periods.first);
      final endMinute = vkuPeriodStartMinute(periods.last) + 60;
      final occurrence = _nextDate(entry.weekday, now);
      for (final event in savedEvents) {
        if (event.type != ScheduleEventType.classSession) continue;
        final repeatsWeekly = _isWeekly(event.repeat);
        if (repeatsWeekly
            ? event.startsAt.weekday != entry.weekday
            : !_sameDate(event.startsAt, occurrence)) {
          continue;
        }
        final eventStart = event.startsAt.hour * 60 + event.startsAt.minute;
        final eventEnd = event.endsAt.hour * 60 + event.endsAt.minute;
        final overlaps = startMinute < eventEnd && eventStart < endMinute;
        if (!overlaps) continue;
        final duplicate =
            _normalize(event.subject) == _normalize(entry.subject) &&
            eventStart == startMinute &&
            eventEnd == endMinute;
        conflicts.add(
          ScheduleConflict(
            kind: duplicate
                ? ScheduleConflictKind.duplicate
                : ScheduleConflictKind.overlap,
            draftIndex: index,
            eventId: event.id,
            message: duplicate
                ? 'Có thể trùng lớp ${entry.subject} với lịch đã lưu.'
                : 'Giờ học ${entry.subject} bị trùng với lịch đã lưu.',
          ),
        );
      }
    }
    return conflicts;
  }

  DateTime _nextDate(int weekday, DateTime from) {
    final base = DateTime(from.year, from.month, from.day);
    final offset = (weekday - base.weekday + 7) % 7;
    return base.add(Duration(days: offset));
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  bool _isWeekly(String value) =>
      value.toLowerCase().contains('tuần') ||
      value.toLowerCase().contains('weekly');
  String _normalize(String value) {
    var result = value.trim().toLowerCase();
    const accented =
        'áàảãạăắằẳẵặâấầẩẫậéèẻẽẹêếềểễệíìỉĩịóòỏõọôốồổỗộơớờởỡợúùủũụưứừửữựýỳỷỹỵđ';
    const plain =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var index = 0; index < accented.length; index++) {
      result = result.replaceAll(accented[index], plain[index]);
    }
    return result.replaceAll(RegExp(r'\s+'), '');
  }
}

class ConfirmTimetableScheduleUseCase {
  const ConfirmTimetableScheduleUseCase(this._repository);
  final ScheduleRepository _repository;

  Future<List<ScheduleEvent>> call(
    WeeklyScheduleDraft draft, {
    DateTime? today,
  }) async {
    final now = today ?? DateTime.now();
    final duplicateIndexes =
        const CompareScheduleDraftUseCase()(
              draft,
              await _repository.getEvents(),
              today: now,
            )
            .where(
              (conflict) => conflict.kind == ScheduleConflictKind.duplicate,
            )
            .map((conflict) => conflict.draftIndex)
            .toSet();
    final saved = <ScheduleEvent>[];
    for (var index = 0; index < draft.entries.length; index++) {
      if (duplicateIndexes.contains(index)) continue;
      final entry = draft.entries[index];
      if (entry.weekday < 1 || entry.weekday > 7 || entry.periods.isEmpty) {
        throw ArgumentError('Ngày hoặc tiết học chưa hợp lệ.');
      }
      final firstPeriod = entry.periods.reduce((a, b) => a < b ? a : b);
      final lastPeriod = entry.periods.reduce((a, b) => a > b ? a : b);
      final date = _nextDate(entry.weekday, now);
      final startMinute = vkuPeriodStartMinute(firstPeriod);
      final endMinute = vkuPeriodStartMinute(lastPeriod) + 60;
      final event = ScheduleEvent(
        id: newScheduleEventId(),
        title: entry.subject.trim().isEmpty ? 'Lớp học' : entry.subject.trim(),
        subject: entry.subject.trim(),
        type: ScheduleEventType.classSession,
        format: ScheduleEventFormat.inClass,
        startsAt: DateTime(
          date.year,
          date.month,
          date.day,
          startMinute ~/ 60,
          startMinute % 60,
        ),
        endsAt: DateTime(
          date.year,
          date.month,
          date.day,
          endMinute ~/ 60,
          endMinute % 60,
        ),
        location: entry.location.trim(),
        note: entry.note,
        repeat: entry.repeat == ClassRepeatChoice.weekly
            ? 'Hằng tuần'
            : 'Không lặp lại',
        reminder: 'Không nhắc trước',
        checklist: const [],
      );
      await _repository.addEvent(event);
      saved.add(event);
    }
    return saved;
  }

  DateTime _nextDate(int weekday, DateTime from) {
    final date = DateTime(from.year, from.month, from.day);
    return date.add(Duration(days: (weekday - date.weekday + 7) % 7));
  }
}
