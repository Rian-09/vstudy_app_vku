import 'package:home_widget/home_widget.dart';

import '../../domain/entities/schedule_event.dart';

class WidgetUpdater {
  const WidgetUpdater();

  Future<void> update(List<ScheduleEvent> events, {DateTime? now}) async {
    final current = now ?? DateTime.now();
    final tomorrow = DateTime(current.year, current.month, current.day + 1);
    final items =
        events
            .where(
              (event) =>
                  event.startsAt.year == tomorrow.year &&
                  event.startsAt.month == tomorrow.month &&
                  event.startsAt.day == tomorrow.day,
            )
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final classes = items
        .where((event) => event.type == ScheduleEventType.classSession)
        .map(
          (event) =>
              '${event.startsAt.hour.toString().padLeft(2, '0')}:${event.startsAt.minute.toString().padLeft(2, '0')} ${event.subject.isEmpty ? event.title : event.subject}${event.status == ScheduleEventStatus.cancelled ? ' · Đã nghỉ' : ''}',
        )
        .join('\n');
    final dues = items
        .where((event) => event.type == ScheduleEventType.deadline)
        .map(
          (event) =>
              '${event.title} · ${event.endsAt.hour.toString().padLeft(2, '0')}:${event.endsAt.minute.toString().padLeft(2, '0')}',
        )
        .join('\n');
    await HomeWidget.saveWidgetData<String>(
      'title',
      'Ngày mai · ${tomorrow.day}/${tomorrow.month}',
    );
    await HomeWidget.saveWidgetData<String>(
      'classes',
      classes.isEmpty ? 'Không có tiết học' : classes,
    );
    await HomeWidget.saveWidgetData<String>(
      'dues',
      dues.isEmpty ? 'Không có deadline' : dues,
    );
    await HomeWidget.updateWidget(androidName: 'VStudyWidgetProvider');
  }
}
