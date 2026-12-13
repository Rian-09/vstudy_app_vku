import 'package:flutter_application_1/features/schedule/data/datasources/calendar_service.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/presentation/screens/event_detail_screen.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('long checklist items wrap within the event detail screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const checklist =
        'Ôn nhẹ lại các công thức và lưu ý quan trọng trong tài liệu trước buổi thi';
    const eventId = 'event-detail-checklist-layout';
    CalendarService.instance.addEvent(
      CalendarEvent(
        id: eventId,
        title: 'Ôn tập',
        subject: 'Nền tảng',
        type: CalendarEventType.selfStudy,
        format: CalendarEventFormat.selfStudy,
        date: DateTime(2026, 12, 14),
        startTime: const TimeOfDay(hour: 13, minute: 0),
        endTime: const TimeOfDay(hour: 14, minute: 0),
        location: '',
        note: '',
        repeat: 'Không lặp lại',
        reminder: 'Trước 1 tiếng',
        checklist: const [checklist],
      ),
    );
    addTearDown(() => CalendarService.instance.deleteEvent(eventId));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(scheduleControllerProvider.notifier).load();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: EventDetailScreen(eventId: eventId)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(checklist), findsOneWidget);
    expect(tester.getSize(find.text(checklist)).height, greaterThan(13));
    expect(tester.takeException(), isNull);
  });
}
