import 'package:flutter/material.dart';

import '../../data/datasources/quiz_service.dart';
import '../../data/models/quiz_models.dart';

class UserQuizHistoryScreen extends StatefulWidget {
  const UserQuizHistoryScreen({
    super.key,
    this.loadCreated,
    this.loadAttempts,
    this.openAttempt,
  });

  final Future<List<UserQuizRecord>> Function(int page)? loadCreated;
  final Future<List<UserQuizAttemptRecord>> Function(int page)? loadAttempts;
  final Future<void> Function(UserQuizAttemptRecord attempt)? openAttempt;

  @override
  State<UserQuizHistoryScreen> createState() => _UserQuizHistoryScreenState();
}

class _UserQuizHistoryScreenState extends State<UserQuizHistoryScreen> {
  int _page = 0;
  late Future<List<UserQuizRecord>> _created;
  late Future<List<UserQuizAttemptRecord>> _attempts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _created =
        widget.loadCreated?.call(_page) ??
        QuizService.instance.fetchOwnedQuizzes(page: _page);
    _attempts =
        widget.loadAttempts?.call(_page) ??
        QuizService.instance.fetchOwnedAttempts(page: _page);
  }

  Future<void> _openAttempt(UserQuizAttemptRecord attempt) async {
    try {
      if (widget.openAttempt != null) {
        await widget.openAttempt!(attempt);
      } else {
        final result = await QuizService.instance.fetchOwnedAttemptResult(
          attempt.id,
        );
        if (!mounted) return;
        await Navigator.of(context)
            .pushNamed<void>('/quiz/result', arguments: result);
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không mở được kết quả: $error')),
        );
      }
    }
  }

  Widget _pageControls(bool canNext) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        onPressed: _page > 0
            ? () => setState(() {
                _page--;
                _load();
              })
            : null,
        icon: const Icon(Icons.chevron_left),
      ),
      Text('Trang ${_page + 1}'),
      IconButton(
        onPressed: canNext
            ? () => setState(() {
                _page++;
                _load();
              })
            : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử đề ôn'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Đề đã tạo'),
            Tab(text: 'Lượt đã làm'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          FutureBuilder<List<UserQuizRecord>>(
            future: _created,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Không tải được đề đã tạo: ${snapshot.error}'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snapshot.data!;
              if (rows.isEmpty && _page == 0) {
                return const Center(child: Text('Bạn chưa tạo đề ôn nào.'));
              }
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      children: rows
                          .map(
                            (quiz) => ListTile(
                              leading: const Icon(Icons.quiz_outlined),
                              title: Text(quiz.title),
                              subtitle: Text(
                                'Trạng thái: ${quiz.reviewStatus.name} · ${quiz.sourceType == 'uploaded' ? 'Từ thiết bị' : 'Tài liệu yêu thích'}',
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  _pageControls(rows.length == 20),
                ],
              );
            },
          ),
          FutureBuilder<List<UserQuizAttemptRecord>>(
            future: _attempts,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Không tải được lượt làm: ${snapshot.error}'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snapshot.data!;
              if (rows.isEmpty && _page == 0) {
                return const Center(
                  child: Text('Bạn chưa hoàn thành lượt làm nào.'),
                );
              }
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      children: rows
                          .map(
                            (attempt) => ListTile(
                              leading: const Icon(Icons.history),
                              title: Text(attempt.quizTitle),
                              subtitle: Text(
                                'Điểm ${attempt.score.toStringAsFixed(1)} · ${attempt.correctCount} câu đúng · ${attempt.completedAt?.toLocal() ?? 'Chưa rõ thời gian'}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _openAttempt(attempt),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  _pageControls(rows.length == 20),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
