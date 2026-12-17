import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/google_gmail_data_source.dart';
import '../../data/datasources/schedule_change_notification_service.dart';
import '../../data/repositories/google_gmail_repository_impl.dart';
import '../../data/repositories/google_calendar_sync_service.dart';
import '../../data/repositories/shared_preferences_schedule_occurrence_override_repository.dart';
import '../../data/repositories/supabase_schedule_change_repository.dart';
import '../../domain/entities/schedule_change.dart';
import '../../domain/repositories/gmail_repository.dart';
import '../../domain/repositories/schedule_change_repository.dart';
import '../../domain/usecases/apply_schedule_change.dart';
import '../../domain/usecases/fetch_relevant_mails.dart';
import 'schedule_providers.dart';

final googleGmailDataSourceProvider = Provider(
  (ref) => GoogleGmailDataSource(),
);
final gmailRepositoryProvider = Provider<GmailRepository>(
  (ref) => GoogleGmailRepositoryImpl(ref.watch(googleGmailDataSourceProvider)),
);
final processedMailRepositoryProvider = Provider<ProcessedMailRepository>(
  (ref) => const SharedPreferencesProcessedMailRepository(),
);
final scheduleMailExtractionRepositoryProvider =
    Provider<ScheduleMailExtractionRepository>(
      (ref) =>
          SupabaseScheduleMailExtractionRepository(Supabase.instance.client),
    );
final scheduleChangeRepositoryProvider = Provider<ScheduleChangeRepository>(
  (ref) => SupabaseScheduleChangeRepository(Supabase.instance.client),
);
final scheduleOccurrenceOverrideRepositoryProvider =
    Provider<ScheduleOccurrenceOverrideRepository>((ref) {
      final userId = ref.watch(currentUserProvider)?.id ?? 'guest';
      return SharedPreferencesScheduleOccurrenceOverrideRepository(userId);
    });
final scheduleOccurrenceOverridesProvider = FutureProvider(
  (ref) => ref.watch(scheduleOccurrenceOverrideRepositoryProvider).getAll(),
);
final applyScheduleChangeUseCaseProvider = Provider(
  (ref) => ApplyScheduleChange(
    scheduleRepository: ref.watch(scheduleRepositoryProvider),
    overrideRepository: ref.watch(scheduleOccurrenceOverrideRepositoryProvider),
  ),
);
final pendingScheduleChangesProvider =
    FutureProvider.family<List<ScheduleChange>, String>(
      (ref, userId) =>
          ref.watch(scheduleChangeRepositoryProvider).getPending(userId),
    );
final pendingScheduleChangesCountProvider = Provider<int>((ref) {
  final userId = ref.watch(currentUserProvider)?.id;
  if (userId == null) return 0;
  return ref
          .watch(pendingScheduleChangesProvider(userId))
          .valueOrNull
          ?.length ??
      0;
});
final fetchRelevantMailsUseCaseProvider = Provider(
  (ref) => FetchRelevantMails(
    gmail: ref.watch(gmailRepositoryProvider),
    processed: ref.watch(processedMailRepositoryProvider),
    extractor: ref.watch(scheduleMailExtractionRepositoryProvider),
    changes: ref.watch(scheduleChangeRepositoryProvider),
  ),
);

final googleCalendarSyncServiceProvider = Provider(
  (ref) => GoogleCalendarSyncService(
    google: ref.watch(googleGmailDataSourceProvider),
    schedules: ref.watch(scheduleRepositoryProvider),
    overrides: ref.watch(scheduleOccurrenceOverrideRepositoryProvider),
    client: Supabase.instance.client,
  ),
);

/// Pushes accepted schedule edits to V-STUDY Calendar when consent already
/// exists. It deliberately never opens an authentication prompt in the background.
Future<bool> syncGoogleCalendarIfConnected(WidgetRef ref) async {
  final google = ref.read(googleGmailDataSourceProvider);
  if (!await google.restoreConnection()) return false;
  await ref.read(googleCalendarSyncServiceProvider).sync();
  return true;
}

Future<List<Map<String, Object?>>> scanScheduleMails(WidgetRef ref) async {
  final user = ref.read(currentUserProvider);
  if (user == null) throw StateError('Vui lòng đăng nhập để quét email.');
  final result = await ref.read(fetchRelevantMailsUseCaseProvider)(
    userId: user.id,
    today: DateTime.now(),
    subjects: user.subjects,
  );
  final messageIds = result
      .map((change) => change['gmail_message_id'])
      .whereType<String>()
      .toSet();
  final pending = await ref
      .read(scheduleChangeRepositoryProvider)
      .getPending(user.id);
  final notifications = <Map<String, Object?>>[];
  for (final change in pending.where(
    (item) => messageIds.contains(item.gmailMessageId),
  )) {
    final source = result.firstWhere(
      (item) => item['gmail_message_id'] == change.gmailMessageId,
    );
    try {
      if (change.confidence < 0.6 || change.type == ScheduleChangeType.other) {
        throw StateError('Không đủ dữ liệu chắc chắn để tự cập nhật lịch.');
      }
      await ref.read(applyScheduleChangeUseCaseProvider)(change);
      await ref
          .read(scheduleChangeRepositoryProvider)
          .setStatus(change.id, ScheduleChangeStatus.confirmed);
      notifications.add({...source, 'auto_applied': true});
    } catch (_) {
      notifications.add({...source, 'auto_applied': false});
    }
  }
  if (notifications.any((item) => item['auto_applied'] == true)) {
    ref.invalidate(scheduleOccurrenceOverridesProvider);
    ref.invalidate(scheduleControllerProvider);
    try {
      await syncGoogleCalendarIfConnected(ref);
    } catch (_) {
      // App schedule changes are already saved; retry calendar sync next time.
    }
  }
  await ScheduleChangeNotificationService.instance.showDetected(notifications);
  ref.invalidate(pendingScheduleChangesProvider(user.id));
  final preferences = await SharedPreferences.getInstance();
  await preferences.setInt(
    'schedule_mail_auto_scan_${user.id}',
    DateTime.now().millisecondsSinceEpoch,
  );
  return result;
}

bool _automaticMailScanRunning = false;

/// Runs only after an explicit Google connection and at most once every 15 minutes.
Future<void> maybeAutoScanScheduleMails(WidgetRef ref) async {
  if (_automaticMailScanRunning) return;
  final user = ref.read(currentUserProvider);
  if (user == null) return;
  final preferences = await SharedPreferences.getInstance();
  final scanKey = 'schedule_mail_auto_scan_${user.id}';
  final lastScan = preferences.getInt(scanKey) ?? 0;
  final now = DateTime.now();
  if (now.millisecondsSinceEpoch - lastScan <
      const Duration(minutes: 15).inMilliseconds) {
    return;
  }
  _automaticMailScanRunning = true;
  try {
    final restored = await ref
        .read(gmailRepositoryProvider)
        .restoreConnection();
    if (!restored) return;
    await scanScheduleMails(ref);
  } catch (_) {
    // Keep startup usable, but make a failed automatic sync visible so users
    // do not mistake a silent failure for a successful mail scan.
    await ScheduleChangeNotificationService.instance.showSyncProblem(
      'Mở mục Thay đổi lịch học để kiểm tra quyền Google, kết nối mạng và thử lại.',
    );
  } finally {
    _automaticMailScanRunning = false;
  }
}
