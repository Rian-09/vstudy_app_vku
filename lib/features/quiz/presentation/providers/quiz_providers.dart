import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/database/database_provider.dart';
import '../../data/datasources/quiz_local_datasource.dart';
import '../../data/datasources/quiz_service.dart';
import '../../data/repositories/quiz_repository_impl.dart';
import '../../domain/repositories/quiz_repository.dart';
import '../../domain/usecases/load_published_quiz_bank_usecase.dart';
import '../../domain/usecases/quiz_usecases.dart';

final quizNetworkStatusProvider = StateProvider<bool?>((ref) => null);
final quizPendingAttemptsProvider = StateProvider<int>((ref) => 0);
final quizSyncErrorProvider = StateProvider<String?>((ref) => null);

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  const url = String.fromEnvironment('SUPABASE_URL');
  const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  final repository = QuizRepositoryImpl(
    QuizService.instance,
    QuizLocalDataSource(ref.watch(appDatabaseProvider)),
    url.isEmpty || anonKey.isEmpty ? null : Supabase.instance.client,
    Connectivity(),
    (isOnline) {
      ref.read(quizNetworkStatusProvider.notifier).state = isOnline;
    },
    (count) {
      ref.read(quizPendingAttemptsProvider.notifier).state = count;
    },
    (message) {
      ref.read(quizSyncErrorProvider.notifier).state = message;
    },
  );
  repository.start();
  ref.onDispose(repository.dispose);
  return repository;
});

final quizUseCasesProvider = Provider<QuizUseCases>(
  (ref) => QuizUseCases(ref.watch(quizRepositoryProvider)),
);

final loadPublishedQuizBankUseCaseProvider =
    Provider<LoadPublishedQuizBankUseCase>(
      (ref) => LoadPublishedQuizBankUseCase(ref.watch(quizRepositoryProvider)),
    );
