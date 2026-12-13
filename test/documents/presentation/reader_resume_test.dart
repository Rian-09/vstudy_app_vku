import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/domain/repositories/document_repository.dart';
import 'package:flutter_application_1/features/documents/domain/usecases/document_usecases.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter_application_1/features/documents/presentation/screens/document_viewer_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reopens a document at its saved reading progress page', (
    tester,
  ) async {
    final repository = _ReaderRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          documentUseCasesProvider.overrideWithValue(
            DocumentUseCases(repository),
          ),
        ],
        child: MaterialApp(
          home: DocumentViewerScreen(
            documentId: 'doc-1',
            loadSavedPage: (_) async => 4,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Trang 04 / 10'), findsOneWidget);
  });
}

class _ReaderRepository implements DocumentRepositoryContract {
  final document = const StudyDocument(
    id: 'doc-1',
    title: 'Tài liệu kiểm thử',
    subject: 'Toán',
    author: 'V-Study',
    type: 'PDF',
    size: '1MB',
    pages: 10,
    thumbnail: '',
    isDownloaded: false,
    isSaved: false,
    progress: .3,
    category: DocumentCategory.course,
    downloads: 0,
    updatedAt: '',
  );

  @override
  List<StudyDocument> get documents => [document];
  @override
  List<StudyDocument> get savedOrDownloaded => [document];
  @override
  StudyDocument? findById(String id) => id == document.id ? document : null;
  @override
  Future<StudyDocument?> getById(String id) async => findById(id);
  @override
  Future<Uint8List?> getDocumentBytes(String id) async => null;

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
