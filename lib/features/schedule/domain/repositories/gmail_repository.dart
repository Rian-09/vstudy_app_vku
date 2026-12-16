import '../entities/schedule_mail.dart';

abstract interface class GmailRepository {
  Future<String> connect();
  Future<bool> restoreConnection();
  Future<void> disconnect();
  Future<List<ScheduleMail>> fetchRelevantMails(DateTime since);
}

abstract interface class ProcessedMailRepository {
  Future<bool> contains(String userId, String messageId);
  Future<void> add(String userId, String messageId);
}

abstract interface class ScheduleMailExtractionRepository {
  Future<List<Map<String, Object?>>> extract({
    required ScheduleMail mail,
    required DateTime today,
    required List<String> subjects,
  });
}
