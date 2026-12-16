import 'package:material_ui/material_ui.dart';

import '../../data/datasources/quiz_service.dart';
import '../../data/models/quiz_models.dart';

String _formatAttemptDate(DateTime? date) {
  if (date == null) return 'Chưa rõ thời gian';
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} · $hour:$minute';
}

String _historyStatusLabel(UserQuizReviewStatus status) => switch (status) {
  UserQuizReviewStatus.private => 'Riêng tư',
  UserQuizReviewStatus.pending => 'Đang chờ duyệt',
  UserQuizReviewStatus.approved => 'Đã duyệt',
  UserQuizReviewStatus.rejected => 'Cần chỉnh sửa',
};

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
      backgroundColor: const Color(0xFFF7F7F5),
      appBar: AppBar(
        title: const Text('Lịch sử đề ôn'),
        backgroundColor: const Color(0xFFFFC914),
        foregroundColor: const Color(0xFF1F2A44),
        bottom: const TabBar(
          indicatorColor: Color(0xFF1F2A44),
          labelColor: Color(0xFF1F2A44),
          unselectedLabelColor: Color(0xFF66738D),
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
                            (quiz) => Card(
                              margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.quiz_outlined),
                                ),
                                title: Text(
                                  quiz.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${_historyStatusLabel(quiz.reviewStatus)} · ${quiz.sourceType == 'uploaded' ? 'Từ thiết bị' : 'Tài liệu đã lưu'}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
                          .map((attempt) => _attemptCard(attempt))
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

  Widget _attemptCard(UserQuizAttemptRecord attempt) {
    final percent = attempt.score.round().clamp(0, 100);
    final scoreColor = percent >= 50
        ? const Color(0xFF3977D5)
        : const Color(0xFFE34F58);
    return Card(
      margin: const EdgeInsets.fromLTRB(14, 5, 14, 5),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E6ED)),
      ),
      child: InkWell(
        onTap: () => _openAttempt(attempt),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: percent / 100,
                      strokeWidth: 4,
                      backgroundColor: const Color(0xFFE9ECF2),
                      color: scoreColor,
                    ),
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF31415E),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attempt.quizTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF263754),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${attempt.correctCount}/${attempt.totalQuestions} câu đúng · ${_formatAttemptDate(attempt.completedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF7D899F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '+${attempt.correctCount * 10}\nđiểm',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD99A08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
