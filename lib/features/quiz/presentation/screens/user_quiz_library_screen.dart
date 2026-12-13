import 'package:flutter/material.dart';

import '../../data/datasources/quiz_service.dart';
import '../../data/models/quiz_models.dart';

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
      actions: [
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: FutureBuilder<List<UserQuizRecord>>(
      future: _records,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Không tải được thư viện đề: ${snapshot.error}'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty && _page == 0) {
          return const Center(child: Text('Bạn chưa lưu đề ôn nào.'));
        }
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: ListTile(
                      title: Text(item.title),
                      onTap: () => _openQuiz(item),
                      subtitle: Text(
                        'Trạng thái: ${item.reviewStatus.name}'
                        '${item.rejectionNote == null ? '' : '\nGhi chú: ${item.rejectionNote}'}',
                      ),
                      isThreeLine: item.rejectionNote != null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_openingQuizIds.contains(item.id))
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.play_arrow),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'submit') {
                                _act(
                                  () => QuizService.instance.submitUserQuiz(
                                    item.id,
                                  ),
                                );
                              }
                              if (value == 'withdraw') {
                                _act(
                                  () => QuizService.instance.withdrawUserQuiz(
                                    item.id,
                                  ),
                                );
                              }
                              if (value == 'delete') {
                                _act(
                                  () => QuizService.instance.deleteUserQuiz(
                                    item.id,
                                  ),
                                );
                              }
                            },
                            itemBuilder: (context) => [
                              if (item.reviewStatus ==
                                      UserQuizReviewStatus.private ||
                                  item.reviewStatus ==
                                      UserQuizReviewStatus.rejected)
                                const PopupMenuItem(
                                  value: 'submit',
                                  child: Text('Gửi kiểm duyệt'),
                                ),
                              if (item.reviewStatus ==
                                  UserQuizReviewStatus.pending)
                                const PopupMenuItem(
                                  value: 'withdraw',
                                  child: Text('Rút đề'),
                                ),
                              if (item.reviewStatus ==
                                      UserQuizReviewStatus.private ||
                                  item.reviewStatus ==
                                      UserQuizReviewStatus.rejected)
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Xóa đề'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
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
                  onPressed: items.length == 20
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
  );
}
