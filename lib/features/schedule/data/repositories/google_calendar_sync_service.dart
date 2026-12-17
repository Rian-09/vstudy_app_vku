// Keep descriptive public constructor names while retaining private fields.
// ignore_for_file: prefer_initializing_formals

import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/schedule_event.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../../domain/repositories/schedule_change_repository.dart';
import '../../domain/entities/schedule_occurrence_override.dart';
import '../datasources/google_gmail_data_source.dart';

/// Synchronizes app events to the dedicated V-STUDY Google calendar.
class GoogleCalendarSyncService {
  GoogleCalendarSyncService({
    required GoogleGmailDataSource google,
    required ScheduleRepository schedules,
    required ScheduleOccurrenceOverrideRepository overrides,
    required SupabaseClient client,
  }) : _google = google,
       _schedules = schedules,
       _overrides = overrides,
       _client = client;

  final GoogleGmailDataSource _google;
  final ScheduleRepository _schedules;
  final ScheduleOccurrenceOverrideRepository _overrides;
  final SupabaseClient _client;

  Future<void> sync() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Vui lòng đăng nhập.');
    final api = _google.calendarApi;
    final calendarId = await _getOrCreateCalendar(api);
    final storedEvents = await _schedules.getEvents();
    final overrides = await _overrides.getAll();
    final events = storedEvents
        .map((event) => _withScheduleOverride(event, overrides))
        .toList(growable: false);
    final rows = await _client
        .from('calendar_sync_map')
        .select()
        .eq('user_id', userId);
    final mappings = <String, Map<String, dynamic>>{
      for (final row in rows)
        (row['local_event_id'] as String): Map<String, dynamic>.from(row),
    };
    final alive = events.map((event) => event.id).toSet();

    for (final event in events) {
      final mapping = mappings[event.id];
      final oldGoogleId = mapping?['google_event_id'] as String?;
      final remote = _toGoogle(event);
      if (oldGoogleId == null) {
        final created = await api.events.insert(remote, calendarId);
        final googleId = created.id;
        if (googleId == null) continue;
        await _client.from('calendar_sync_map').upsert({
          'user_id': userId,
          'local_event_id': event.id,
          'google_event_id': googleId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'user_id,local_event_id');
      } else {
        final googleEvent = await api.events.get(calendarId, oldGoogleId);
        final googleUpdated = googleEvent.updated;
        final localUpdated = event.updatedAt;
        if (googleUpdated != null &&
            (localUpdated == null || googleUpdated.isAfter(localUpdated))) {
          final pulled = _fromGoogle(event, googleEvent);
          await _schedules.updateEvent(pulled);
        } else {
          await api.events.update(remote, calendarId, oldGoogleId);
        }
        await _client
            .from('calendar_sync_map')
            .update({'updated_at': DateTime.now().toUtc().toIso8601String()})
            .eq('user_id', userId)
            .eq('local_event_id', event.id);
      }
    }

    // Remove remote events whose source event was deleted in V-STUDY.
    for (final entry in mappings.entries) {
      if (alive.contains(entry.key)) continue;
      await api.events.delete(
        calendarId,
        entry.value['google_event_id'] as String,
      );
      await _client
          .from('calendar_sync_map')
          .delete()
          .eq('user_id', userId)
          .eq('local_event_id', entry.key);
    }
  }

  ScheduleEvent _withScheduleOverride(
    ScheduleEvent event,
    List<ScheduleOccurrenceOverride> overrides,
  ) {
    final override = overrides
        .where((value) => value.eventId == event.id)
        .where((value) => _sameDate(value.occurrenceDate, event.startsAt) ||
            (event.repeat.toLowerCase().contains('tuần') &&
                value.occurrenceDate.weekday == event.startsAt.weekday))
        .toList()
      ..sort((a, b) => b.occurrenceDate.compareTo(a.occurrenceDate));
    if (override.isEmpty) return event;
    final value = override.first;
    final date = value.movedToDate ?? value.occurrenceDate;
    final startMinute = value.startMinute ?? event.startsAt.hour * 60 + event.startsAt.minute;
    final endMinute = value.endMinute ?? event.endsAt.hour * 60 + event.endsAt.minute;
    return event.copyWith(
      startsAt: DateTime(date.year, date.month, date.day, startMinute ~/ 60, startMinute % 60),
      endsAt: DateTime(date.year, date.month, date.day, endMinute ~/ 60, endMinute % 60),
      location: value.room ?? event.location,
      status: value.cancelled ? ScheduleEventStatus.cancelled : event.status,
      // An accepted mail override is a user-approved local change and should
      // be pushed to Google rather than replaced by the unchanged template.
      updatedAt: DateTime.now().toUtc(),
    );
  }

  bool _sameDate(DateTime first, DateTime second) =>
      first.year == second.year && first.month == second.month && first.day == second.day;

  Future<String> _getOrCreateCalendar(calendar.CalendarApi api) async {
    final calendars = await api.calendarList.list();
    for (final item
        in calendars.items ?? const <calendar.CalendarListEntry>[]) {
      if (item.summary == 'V-STUDY' && item.id != null) return item.id!;
    }
    final created = await api.calendars.insert(
      calendar.Calendar(
        summary: 'V-STUDY',
        timeZone: DateTime.now().timeZoneName,
      ),
    );
    return created.id ?? (throw StateError('Không tạo được lịch V-STUDY.'));
  }

  calendar.Event _toGoogle(ScheduleEvent event) => calendar.Event(
    summary: event.status == ScheduleEventStatus.cancelled
        ? 'ĐÃ NGHỈ · ${event.title}'
        : event.title,
    description: [
      event.subject,
      event.note,
    ].where((value) => value.isNotEmpty).join('\n'),
    location: event.location,
    start: calendar.EventDateTime(dateTime: event.startsAt.toUtc()),
    end: calendar.EventDateTime(dateTime: event.endsAt.toUtc()),
    status: 'confirmed',
    extendedProperties: calendar.EventExtendedProperties(
      private: {'vstudyEventId': event.id},
    ),
  );

  ScheduleEvent _fromGoogle(ScheduleEvent current, calendar.Event remote) =>
      current.copyWith(
        title: remote.summary ?? current.title,
        location: remote.location ?? current.location,
        note: remote.description ?? current.note,
        startsAt: remote.start?.dateTime?.toLocal() ?? current.startsAt,
        endsAt: remote.end?.dateTime?.toLocal() ?? current.endsAt,
        status: remote.status == 'cancelled'
            ? ScheduleEventStatus.cancelled
            : current.status,
      );
}
