import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';

void main() {
  test('weekly draft exposes the VKU day and period grid', () {
    const draft = WeeklyScheduleDraft();

    expect(draft.days, hasLength(7));
    expect(draft.days.first, 'Thứ hai');
    expect(draft.days.last, 'Chủ nhật');
    expect(draft.periods, List<int>.generate(10, (index) => index + 1));
  });

  test('entry fields and recurrence can be edited without mutating source', () {
    const original = ScheduleEntryDraft(
      weekday: 2,
      periods: [3, 4],
      subject: 'Toán',
      location: 'A101',
    );

    final edited = original.copyWith(
      subject: 'Giải tích',
      repeat: ClassRepeatChoice.weekly,
      diagnostics: const ['Cần xác nhận phòng học'],
    );

    expect(original.subject, 'Toán');
    expect(original.repeat, ClassRepeatChoice.none);
    expect(edited.subject, 'Giải tích');
    expect(edited.periods, [3, 4]);
    expect(edited.repeat, ClassRepeatChoice.weekly);
    expect(edited.diagnostics, hasLength(1));
  });

  test('import session records status transitions and review draft', () {
    const session = ImportSession(
      sourceImage: '/tmp/timetable.png',
      status: TimetableImportStatus.selecting,
    );
    final recognizing = session.copyWith(
      status: TimetableImportStatus.recognizing,
    );
    final reviewing = recognizing.copyWith(
      status: TimetableImportStatus.reviewing,
      draft: const WeeklyScheduleDraft(),
    );
    final cancelled = reviewing.copyWith(
      status: TimetableImportStatus.cancelled,
      clearDraft: true,
    );

    expect(recognizing.status, TimetableImportStatus.recognizing);
    expect(reviewing.draft, isNotNull);
    expect(cancelled.status, TimetableImportStatus.cancelled);
    expect(cancelled.draft, isNull);
  });
}
