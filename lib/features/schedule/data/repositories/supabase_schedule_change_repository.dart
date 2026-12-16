import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/schedule_change.dart';
import '../../domain/repositories/schedule_change_repository.dart';

class SupabaseScheduleChangeRepository implements ScheduleChangeRepository {
  const SupabaseScheduleChangeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<void> savePending(String userId, List<ScheduleChange> changes) async {
    if (changes.isEmpty) return;
    await _client.from('schedule_changes').upsert([
      for (final change in changes)
        {
          'user_id': userId,
          'gmail_message_id': change.gmailMessageId,
          'type': _typeName(change.type),
          'subject': change.subject,
          'original_date': _date(change.originalDate),
          'new_date': _date(change.newDate),
          'slot': change.slot,
          'room': change.room,
          'reason': change.reason,
          'confidence': change.confidence,
          'status': 'pending',
        },
    ], onConflict: 'user_id,gmail_message_id', ignoreDuplicates: true);
  }

  @override
  Future<List<ScheduleChange>> getPending(String userId) async {
    final rows = await _client
        .from('schedule_changes')
        .select()
        .eq('user_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return (rows as List)
        .whereType<Map>()
        .map((row) => _fromJson(Map<String, Object?>.from(row)))
        .toList(growable: false);
  }

  @override
  Future<void> setStatus(String id, ScheduleChangeStatus status) async {
    await _client.from('schedule_changes').update({
      'status': status.name,
    }).eq('id', id);
  }

  ScheduleChange _fromJson(Map<String, Object?> json) => ScheduleChange(
    id: json['id'] as String,
    gmailMessageId: json['gmail_message_id'] as String? ?? '',
    type: scheduleChangeTypeFromString(json['type'] as String? ?? 'other'),
    subject: json['subject'] as String? ?? '',
    originalDate: scheduleChangeDate(json['original_date']),
    newDate: scheduleChangeDate(json['new_date']),
    slot: json['slot'] as String? ?? '',
    room: json['room'] as String? ?? '',
    reason: json['reason'] as String? ?? '',
    confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
    status: ScheduleChangeStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => ScheduleChangeStatus.pending,
    ),
  );

  String _typeName(ScheduleChangeType type) => switch (type) {
    ScheduleChangeType.cancel => 'cancel',
    ScheduleChangeType.makeup => 'makeup',
    ScheduleChangeType.roomChange => 'room_change',
    ScheduleChangeType.timeChange => 'time_change',
    ScheduleChangeType.exam => 'exam',
    ScheduleChangeType.other => 'other',
  };

  String? _date(DateTime? value) => value == null
      ? null
      : '${value.year.toString().padLeft(4, '0')}-'
            '${value.month.toString().padLeft(2, '0')}-'
            '${value.day.toString().padLeft(2, '0')}';
}
