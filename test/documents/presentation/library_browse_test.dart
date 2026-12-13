import 'package:material_ui/material_ui.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter_application_1/features/documents/presentation/screens/library_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/document_library_fixtures.dart';

void main() {
  late DocumentRepository repository;

  Finder listTitle(String title) => find.descendant(
    of: find.byKey(const Key('library_browse_list')),
    matching: find.text(title),
  );

  Future<void> pumpLibrary(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [documentRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    repository = DocumentRepository.forTesting(
      initialDocuments: [
        catalogDocument(id: 'course-1', title: 'Môn học A', isSaved: true),
        catalogDocument(
          id: 'course-2',
          title: 'Môn học B',
          subject: 'Lập trình',
          isDownloaded: true,
        ),
        catalogDocument(
          id: 'exam-1',
          title: 'Đề thi A',
          category: DocumentCategory.exam,
          subject: 'Lập trình',
        ),
      ],
    );
  });

  tearDown(() => repository.dispose());

  testWidgets(
    'shows all documents in one list with independent state filters',
    (tester) async {
      await pumpLibrary(tester);

      expect(listTitle('Môn học A'), findsOneWidget);
      expect(listTitle('Môn học B'), findsOneWidget);
      expect(listTitle('Đề thi A'), findsNothing);

      await tester.tap(find.byKey(const Key('library_category_exam')));
      await tester.pumpAndSettle();
      expect(listTitle('Đề thi A'), findsOneWidget);
      await tester.tap(find.byKey(const Key('library_category_course')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('library_filter_favorites')));
      await tester.pumpAndSettle();
      expect(listTitle('Môn học A'), findsOneWidget);
      expect(listTitle('Môn học B'), findsNothing);
      expect(listTitle('Đề thi A'), findsNothing);

      await tester.tap(find.byKey(const Key('library_filter_downloads')));
      await tester.pumpAndSettle();
      expect(listTitle('Môn học A'), findsNothing);
      expect(listTitle('Môn học B'), findsNothing);

      await tester.tap(find.byKey(const Key('library_filter_favorites')));
      await tester.pumpAndSettle();
      expect(listTitle('Môn học B'), findsOneWidget);
    },
  );

  testWidgets('search, category tabs, and subject chips filter the same list', (
    tester,
  ) async {
    await pumpLibrary(tester);

    await tester.enterText(
      find.byKey(const Key('library_search')),
      'Môn học A',
    );
    await tester.pumpAndSettle();
    expect(listTitle('Môn học A'), findsOneWidget);
    expect(listTitle('Môn học B'), findsNothing);

    await tester.enterText(find.byKey(const Key('library_search')), '');
    await tester.tap(find.byKey(const Key('library_category_exam')));
    await tester.pumpAndSettle();
    expect(listTitle('Đề thi A'), findsOneWidget);
    expect(listTitle('Môn học A'), findsNothing);

    await tester.tap(find.byKey(const Key('library_category_course')));
    await tester.tap(find.byKey(const Key('library_subject_1')));
    await tester.pumpAndSettle();
    expect(listTitle('Môn học B'), findsOneWidget);
    expect(listTitle('Môn học A'), findsNothing);
  });

  testWidgets('shows an explicit empty state', (tester) async {
    repository = DocumentRepository.forTesting(initialDocuments: const []);
    await pumpLibrary(tester);
    expect(find.text('Chưa có tài liệu trong thư viện'), findsOneWidget);
  });

  testWidgets('shows an explicit load-error state', (tester) async {
    repository = DocumentRepository.forTesting(initialDocuments: const []);
    repository.loadError = 'network unavailable';
    await pumpLibrary(tester);
    expect(find.textContaining('Chưa tải được tài liệu'), findsOneWidget);
  });

  testWidgets(
    'shows unavailable and pending states without opening tombstones',
    (tester) async {
      repository = DocumentRepository.forTesting(
        initialDocuments: [
          catalogDocument(
            id: 'unavailable',
            title: 'Tài liệu đã xóa',
          ).copyWith(isAvailable: false),
          catalogDocument(
            id: 'pending',
            title: 'Đang chờ lưu',
          ).copyWith(syncStatus: DocumentSyncStatus.pending),
        ],
      );
      await pumpLibrary(tester);

      expect(find.text('Không còn khả dụng'), findsOneWidget);
      expect(find.text('Đang chờ đồng bộ'), findsOneWidget);
      await tester.tap(listTitle('Tài liệu đã xóa'));
      await tester.pumpAndSettle();
      expect(find.text('Tài liệu không còn khả dụng.'), findsNothing);
    },
  );
}
