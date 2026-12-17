import 'dart:async';

import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter_application_1/features/documents/presentation/widgets/document_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

const _libraryGold = Color(0xFFDFA841);
const _libraryNavy = Color(0xFF1F2A44);

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  int _selectedCategory = 0;
  int _selectedSubject = 0;
  int _selectedLibraryFilter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final repository = ref.read(documentRepositoryProvider);
      if (repository.documents.isEmpty && !repository.isLoading) {
        unawaited(repository.hydrateFromSupabase().catchError((_) {}));
      }
    });
  }

  DocumentCategory get _category =>
      _selectedCategory == 0 ? DocumentCategory.course : DocumentCategory.exam;

  List<String> _subjects(List<StudyDocument> documents) {
    final names =
        documents
            .where((document) => document.category == _category)
            .map((document) => document.subject)
            .toSet()
            .toList()
          ..sort();
    return ['Tất cả môn học', ...names];
  }

  List<StudyDocument> _filteredDocuments(List<StudyDocument> documents) {
    final subjects = _subjects(documents);
    final selectedSubject = _selectedSubject == 0
        ? null
        : subjects[_selectedSubject];
    return documents
        .where((document) {
          if (document.category != _category) return false;
          if (selectedSubject != null && document.subject != selectedSubject) {
            return false;
          }
          if (_query.isNotEmpty &&
              !document.title.toLowerCase().contains(_query.toLowerCase())) {
            return false;
          }
          if (_selectedLibraryFilter == 1 && !document.isSaved) return false;
          if (_selectedLibraryFilter == 2 && !document.isDownloaded) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  void _openDocument(StudyDocument document) {
    Navigator.of(context).pushNamed<void>(
      '/documents/viewer/${Uri.encodeComponent(document.id)}',
      arguments: document.id,
    );
  }

  void _selectLibraryFilter(int index) {
    setState(() {
      _selectedLibraryFilter = _selectedLibraryFilter == index ? 0 : index;
      _selectedSubject = 0;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(documentRepositoryProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 6, 13, 12),
            child: AnimatedBuilder(
              animation: repository,
              builder: (context, _) {
                final documents = <StudyDocument>{
                  ...repository.savedOrDownloaded,
                  ...repository.continueReadingDocuments,
                }.toList(growable: false);
                final subjects = _subjects(documents);
                final filteredDocuments = _filteredDocuments(documents);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LibraryHeader(
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Thư mục:', style: TextStyle(fontSize: 10, color: Color(0xFF786149))),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _LibraryFilterChip(
                                  key: const Key('library_filter_all'),
                                  label: 'Tất cả',
                                  selected: _selectedLibraryFilter == 0,
                                  onTap: () => setState(() => _selectedLibraryFilter = 0),
                                ),
                                const SizedBox(width: 6),
                                _LibraryFilterChip(
                                  key: const Key('library_filter_favorites'),
                                  label: 'Yêu thích',
                                  selected: _selectedLibraryFilter == 1,
                                  onTap: () => _selectLibraryFilter(1),
                                ),
                                const SizedBox(width: 6),
                                _LibraryFilterChip(
                                  key: const Key('library_filter_downloads'),
                                  label: 'Đã tải',
                                  selected: _selectedLibraryFilter == 2,
                                  onTap: () => _selectLibraryFilter(2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    DocSearchBar(
                      key: const Key('library_search'),
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value.trim()),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _CategoryButton(
                            key: const Key('library_category_course'),
                            label: 'Tài liệu môn học',
                            selected: _selectedCategory == 0,
                            onTap: () => setState(() {
                              _selectedCategory = 0;
                              _selectedSubject = 0;
                            }),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _CategoryButton(
                            key: const Key('library_category_exam'),
                            label: 'Tài liệu ôn thi & Đề',
                            selected: _selectedCategory == 1,
                            onTap: () => setState(() {
                              _selectedCategory = 1;
                              _selectedSubject = 0;
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: subjects.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 6),
                        itemBuilder: (context, index) => _SubjectButton(
                          key: Key('library_subject_$index'),
                          label: subjects[index],
                          selected: _selectedSubject == index,
                          onTap: () => setState(() => _selectedSubject = index),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (repository.loadError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                documents.isEmpty
                                    ? 'Chưa tải được tài liệu từ Supabase. Kiểm tra kết nối rồi thử lại.'
                                    : 'Danh sách đã tải nhưng chưa lấy đủ tiến độ/yêu thích. Hãy thử tải lại.',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                            TextButton(
                              onPressed: () => unawaited(
                                repository.hydrateFromSupabase().catchError(
                                  (_) {},
                                ),
                              ),
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: repository.isLoading && documents.isEmpty
                          ? const Center(child: CircularProgressIndicator())
                          : filteredDocuments.isEmpty
                          ? Center(
                              child: Text(
                                _emptyMessage(documents.isEmpty),
                                textAlign: TextAlign.center,
                                style: AuthTextStyles.caption,
                              ),
                            )
                          : ListView.separated(
                              key: const Key('library_browse_list'),
                              itemCount: filteredDocuments.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 9),
                              itemBuilder: (context, index) {
                                final document = filteredDocuments[index];
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _LibraryDocumentCard(
                                      document: document,
                                      onOpen: () => _openDocument(document),
                                      onDownload: () => _openDocument(document),
                                      onToggleSaved: () =>
                                          repository.toggleSaved(document.id),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _emptyMessage(bool noDocumentsInLibrary) {
    if (_selectedLibraryFilter == 1) {
      return 'Chưa có tài liệu yêu thích. Hãy bấm biểu tượng đánh dấu trên tài liệu.';
    }
    if (_selectedLibraryFilter == 2) {
      return 'Bạn chưa tải tài liệu nào về thiết bị.';
    }
    return noDocumentsInLibrary
        ? 'Chưa có tài liệu trong thư viện'
        : 'Không tìm thấy tài liệu phù hợp';
  }
}

class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: onBack,
              tooltip: 'Quay lại tài liệu',
              padding: EdgeInsets.zero,
              icon: SvgPicture.asset(
                'assets/images/documents/viewer_back.svg',
                width: 22,
                height: 22,
              ),
            ),
          ),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Thư viện đã lưu',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AuthColors.navy,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Kho giáo trình & đề thi V-Study',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 9,
                  color: AuthColors.grayBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LibraryDocumentCard extends StatelessWidget {
  const _LibraryDocumentCard({required this.document, required this.onOpen, required this.onDownload, required this.onToggleSaved});
  final StudyDocument document;
  final VoidCallback onOpen;
  final VoidCallback onDownload;
  final VoidCallback onToggleSaved;

  @override
  Widget build(BuildContext context) {
    final percent = (document.progress * 100).round();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: document.isAvailable ? onOpen : null,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 112,
          child: Column(children: [
            Expanded(child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 11, 10, 8),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(document.thumbnail, width: 92, height: 62, fit: BoxFit.cover),
                ),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(document.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w700, color: _libraryNavy)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Expanded(child: Text('${document.pages} trang • ${document.size}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 8, color: AuthColors.grayBlue))),
                    if (document.progress > 0) Text('Đang đọc dở tr.$percent', style: const TextStyle(fontSize: 8, color: Color(0xFFD97706), fontWeight: FontWeight.w600)),
                  ]),
                ])),
                IconButton(onPressed: onToggleSaved, tooltip: document.isSaved ? 'Bỏ yêu thích' : 'Thêm yêu thích', icon: Icon(document.isSaved ? Icons.bookmark : Icons.bookmark_border, size: 18, color: _libraryGold)),
              ]),
            )),
            Container(height: 1, color: const Color(0xFFF3DFC1)),
            SizedBox(height: 30, child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Expanded(child: LinearProgressIndicator(value: document.progress, minHeight: 5, borderRadius: BorderRadius.circular(8), color: _libraryGold, backgroundColor: const Color(0xFFB8B8B8))),
                const SizedBox(width: 5),
                Text('$percent%', style: const TextStyle(fontSize: 8, color: Color(0xFF94A3B8))),
                const Spacer(),
                SizedBox(height: 24, child: FilledButton(onPressed: document.isAvailable ? onDownload : null, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF5A623), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 13), minimumSize: Size.zero), child: Text(document.progress > 0 ? 'Đọc tiếp' : 'Xem ngay', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700)))),
              ]),
            )),
          ]),
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : const Color(0xB3FFFFFF),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 36,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 9,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? _libraryNavy : const Color(0xFF64748B),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectButton extends StatelessWidget {
  const _SubjectButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _libraryGold : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(fontSize: 10, color: _libraryNavy),
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryFilterChip extends StatelessWidget {
  const _LibraryFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _libraryGold : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: _libraryNavy,
            ),
          ),
        ),
      ),
    );
  }
}
