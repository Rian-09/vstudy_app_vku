import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/schedule_mail.dart';
import '../../domain/repositories/gmail_repository.dart';
import '../datasources/google_gmail_data_source.dart';

class GoogleGmailRepositoryImpl implements GmailRepository {
  const GoogleGmailRepositoryImpl(this._source);
  final GoogleGmailDataSource _source;

  @override
  Future<String> connect() => _source.connect();

  @override
  Future<bool> restoreConnection() => _source.restoreConnection();

  @override
  Future<void> disconnect() => _source.disconnect();

  @override
  Future<List<ScheduleMail>> fetchRelevantMails(DateTime since) =>
      _source.fetch(since);
}

class SharedPreferencesProcessedMailRepository
    implements ProcessedMailRepository {
  const SharedPreferencesProcessedMailRepository();

  String _key(String userId) => 'processed_gmail_message_ids_$userId';

  @override
  Future<bool> contains(String userId, String messageId) async =>
      (await SharedPreferences.getInstance())
          .getStringList(_key(userId))
          ?.contains(messageId) ??
      false;

  @override
  Future<void> add(String userId, String messageId) async {
    final preferences = await SharedPreferences.getInstance();
    final ids = preferences.getStringList(_key(userId)) ?? <String>[];
    if (ids.contains(messageId)) return;
    ids.add(messageId);
    await preferences.setStringList(_key(userId), ids);
  }
}

class SupabaseScheduleMailExtractionRepository
    implements ScheduleMailExtractionRepository {
  const SupabaseScheduleMailExtractionRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Map<String, Object?>>> extract({
    required ScheduleMail mail,
    required DateTime today,
    required List<String> subjects,
  }) async {
    final response = await _client.functions.invoke(
      'extract-schedule-change',
      body: {
        'subject': mail.subject,
        'sender': mail.sender,
        'sent_at': mail.sentAt.toIso8601String(),
        'content': mail.plainText,
        'today':
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
        'subjects': subjects,
      },
    );
    final data = response.data;
    if (data is! Map || data['changes'] is! List) {
      throw StateError('Không nhận được kết quả phân tích email hợp lệ.');
    }
    return (data['changes'] as List)
        .whereType<Map>()
        .map((item) => Map<String, Object?>.from(item))
        .toList(growable: false);
  }
}
