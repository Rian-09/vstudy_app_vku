import '../entities/schedule_mail.dart';
import '../repositories/gmail_repository.dart';

class FetchRelevantMails {
  const FetchRelevantMails({
    required this._gmail,
    required this._processed,
    required this._extractor,
  });

  final GmailRepository _gmail;
  final ProcessedMailRepository _processed;
  final ScheduleMailExtractionRepository _extractor;

  Future<List<Map<String, Object?>>> call({
    required String userId,
    required DateTime today,
    required List<String> subjects,
  }) async {
    final mails = await _gmail.fetchRelevantMails(
      today.subtract(const Duration(days: 14)),
    );
    final changes = <Map<String, Object?>>[];
    final seen = <String>{};
    for (final ScheduleMail mail in mails) {
      if (!seen.add(mail.messageId) ||
          await _processed.contains(userId, mail.messageId)) {
        continue;
      }
      final extracted = await _extractor.extract(
        mail: mail,
        today: today,
        subjects: subjects,
      );
      changes.addAll(extracted.map((change) => {
        ...change,
        'gmail_message_id': mail.messageId,
      }));
      await _processed.add(userId, mail.messageId);
    }
    return List.unmodifiable(changes);
  }
}
