import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/database/app_database.dart';
import '../../data/datasources/document_local_datasource.dart';
import '../../data/datasources/document_remote_datasource.dart';
import '../../data/models/document.dart';
import '../../data/repositories/document_repository_impl.dart';
import '../../domain/repositories/document_repository.dart';
import '../../domain/usecases/download_document_usecase.dart';
import '../../domain/usecases/document_usecases.dart';
import '../../domain/usecases/get_offline_document_path_usecase.dart';

final documentRepositoryProvider = ChangeNotifierProvider<DocumentRepository>(
  (ref) => DocumentRepository.instance,
);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final documentRepositoryContractProvider = Provider<DocumentRepositoryContract>(
  (ref) {
    return DocumentRepositoryImpl(
      ref.watch(documentRepositoryProvider),
      DocumentRemoteDataSource.lazy(() => Supabase.instance.client),
      DocumentLocalDataSource(ref.watch(appDatabaseProvider)),
    );
  },
);

final documentUseCasesProvider = Provider<DocumentUseCases>((ref) {
  return DocumentUseCases(ref.watch(documentRepositoryContractProvider));
});

final downloadDocumentUseCaseProvider = Provider<DownloadDocumentUseCase>(
  (ref) =>
      DownloadDocumentUseCase(ref.watch(documentRepositoryContractProvider)),
);

final getOfflineDocumentPathUseCaseProvider =
    Provider<GetOfflineDocumentPathUseCase>(
      (ref) => GetOfflineDocumentPathUseCase(
        ref.watch(documentRepositoryContractProvider),
      ),
    );
