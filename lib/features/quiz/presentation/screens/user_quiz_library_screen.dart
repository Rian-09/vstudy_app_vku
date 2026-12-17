import 'package:material_ui/material_ui.dart';

import '../../data/datasources/quiz_service.dart';
import '../../data/models/quiz_models.dart';

enum _LibraryFilter { all, private, pending, approved }

String _reviewStatusLabel(UserQuizReviewStatus status) => switch (status) {
  UserQuizReviewStatus.private => 'Riêng tư',
  UserQuizReviewStatus.pending => 'Đang chờ duyệt',
  UserQuizReviewStatus.approved => 'Đã duyệt',
  UserQuizReviewStatus.rejected => 'Cần chỉnh sửa',
};

class UserQuizLibraryScreen extends StatefulWidget {
  const UserQuizLibraryScreen({
    super.key,
    this.loadRecords,
    this.onOpenQuiz,
    this.playRouteName = '/play',
  });

  final Future<List<UserQuizRecord>> Function(int page)? loadRecords;
  final Future<void> Function(UserQuizRecord quiz)? onOpenQuiz;
  final String playRouteName;

  @override
  State<UserQuizLibraryScreen> createState() => _UserQuizLibraryScreenState();
}

class _UserQuizLibraryScreenState extends State<UserQuizLibraryScreen> {
  int _page = 0;
  _LibraryFilter _filter = _LibraryFilter.all;
  String _query = '';
  final Set<String> _openingQuizIds = {};
  late Future<List<UserQuizRecord>> _records;

  @override
  void initState() {
    super.initState();
    _records = _load();
  }

  Future<List<UserQuizRecord>> _load() =>
      widget.loadRecords?.call(_page) ??
      QuizService.instance.fetchOwnedQuizzes(page: _page);

  void _refresh() => setState(() => _records = _load());

  Future<void> _act(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) _refresh();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Thao tác thất bại: $error')));
      }
    }
  }

  Future<void> _openQuiz(UserQuizRecord quiz) async {
    if (_openingQuizIds.contains(quiz.id)) return;
    setState(() => _openingQuizIds.add(quiz.id));
    try {
      if (widget.onOpenQuiz != null) {
        await widget.onOpenQuiz!(quiz);
      } else {
        await QuizService.instance.loadOwnedQuizForPractice(quiz.id);
        if (!mounted) return;
        await Navigator.of(context).pushNamed<void>(
          widget.playRouteName,
          arguments: QuizPlayArguments(
            examId: quiz.id,
            isTimed: quiz.mode == QuizMode.exam,
          ),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không mở được đề ôn: $error')));
      }
    } finally {
      if (mounted) setState(() => _openingQuizIds.remove(quiz.id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Đề ôn của tôi'),
      backgroundColor: const Color(0xFFFFC914),
      foregroundColor: const Color(0xFF1F2A44),
      actions: [
        IconButton(
          tooltip: 'Lịch sử làm quiz',
          onPressed: () => Navigator.of(context).pushNamed<void>('/history'),
          icon: const Icon(Icons.history),
        ),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Container(
            color: const Color(0xFFFFC914),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên đề hoặc môn',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              scrollDirection: Axis.horizontal,
              children: [
                for (final entry in const [
                  (_LibraryFilter.all, 'Tất cả'),
                  (_LibraryFilter.private, 'Riêng tư'),
                  (_LibraryFilter.pending, 'Chờ duyệt'),
                  (_LibraryFilter.approved, 'Đã duyệt'),
                ]) ...[
                  if (entry != const (_LibraryFilter.all, 'Tất cả'))
                    const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _filter == entry.$1,
                    onSelected: (_) => setState(() => _filter = entry.$1),
                    selectedColor: const Color(0xFF1F2A44),
                    labelStyle: TextStyle(
                      color: _filter == entry.$1
                          ? Colors.white
                          : const Color(0xFF1F2A44),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<UserQuizRecord>>(
              future: _records,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Không tải được thư viện đề: ${snapshot.error}',
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final allItems = snapshot.data!;
                final items = allItems
                    .where((item) {
                      final matchesFilter =
                          _filter == _LibraryFilter.all ||
                          item.reviewStatus.name == _filter.name;
                      final matchesQuery =
                          _query.isEmpty ||
                          item.title.toLowerCase().contains(_query) ||
                          (item.subjectName?.toLowerCase().contains(_query) ??
                              false);
                      return matchesFilter && matchesQuery;
                    })
                    .toList(growable: false);
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      allItems.isEmpty && _page == 0
                          ? 'Bạn chưa tạo đề ôn nào.'
                          : 'Không tìm thấy đề phù hợp.',
                    ),
                  );
                }
                return Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                        itemCount: items.length,
                        itemBuilder: (context, index) =>
                            _quizCard(items[index]),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: _page > 0
                              ? () => setState(() {
                                  _page--;
                                  _records = _load();
                                })
                              : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text('Trang ${_page + 1}'),
                        IconButton(
                          onPressed: allItems.length == 20
                              ? () => setState(() {
                                  _page++;
                                  _records = _load();
                                })
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _quizCard(UserQuizRecord item) {
    final rejected = item.reviewStatus == UserQuizReviewStatus.rejected;
    final statusColor = switch (item.reviewStatus) {
      UserQuizReviewStatus.approved => const Color(0xFF4A9B67),
      UserQuizReviewStatus.rejected => const Color(0xFFCE5353),
      UserQuizReviewStatus.pending => const Color(0xFF5681C4),
      UserQuizReviewStatus.private => const Color(0xFF6C7891),
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: rejected ? const Color(0xFFFFC6C6) : const Color(0xFFE2E6ED),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _tag(_reviewStatusLabel(item.reviewStatus), statusColor),
                const SizedBox(width: 6),
                _tag(
                  item.mode == QuizMode.exam ? 'Thi' : 'Luyện tập',
                  const Color(0xFF5A7FC1),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (value) {
                    if (value == 'submit') {
                      _act(() => QuizService.instance.submitUserQuiz(item.id));
                    }
                    if (value == 'withdraw') {
                      _act(
                        () => QuizService.instance.withdrawUserQuiz(item.id),
                      );
                    }
                    if (value == 'delete') {
                      _act(() => QuizService.instance.deleteUserQuiz(item.id));
                    }
                  },
                  itemBuilder: (context) => [
                    if (item.reviewStatus == UserQuizReviewStatus.private ||
                        rejected)
                      const PopupMenuItem(
                        value: 'submit',
                        child: Text('Gửi duyệt'),
                      ),
                    if (item.reviewStatus == UserQuizReviewStatus.pending)
                      const PopupMenuItem(
                        value: 'withdraw',
                        child: Text('Rút đề'),
                      ),
                    if (item.reviewStatus == UserQuizReviewStatus.private ||
                        rejected)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Xóa đề'),
                      ),
                  ],
                ),
              ],
            ),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF263754),
              ),
            ),
            if (item.subjectName?.isNotEmpty == true)
              Text(
                item.subjectName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Color(0xFF4A75B5)),
              ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                _metadata(
                  Icons.format_list_numbered,
                  '${item.questionCount} câu',
                ),
                _metadata(Icons.access_time, '${item.durationMinutes} phút'),
                _metadata(
                  Icons.description_outlined,
                  item.sourceDocumentTitle ??
                      (item.sourceType == 'uploaded'
                          ? 'Tải từ thiết bị'
                          : 'Tài liệu đã lưu'),
                ),
                _metadata(
                  Icons.event_outlined,
                  'Tạo ${_shortDate(item.createdAt)}${item.submittedAt == null ? '' : ' · Gửi ${_shortDate(item.submittedAt!)}'}${item.reviewedAt == null ? '' : ' · Duyệt ${_shortDate(item.reviewedAt!)}'}',
                ),
              ],
            ),
            if (item.rejectionNote?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE9E9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  'Lý do từ chối: ${item.rejectionNote}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB14D4D),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: FilledButton(
                onPressed: () => _openQuiz(item),
                style: FilledButton.styleFrom(
                  backgroundColor: rejected
                      ? Colors.white
                      : const Color(0xFF1F2A44),
                  foregroundColor: rejected
                      ? const Color(0xFF1F2A44)
                      : Colors.white,
                  side: rejected
                      ? const BorderSide(color: Color(0xFFD4D9E3))
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _openingQuizIds.contains(item.id)
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(rejected ? 'Làm thử' : '▷  Làm bài'),
              ),
            ),
            if (rejected) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                height: 36,
                child: FilledButton(
                  onPressed: () =>
                      _act(() => QuizService.instance.submitUserQuiz(item.id)),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC914),
                    foregroundColor: const Color(0xFF1F2A44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Gửi duyệt lại'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
    ),
  );

  Widget _metadata(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: const Color(0xFF8290AA)),
      const SizedBox(width: 3),
      Text(
        label,
        style: const TextStyle(fontSize: 10, color: Color(0xFF75829B)),
      ),
    ],
  );

  String _shortDate(DateTime value) => '${value.day}/${value.month}';
}
