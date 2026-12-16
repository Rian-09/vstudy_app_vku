import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/datasources/google_gmail_data_source.dart';
import '../../data/repositories/google_gmail_repository_impl.dart';
import '../../domain/repositories/gmail_repository.dart';
import '../../domain/usecases/fetch_relevant_mails.dart';

final googleGmailDataSourceProvider = Provider((ref) => GoogleGmailDataSource());
final gmailRepositoryProvider = Provider<GmailRepository>(
  (ref) => GoogleGmailRepositoryImpl(ref.watch(googleGmailDataSourceProvider)),
);
final processedMailRepositoryProvider = Provider<ProcessedMailRepository>(
  (ref) => const SharedPreferencesProcessedMailRepository(),
);
final scheduleMailExtractionRepositoryProvider = Provider<ScheduleMailExtractionRepository>(
  (ref) => SupabaseScheduleMailExtractionRepository(Supabase.instance.client),
);
final fetchRelevantMailsUseCaseProvider = Provider((ref) => FetchRelevantMails(
  gmail: ref.watch(gmailRepositoryProvider),
  processed: ref.watch(processedMailRepositoryProvider),
  extractor: ref.watch(scheduleMailExtractionRepositoryProvider),
));
