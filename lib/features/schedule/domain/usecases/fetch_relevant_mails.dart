import '../entities/schedule_change.dart';
import '../entities/schedule_mail.dart';
import '../repositories/gmail_repository.dart';
import '../repositories/schedule_change_repository.dart';

class FetchRelevantMails {
  const FetchRelevantMails({
    required this._gmail,
    required this._processed,
    required this._extractor,
    this._changes,
  });

  final GmailRepository _gmail;
  final ProcessedMailRepository _processed;
  final ScheduleMailExtractionRepository _extractor;
  final ScheduleChangeRepository? _changes;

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
          !_isTrustedVkuSender(mail.sender) ||
          await _processed.contains(userId, mail.messageId)) {
        continue;
      }
      final extracted = await _extractor.extract(
        mail: mail,
        today: today,
        subjects: subjects,
      );
      // Each Gmail message is stored once; retain its most confident result.
      final accepted = [...extracted]
        ..sort(
          (a, b) => ((b['confidence'] as num?)?.toDouble() ?? 0).compareTo(
            (a['confidence'] as num?)?.toDouble() ?? 0,
          ),
        );
      if (accepted.isNotEmpty) {
        changes.add({
          ...accepted.first,
          'gmail_message_id': mail.messageId,
          'sender': mail.sender,
        });
      }
      // Persist extracted fields only. The source email body is never stored.
      final repository = _changes;
      if (repository != null) {
        await repository.savePending(
          userId,
          accepted
              .take(1)
              .map((change) => _toScheduleChange(mail.messageId, change))
              .toList(growable: false),
        );
      }
      await _processed.add(userId, mail.messageId);
    }
    return List.unmodifiable(changes);
  }

  ScheduleChange _toScheduleChange(
    String messageId,
    Map<String, Object?> value,
  ) => ScheduleChange(
    id: messageId,
    gmailMessageId: messageId,
    type: scheduleChangeTypeFromString(value['type'] as String? ?? 'other'),
    subject: value['subject'] as String? ?? '',
    originalDate: scheduleChangeDate(value['original_date']),
    newDate: scheduleChangeDate(value['new_date']),
    slot: value['slot'] as String? ?? '',
    room: value['room'] as String? ?? '',
    reason: value['reason'] as String? ?? '',
    confidence: (value['confidence'] as num?)?.toDouble() ?? 0,
    status: ScheduleChangeStatus.pending,
  );

  bool _isTrustedVkuSender(String sender) {
    final match = RegExp(
      r'<([^<>\s]+@[^<>\s]+)>|([A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,})',
      caseSensitive: false,
    ).firstMatch(sender);
    final email = (match?.group(1) ?? match?.group(2) ?? '').toLowerCase();
    return email.endsWith('@vku.udn.vn');
  }
}
