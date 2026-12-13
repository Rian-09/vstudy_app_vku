import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/ai_answer.dart';
import 'ai_stream_parser.dart';
import '../models/ai_models.dart';

class AiRemoteDataSource {
  AiRemoteDataSource(this._client);

  final SupabaseClient _client;

  Future<List<AiSummaryData>> getSummaryHistory() async {
    final response = await _client
        .from('ai_summaries')
        .select(
          'id,user_id,document_id,source_type,source_name,content,created_at',
        )
        .order('created_at', ascending: false)
        .limit(30);
    return (response as List)
        .whereType<Map<String, dynamic>>()
        .map(_summaryFromRow)
        .toList(growable: false);
  }

  AiSummaryData _summaryFromRow(Map<String, dynamic> row) {
    final raw = row['content'] as String? ?? '';
    var brief = raw;
    String? detailed;
    AiMindMapNode? mindMap;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        brief = decoded['brief'] as String? ?? '';
        detailed = decoded['detailed'] as String?;
        final map = decoded['mind_map'];
        if (map is Map) {
          mindMap = AiMindMapNode.fromJson(Map<String, dynamic>.from(map));
        }
      }
    } on Object {
      // Older history rows store plain text.
    }
    return AiSummaryData(
      title: row['source_name'] as String? ?? 'Tài liệu',
      content: brief,
      detailedContent: detailed,
      mindMap: mindMap,
      summaryId: row['id'] as String?,
      documentId: row['document_id'] as String?,
      ownerId: row['user_id'] as String?,
      sourceType: row['source_type'] as String?,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
    );
  }

  Future<AiSummaryData> summarize({
    required String title,
    String? documentId,
    String? fileName,
    String? contentType,
    Uint8List? bytes,
    String? extractedText,
  }) async {
    if (bytes != null && bytes.length > 15 * 1024 * 1024) {
      throw const FormatException('Tệp vượt quá giới hạn 15 MB.');
    }
    final response = await _client.functions.invoke(
      'ai-gateway',
      body: {
        'action': 'summarize',
        'document_id': ?documentId,
        if (documentId == null &&
            fileName != null &&
            (bytes != null || extractedText != null))
          'uploaded_file': {
            'name': fileName,
            'content_type': contentType ?? 'application/octet-stream',
            if (bytes != null) 'base64': base64Encode(bytes),
            'extracted_text': ?extractedText,
          },
      },
    );
    final data = response.data;
    final summary = data is Map ? data['summary'] : null;
    if (summary is! Map || summary['content'] is! String) {
      throw const FormatException('Phản hồi tóm tắt không đúng định dạng.');
    }
    final parsed = _summaryFromRow(Map<String, dynamic>.from(summary));
    if (parsed.content.trim().isEmpty ||
        parsed.detailedContent?.trim().isNotEmpty != true ||
        parsed.mindMap == null) {
      throw const FormatException(
        'AI chưa tạo đủ tóm tắt và sơ đồ tư duy. Vui lòng thử lại.',
      );
    }
    return parsed;
  }

  Future<List<AiChatConversation>> getChats() async {
    final rows = await _client
        .from('ai_chats')
        .select('id,user_id,document_id,title,created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map((row) {
          return AiChatConversation(
            id: row['id'] as String,
            ownerId: row['user_id'] as String,
            documentId: row['document_id'] as String?,
            title: row['title'] as String? ?? 'Cuộc trò chuyện mới',
            createdAt: DateTime.parse(row['created_at'] as String),
            updatedAt: DateTime.parse(row['created_at'] as String),
          );
        })
        .toList(growable: false);
  }

  Future<AiStudyRoadmap> generateRoadmap(
    String goal, {
    DateTime? examDate,
    String? examTime,
  }) async {
    if (examDate != null && examTime == null) {
      throw const FormatException('Vui lòng chọn giờ thi.');
    }
    final response = await _client.functions.invoke(
      'ai-gateway',
      body: {
        'action': 'roadmap',
        'goal': goal,
        if (examDate != null)
          'exam_date': examDate.toIso8601String().split('T').first,
        if (examTime != null) 'exam_time': examTime,
        'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      },
    );
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('Lộ trình AI trả về không đúng định dạng.');
    }
    return _parseRoadmap(Map<String, dynamic>.from(data), fallbackGoal: goal);
  }

  Future<List<AiStudyRoadmap>> getRoadmapHistory() async {
    final rows = await _client
        .from('study_roadmaps')
        .select('id,goal,content,based_on_stats,created_at')
        .order('created_at', ascending: false)
        .limit(30);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map((row) {
          final stats = row['based_on_stats'];
          return _parseRoadmap({
            'roadmap': row,
            'insufficient_data':
                stats is Map && stats['insufficient_data'] == true,
          }, fallbackGoal: row['goal'] as String? ?? '');
        })
        .toList(growable: false);
  }

  AiStudyRoadmap _parseRoadmap(
    Map<String, dynamic> data, {
    required String fallbackGoal,
  }) {
    final roadmap = data['roadmap'];
    final content = roadmap is Map ? roadmap['content'] : null;
    if (roadmap is! Map || content is! Map || content['weeks'] is! List) {
      throw const FormatException('Lộ trình AI trả về không đúng định dạng.');
    }
    final weeks = (content['weeks'] as List)
        .map((rawWeek) {
          final week = Map<String, dynamic>.from(rawWeek as Map);
          final rawDays = week['days'];
          if (week['week'] is! num ||
              week['focus'] is! String ||
              rawDays is! List) {
            throw const FormatException(
              'Dữ liệu tuần trong lộ trình không hợp lệ.',
            );
          }
          return AiRoadmapWeek(
            week: (week['week'] as num).toInt(),
            focus: week['focus'] as String,
            days: rawDays
                .map((rawDay) {
                  final day = Map<String, dynamic>.from(rawDay as Map);
                  if (day['day'] is! String ||
                      day['tasks'] is! List ||
                      day['minutes'] is! num ||
                      day['start_time'] is! String ||
                      day['end_time'] is! String) {
                    throw const FormatException(
                      'Dữ liệu ngày trong lộ trình không hợp lệ.',
                    );
                  }
                  return AiRoadmapDay(
                    day: day['day'] as String,
                    tasks: (day['tasks'] as List).whereType<String>().toList(
                      growable: false,
                    ),
                    minutes: (day['minutes'] as num).toInt(),
                    startTime: day['start_time'] as String,
                    endTime: day['end_time'] as String,
                  );
                })
                .toList(growable: false),
          );
        })
        .toList(growable: false);
    final id = roadmap['id'];
    final title = content['title'];
    final overview = content['overview'];
    if (id is! String ||
        title is! String ||
        overview is! String ||
        weeks.isEmpty) {
      throw const FormatException('Lộ trình AI chưa có đủ nội dung.');
    }
    return AiStudyRoadmap(
      id: id,
      goal: roadmap['goal'] as String? ?? fallbackGoal,
      title: title,
      overview: overview,
      weeks: weeks,
      insufficientData: data['insufficient_data'] == true,
    );
  }

  Future<AiQuizDraft> generateQuiz({
    required String sourceName,
    String? documentId,
    Uint8List? bytes,
    String? fileName,
    String? contentType,
    String? extractedText,
    required int questionCount,
    required String difficulty,
  }) async {
    if ((documentId == null) ==
        (fileName == null || (bytes == null && extractedText == null))) {
      throw ArgumentError('Chọn đúng một tài liệu hoặc tệp tải lên.');
    }
    if (bytes != null && bytes.length > 15 * 1024 * 1024) {
      throw const FormatException('Tệp vượt quá giới hạn 15 MB.');
    }
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) throw const AuthException('Vui lòng đăng nhập lại.');
    final body = <String, dynamic>{
      'document_id': ?documentId,
      'question_count': questionCount,
      'mode': 'practice',
      'duration_minutes': 30,
      'difficulty': switch (difficulty) {
        'Dễ' => 'easy',
        'Khó' => 'hard',
        _ => 'medium',
      },
      if (fileName != null && (bytes != null || extractedText != null))
        'uploaded_file': {
          'name': fileName,
          'content_type': contentType ?? 'application/pdf',
          if (bytes != null) 'base64': base64Encode(bytes),
          'extracted_text': ?extractedText,
        },
    };
    final response = await _client.functions.invoke(
      'generate-quiz',
      body: body,
    );
    return AiQuizDraft.fromResponse(
      sourceName: sourceName,
      ownerId: ownerId,
      sourceType: documentId == null ? 'uploaded' : 'saved',
      sourceDocumentId: documentId,
      expectedQuestionCount: questionCount,
      response: response.data,
    );
  }

  Future<List<AiChatMessage>> getMessages(String chatId) async {
    final rows = await _client
        .from('ai_messages')
        .select('id,user_id,chat_id,role,content,created_at')
        .eq('chat_id', chatId)
        .order('created_at');
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map((row) {
          return AiChatMessage(
            id: row['id'] as String?,
            chatId: row['chat_id'] as String?,
            ownerId: row['user_id'] as String?,
            sourceDocumentId: null,
            text: row['content'] as String? ?? '',
            fromUser: row['role'] == 'user',
            createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
          );
        })
        .toList(growable: false);
  }

  Future<AiChatConversation> createChat({String? documentId}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Vui lòng đăng nhập lại.');
    final row = await _client
        .from('ai_chats')
        .insert({
          'user_id': user.id,
          'document_id': documentId,
          'title': 'Cuộc trò chuyện mới',
        })
        .select('id,user_id,document_id,title,created_at')
        .single();
    return AiChatConversation(
      id: row['id'] as String,
      ownerId: row['user_id'] as String,
      documentId: row['document_id'] as String?,
      title: row['title'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['created_at'] as String),
    );
  }

  Future<AiAnswer> ask(
    String question, {
    String? context,
    String? chatId,
    String? documentId,
    void Function(String token)? onToken,
  }) async {
    final conversation = chatId == null
        ? await createChat(documentId: documentId)
        : null;
    final activeChatId = conversation?.id ?? chatId;
    final response = await _client.functions.invoke(
      'ai-gateway',
      body: {
        'action': 'ask',
        'question': question,
        'chat_id': ?activeChatId,
        'document_id': ?documentId,
      },
    );

    return _decodeAskResponse(
      response.data,
      chatId: activeChatId,
      onToken: onToken,
    );
  }

  Future<AiAnswer> _decodeAskResponse(
    dynamic data, {
    required String? chatId,
    void Function(String token)? onToken,
  }) async {
    if (data is Stream<List<int>>) {
      final parser = AiStreamParser();
      await for (final line
          in data.transform(utf8.decoder).transform(const LineSplitter())) {
        parser.addLine(line, onToken: onToken);
      }
      return parser.finish(fallbackChatId: chatId);
    }
    if (data is Map) return _answerFromMap(data, fallbackChatId: chatId);

    final responseText = data is String
        ? data
        : data is List<int>
        ? utf8.decode(data)
        : null;
    if (responseText != null) {
      dynamic decoded;
      try {
        decoded = jsonDecode(responseText);
      } on FormatException {
        decoded = null;
      }
      if (decoded is Map) {
        return _answerFromMap(decoded, fallbackChatId: chatId);
      }
      if (responseText.contains('data:')) {
        final parser = AiStreamParser();
        parser.addText(responseText, onToken: onToken);
        return parser.finish(fallbackChatId: chatId);
      }
    }
    throw const FormatException(
      'AI Gateway trả phản hồi không đúng định dạng. Hãy cập nhật Edge Function ai-gateway.',
    );
  }

  AiAnswer _answerFromMap(
    Map<dynamic, dynamic> data, {
    required String? fallbackChatId,
  }) {
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      final error = data['error'];
      if (error is String && error.isNotEmpty) throw FormatException(error);
      throw const FormatException('AI Gateway không trả về câu trả lời.');
    }
    return AiAnswer(
      answer: answer.trim(),
      model: data['model'] as String? ?? 'gemini-3.8-flash',
      chatId: data['chat_id'] as String? ?? fallbackChatId,
    );
  }
}
