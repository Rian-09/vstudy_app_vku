import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/schedule_occurrence_override.dart';
import '../../domain/repositories/schedule_change_repository.dart';

class SharedPreferencesScheduleOccurrenceOverrideRepository
    implements ScheduleOccurrenceOverrideRepository {
  const SharedPreferencesScheduleOccurrenceOverrideRepository(this.userId);

  final String userId;

  String get _key => 'schedule_occurrence_overrides_v1_$userId';

  @override
  Future<List<ScheduleOccurrenceOverride>> getAll() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_key);
    if (encoded == null) return const [];
    try {
      final values = jsonDecode(encoded) as List;
      return values
          .whereType<Map>()
          .map((value) {
            final map = Map<String, Object?>.from(value);
            return ScheduleOccurrenceOverride(
              eventId: map['event_id'] as String,
              occurrenceDate: DateTime.parse(map['occurrence_date'] as String),
              cancelled: map['cancelled'] as bool? ?? false,
              movedToDate: DateTime.tryParse(
                map['moved_to_date'] as String? ?? '',
              ),
              startMinute: map['start_minute'] as int?,
              endMinute: map['end_minute'] as int?,
              room: map['room'] as String?,
            );
          })
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  @override
  Future<void> save(ScheduleOccurrenceOverride override) async {
    final preferences = await SharedPreferences.getInstance();
    final all = await getAll();
    final values = <String, ScheduleOccurrenceOverride>{
      for (final item in all) item.key: item,
      override.key: override,
    };
    final encoded = values.values
        .map(
          (item) => {
            'event_id': item.eventId,
            'occurrence_date': _date(item.occurrenceDate),
            'cancelled': item.cancelled,
            'moved_to_date': item.movedToDate == null
                ? null
                : _date(item.movedToDate!),
            'start_minute': item.startMinute,
            'end_minute': item.endMinute,
            'room': item.room,
          },
        )
        .toList(growable: false);
    await preferences.setString(_key, jsonEncode(encoded));
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
