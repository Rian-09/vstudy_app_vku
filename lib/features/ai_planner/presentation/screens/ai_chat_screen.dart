import 'dart:async';
import 'dart:convert';

import 'package:flutter_application_1/core/presentation/app_route_observer.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_remote_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/providers/ai_planner_providers.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/progress/data/datasources/study_activity_sync_service.dart';
import 'package:flutter_application_1/features/progress/data/models/active_interval_clock.dart';
import 'package:flutter_application_1/features/schedule/domain/services/intent_parser.dart';
import 'package:flutter_application_1/features/schedule/domain/services/answer_composer.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key, this.initialChatId});
  final String? initialChatId;
  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen>
    with WidgetsBindingObserver, RouteAware {
  final _controller = TextEditingController();
  final _remote = AiRemoteDataSource(Supabase.instance.client);
  final _scrollController = ScrollController();
  final List<AiChatMessage> _messages = [];
  String? _chatId;
  String? _documentId;
  String? _documentTitle;
  bool _typing = false;
  bool _hasUsedAi = false;
  final _activeIntervalClock = ActiveIntervalClock();
  Timer? _activeIntervalTimer;
  Future<void> _activityWriteQueue = Future<void>.value();
  ModalRoute<dynamic>? _subscribedRoute;
  String get _offlineHistoryKey =>
      'ai_planner.offline_chat.${Supabase.instance.client.auth.currentUser?.id ?? 'guest'}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _restoreOfflineHistory(),
    );
    if (widget.initialChatId case final chatId?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openChat(chatId));
    }
  }

  Future<void> _restoreOfflineHistory() async {
    if (widget.initialChatId != null) return;
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_offlineHistoryKey);
    if (!mounted || raw == null) return;
    try {
      final rows = (jsonDecode(raw) as List).cast<Map>();
      final cached = rows
          .map(
            (row) => AiChatMessage(
              text: row['text'] as String,
              fromUser: row['fromUser'] as bool,
              createdAt: DateTime.tryParse(row['createdAt'] as String? ?? ''),
            ),
          )
          .toList(growable: false);
      setState(
        () => _messages
          ..clear()
          ..addAll(cached),
      );
      _scrollToBottom(animate: false);
    } catch (_) {
      await preferences.remove(_offlineHistoryKey);
    }
  }

  Future<void> _saveOfflineHistory() async {
    final preferences = await SharedPreferences.getInstance();
    final recent = _messages.length > 40
        ? _messages.sublist(_messages.length - 40)
        : _messages;
    await preferences.setString(
      _offlineHistoryKey,
      jsonEncode(
        recent
            .map(
              (message) => {
                'text': message.text,
                'fromUser': message.fromUser,
                'createdAt': message.createdAt?.toIso8601String(),
              },
            )
            .toList(),
      ),
    );
  }

  Future<String?> _offlineAnswer(String question) async {
    final normalized = normalizeVietnamese(question);
    for (var index = _messages.length - 2; index >= 0; index--) {
      final asked = _messages[index];
      final answered = _messages[index + 1];
      if (asked.fromUser &&
          !answered.fromUser &&
          normalizeVietnamese(asked.text) == normalized) {
        return 'Mình tìm thấy câu trả lời đã lưu trên máy:\n${answered.text}';
      }
    }
    final intent = const IntentParser().parse(question);
    if (intent.type == VoiceQuestionType.unknown || intent.date == null) {
      return null;
    }
    final events = await ref.read(scheduleRepositoryProvider).getEvents();
    final answer = const AnswerComposer().compose(
      type: intent.type,
      date: intent.date!,
      events: events,
    );
    return '$answer\n\n(Mình trả lời từ lịch đã lưu trên máy.)';
  }

  Future<void> _openChat(String chatId) async {
    try {
      final messages = await _remote.getMessages(chatId);
      if (!mounted) return;
      setState(() {
        _chatId = chatId;
        _messages
          ..clear()
          ..addAll(messages);
      });
      _scrollToBottom(animate: false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không mở được cuộc trò chuyện: $error')),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      if (_subscribedRoute != null) appRouteObserver.unsubscribe(this);
      _subscribedRoute = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() => _closeActiveInterval();

  @override
  void didPopNext() => _startActiveInterval();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startActiveInterval();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _closeActiveInterval();
    }
  }

  void _startActiveInterval() {
    if (!_hasUsedAi ||
        _activeIntervalClock.isRunning ||
        _subscribedRoute?.isCurrent == false) {
      return;
    }
    _activeIntervalClock.start(
      DateTime.now(),
      clientEventId: StudyActivitySyncService.newClientEventId(),
    );
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkpointActiveInterval(),
    );
  }

  void _checkpointActiveInterval() {
    final interval = _activeIntervalClock.checkpoint(DateTime.now());
    if (interval != null) {
      unawaited(_recordActiveInterval(interval, startSync: false));
    }
  }

  void _closeActiveInterval() {
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = null;
    final interval = _activeIntervalClock.stop(DateTime.now());
    if (interval != null) unawaited(_recordActiveInterval(interval));
  }

  Future<void> _recordActiveInterval(
    ActiveTimeInterval interval, {
    bool startSync = true,
  }) {
    _activityWriteQueue = _activityWriteQueue.then((_) async {
      try {
        await StudyActivitySyncService.instance.recordStudyInterval(
          activityType: 'qa',
          startedAt: interval.startedAt,
          endedAt: interval.endedAt,
          clientEventId: interval.clientEventId,
          startSync: startSync,
        );
      } catch (error) {
        StudyActivitySyncService.instance.reportLocalError(error);
      }
    });
    return _activityWriteQueue;
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _closeActiveInterval();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _typing) return;
    _hasUsedAi = true;
    _startActiveInterval();
    _controller.clear();
    setState(() {
      _messages.add(
        AiChatMessage(
          text: text,
          fromUser: true,
          chatId: _chatId,
          ownerId: Supabase.instance.client.auth.currentUser?.id,
          sourceDocumentId: _documentId,
          createdAt: DateTime.now(),
        ),
      );
      _typing = true;
    });
    _scrollToBottom();
    if (!mounted) return;
    var streamedAnswer = '';
    var assistantMessageIndex = -1;
    final result = await ref.read(askAiUseCaseProvider)(
      text,
      chatId: _chatId,
      documentId: _documentId,
      onToken: (token) {
        if (!mounted) return;
        streamedAnswer += token;
        final message = AiChatMessage(
          text: streamedAnswer,
          fromUser: false,
          chatId: _chatId,
          ownerId: Supabase.instance.client.auth.currentUser?.id,
          sourceDocumentId: _documentId,
          createdAt: DateTime.now(),
        );
        setState(() {
          if (assistantMessageIndex < 0) {
            assistantMessageIndex = _messages.length;
            _messages.add(message);
          } else {
            _messages[assistantMessageIndex] = message;
          }
        });
        _scrollToBottom();
      },
    );
    if (!mounted) return;
    final requestFailed = result.match((_) => true, (_) => false);
    if (requestFailed) {
      final localAnswer = await _offlineAnswer(text);
      if (!mounted) return;
      if (localAnswer != null) {
        setState(() {
          _messages.add(
            AiChatMessage(
              text: localAnswer,
              fromUser: false,
              sourceDocumentId: _documentId,
              createdAt: DateTime.now(),
            ),
          );
          _typing = false;
        });
        await _saveOfflineHistory();
        _scrollToBottom();
        return;
      }
    }
    result.match(
      (failure) => setState(() {
        if (assistantMessageIndex < 0) {
          _messages.add(
            AiChatMessage(
              text:
                  'AI trực tuyến hiện không khả dụng: ${failure.message}\n\nKhi offline, mình có thể trả lời câu hỏi về lịch/deadline đã lưu hoặc tìm câu trả lời đã lưu trong cuộc trò chuyện. Yêu cầu tạo nội dung mới cần có mạng.',
              fromUser: false,
            ),
          );
        } else {
          _messages.add(
            AiChatMessage(
              text:
                  'Kết nối AI bị gián đoạn: ${failure.message}\n\nYêu cầu tạo nội dung mới cần có mạng; câu trả lời đang hiển thị vẫn được lưu cục bộ.',
              fromUser: false,
            ),
          );
        }
        _typing = false;
      }),
      (answer) => setState(() {
        _chatId = answer.chatId;
        final message = AiChatMessage(
          text: answer.answer,
          fromUser: false,
          chatId: answer.chatId,
          ownerId: Supabase.instance.client.auth.currentUser?.id,
          sourceDocumentId: _documentId,
          createdAt: DateTime.now(),
        );
        if (assistantMessageIndex < 0) {
          _messages.add(message);
        } else {
          _messages[assistantMessageIndex] = message;
        }
        _typing = false;
      }),
    );
    await _saveOfflineHistory();
    _scrollToBottom();
  }

  Future<void> _chooseDocument() async {
    final favorites = DocumentRepository.instance.savedDocuments
        .where((document) => document.isAvailable)
        .toList(growable: false);
    if (favorites.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bạn chưa có tài liệu yêu thích để chọn.'),
        ),
      );
      return;
    }
    final selected = await showModalBottomSheet<StudyDocument>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Chọn tài liệu yêu thích')),
            for (final document in favorites)
              ListTile(
                title: Text(document.title),
                subtitle: Text(document.subject),
                onTap: () => Navigator.pop(context, document),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _documentId = selected.id;
        _documentTitle = selected.title;
        _chatId = null;
        _messages.clear();
      });
    }
  }

  Future<void> _showHistory() async {
    try {
      final chats = await _remote.getChats();
      if (!mounted) return;
      final selected = await showModalBottomSheet<AiChatConversation>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Lịch sử trò chuyện')),
              if (chats.isEmpty)
                const ListTile(title: Text('Chưa có lịch sử.')),
              for (final chat in chats)
                ListTile(
                  title: Text(chat.title),
                  subtitle: Text(chat.updatedAt.toLocal().toString()),
                  onTap: () => Navigator.pop(context, chat),
                ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      final messages = await _remote.getMessages(selected.id);
      if (!mounted) return;
      setState(() {
        _chatId = selected.id;
        _documentId = selected.documentId;
        _documentTitle = null;
        _messages
          ..clear()
          ..addAll(messages);
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không tải được lịch sử: $error')),
        );
      }
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final extent = _scrollController.position.maxScrollExtent;
        if (animate) {
          _scrollController.animateTo(
            extent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        } else {
          _scrollController.jumpTo(extent);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          const AiScreenHeader(
            title: 'Trợ lý AI',
            subtitle: 'Hỏi đáp tổng quát hoặc theo tài liệu yêu thích',
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _showHistory,
              icon: const Icon(Icons.history),
              label: const Text('Lịch sử'),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(20, 10, 20, 8),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Chọn tài liệu yêu thích',
                  onPressed: _chooseDocument,
                  icon: const Icon(Icons.menu_book, color: aiNavy),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _documentTitle ?? 'Không dùng tài liệu',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: aiNavy,
                        ),
                      ),
                      Text(
                        _documentId == null
                            ? 'Câu hỏi không có ngữ cảnh tài liệu'
                            : 'Nguồn được chọn cho câu hỏi',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          color: Color(0xFF8A93AA),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _chooseDocument,
                  child: const Text(
                    'Đổi',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFC3911B),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              children: [
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Hôm nay',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        color: Color(0xFF8A93AA),
                      ),
                    ),
                  ),
                ),
                for (final message in _messages) ChatBubble(message: message),
                if (_typing)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'AI đang trả lời...',
                        style: AuthTextStyles.caption,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 43,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              scrollDirection: Axis.horizontal,
              children: [
                SuggestionChip(
                  label: 'Cho ví dụ',
                  onTap: () => _send('Cho mình ví dụ với f(x) = x²'),
                ),
                const SizedBox(width: 7),
                SuggestionChip(
                  label: 'Tạo 5 câu hỏi',
                  onTap: () => _send('Tạo 5 câu hỏi về chương này'),
                ),
                const SizedBox(width: 7),
                SuggestionChip(label: 'Tóm tắt chương', onTap: _chooseDocument),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 6, 14, 18),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE7E3D8)),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _chooseDocument,
                    icon: const Icon(
                      Icons.add_circle_outline,
                      color: aiNavy,
                      size: 24,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onSubmitted: (_) => _send(),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: aiNavy,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Hỏi AI bất cứ điều gì...',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF8A93AA),
                        ),
                        border: InputBorder.none,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _typing ? null : _send,
                    icon: const Icon(
                      Icons.arrow_upward,
                      color: Colors.white,
                      size: 21,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFC9A227),
                      fixedSize: const Size(40, 40),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
