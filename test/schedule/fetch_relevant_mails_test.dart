import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_mail.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/gmail_repository.dart';
import 'package:flutter_application_1/features/schedule/domain/usecases/fetch_relevant_mails.dart';

void main() {
  test('extracts each Gmail message id once and stores only completion ids', () async {
    final mail = ScheduleMail(
      messageId: 'gmail-1',
      subject: 'Thông báo nghỉ học',
      sender: 'dao_tao@vku.udn.vn',
      sentAt: DateTime(2026, 12, 15),
      plainText: 'Môn học nghỉ.',
    );
    final processed = _ProcessedMailRepository();
    var extractionCount = 0;
    final useCase = FetchRelevantMails(
      gmail: _GmailRepository([mail, mail]),
      processed: processed,
      extractor: _ExtractionRepository(() async {
        extractionCount++;
        return [{'type': 'cancel'}];
      }),
    );

    final first = await useCase(
      userId: 'user-1',
      today: DateTime(2026, 12, 16),
      subjects: const ['Mạng máy tính'],
    );
    final second = await useCase(
      userId: 'user-1',
      today: DateTime(2026, 12, 16),
      subjects: const ['Mạng máy tính'],
    );

    expect(first, [
      {
        'type': 'cancel',
        'gmail_message_id': 'gmail-1',
        'sender': 'dao_tao@vku.udn.vn',
      },
    ]);
    expect(second, isEmpty);
    expect(extractionCount, 1);
  });

  test('ignores mail from outside the VKU sender domain', () async {
    var extractionCount = 0;
    final useCase = FetchRelevantMails(
      gmail: _GmailRepository([
        ScheduleMail(
          messageId: 'external-1',
          subject: 'Thông báo nghỉ học',
          sender: 'Người lạ <someone@example.com>',
          sentAt: DateTime(2026, 12, 15),
          plainText: 'Môn học nghỉ.',
        ),
      ]),
      processed: _ProcessedMailRepository(),
      extractor: _ExtractionRepository(() async {
        extractionCount++;
        return [{'type': 'cancel'}];
      }),
    );
    final result = await useCase(
      userId: 'user-1',
      today: DateTime(2026, 12, 16),
      subjects: const ['Mạng máy tính'],
    );

    expect(result, isEmpty);
    expect(extractionCount, 0);
  });
}

class _GmailRepository implements GmailRepository {
  _GmailRepository(this.mails);
  final List<ScheduleMail> mails;
  @override
  Future<String> connect() async => 'student@vku.udn.vn';
  @override
  Future<bool> restoreConnection() async => false;
  @override
  Future<void> disconnect() async {}
  @override
  Future<List<ScheduleMail>> fetchRelevantMails(DateTime since) async => mails;
}

class _ProcessedMailRepository implements ProcessedMailRepository {
  final ids = <String, Set<String>>{};
  @override
  Future<void> add(String userId, String messageId) async =>
      ids.putIfAbsent(userId, () => <String>{}).add(messageId);
  @override
  Future<bool> contains(String userId, String messageId) async =>
      ids[userId]?.contains(messageId) ?? false;
}

class _ExtractionRepository implements ScheduleMailExtractionRepository {
  _ExtractionRepository(this.result);
  final Future<List<Map<String, Object?>>> Function() result;
  @override
  Future<List<Map<String, Object?>>> extract({
    required ScheduleMail mail,
    required DateTime today,
    required List<String> subjects,
  }) => result();
}
