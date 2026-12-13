import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/presentation/screens/timetable_import_review_screen.dart';

void main() {
  const draft = WeeklyScheduleDraft(
    entries: [
      ScheduleEntryDraft(weekday: 1, periods: [1], subject: 'Giai tich'),
    ],
  );

  Future<void> openReview(
    WidgetTester tester, {
    required WeeklyScheduleDraft draft,
    List<ScheduleEvent> savedEvents = const [],
    Future<void> Function(WeeklyScheduleDraft)? onConfirm,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => TimetableImportReviewScreen(
                      draft: draft,
                      savedEvents: savedEvents,
                      onConfirm: onConfirm,
                    ),
                  ),
                ),
                child: const Text('Mở bản nháp'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở bản nháp'));
    await tester.pumpAndSettle();
    expect(find.text('Kiểm tra thời khóa biểu'), findsOneWidget);
  }

  testWidgets('edits course and repeat choice before confirmation', (
    tester,
  ) async {
    WeeklyScheduleDraft? confirmed;
    await openReview(
      tester,
      draft: draft,
      onConfirm: (value) async => confirmed = value,
    );

    final subjectField = find.byKey(const ValueKey('subject-0'));
    await tester.scrollUntilVisible(
      subjectField,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(subjectField, 'Hoa hoc');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('repeat-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lặp hàng tuần').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmTimetableButton')));
    await tester.pumpAndSettle();

    expect(confirmed?.entries.single.subject, 'Hoa hoc');
    expect(confirmed?.entries.single.repeat, ClassRepeatChoice.weekly);
  });

  testWidgets(
    'shows saved duplicate and overlap warnings without dropping entries',
    (tester) async {
      final saved = ScheduleEvent(
        id: 'saved-1',
        title: 'Giai tich',
        subject: 'Giai tich',
        type: ScheduleEventType.classSession,
        format: ScheduleEventFormat.inClass,
        startsAt: DateTime(2026, 12, 7, 7, 30),
        endsAt: DateTime(2026, 12, 7, 8, 30),
        location: 'A101',
        note: '',
        repeat: 'Hằng tuần',
        reminder: '',
        checklist: const [],
      );
      final twoEntries = draft.copyWith(
        entries: [
          ...draft.entries,
          const ScheduleEntryDraft(
            weekday: 1,
            periods: [1],
            subject: 'Lap trinh',
          ),
        ],
      );
      await openReview(tester, draft: twoEntries, savedEvents: [saved]);

      final duplicateWarning = find.textContaining(
        'Có thể trùng lớp Giai tich',
      );
      final overlapWarning = find.textContaining(
        'Giờ học Giai tich và Lap trinh bị trùng',
      );
      await tester.scrollUntilVisible(
        duplicateWarning,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(duplicateWarning, findsOneWidget);
      await tester.scrollUntilVisible(
        overlapWarning,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(overlapWarning, findsOneWidget);
      expect(find.byKey(const ValueKey('entry-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('entry-1')), findsOneWidget);
    },
  );

  testWidgets('cancel leaves the draft unconfirmed', (tester) async {
    var called = false;
    await openReview(
      tester,
      draft: draft,
      onConfirm: (_) async => called = true,
    );

    await tester.tap(find.text('Hủy').last);
    await tester.pumpAndSettle();

    expect(called, isFalse);
    expect(find.text('Mở bản nháp'), findsOneWidget);
  });
}
