import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_application_1/features/schedule/presentation/screens/calendar_screen.dart';

class _FakeRepository implements ScheduleRepository {
  _FakeRepository(this.events);
  final List<ScheduleEvent> events;
  @override
  Future<List<ScheduleEvent>> getEvents() async => events;
  @override
  Future<ScheduleEvent?> getEventById(String id) async => null;
  @override
  Future<void> addEvent(ScheduleEvent event) async => events.add(event);
  @override
  Future<void> updateEvent(ScheduleEvent event) async {}
  @override
  Future<void> deleteEvent(String id) async {}
  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {}
}

void main() {
  testWidgets('saved owner schedule appears in the upcoming calendar view', (
    tester,
  ) async {
    final now = DateTime.now();
    final event = ScheduleEvent(
      id: 'weekly-class',
      title: 'Giải tích đã xác nhận',
      subject: 'Giải tích',
      type: ScheduleEventType.classSession,
      format: ScheduleEventFormat.inClass,
      startsAt: DateTime(now.year, now.month, now.day, 7, 30),
      endsAt: DateTime(now.year, now.month, now.day, 8, 30),
      location: 'A101',
      note: '',
      repeat: 'Hằng tuần',
      reminder: '',
      checklist: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scheduleRepositoryProvider.overrideWithValue(
            _FakeRepository([event]),
          ),
        ],
        child: const MaterialApp(home: CalendarScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Giải tích đã xác nhận'), findsOneWidget);
  });
}
