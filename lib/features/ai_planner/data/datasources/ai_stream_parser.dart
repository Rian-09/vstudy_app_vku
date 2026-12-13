import 'dart:convert';

import '../../domain/entities/ai_answer.dart';

class AiStreamParser {
  final StringBuffer _answer = StringBuffer();
  String _model = 'gemini-3.8-flash';
  String? _chatId;
  bool _completed = false;

  void addText(String response, {void Function(String token)? onToken}) {
    for (final line in const LineSplitter().convert(response)) {
      addLine(line, onToken: onToken);
    }
  }

  void addLine(String line, {void Function(String token)? onToken}) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('data:')) return;

    final data = trimmed.substring(5).trim();
    if (data.isEmpty || data == '[DONE]') return;
    final decoded = jsonDecode(data);
    if (decoded is! Map) {
      throw const FormatException('Sự kiện AI trả về không hợp lệ.');
    }

    final error = decoded['error'];
    if (error is String && error.isNotEmpty) {
      throw FormatException(error);
    }

    final token = decoded['token'];
    if (token is String && token.isNotEmpty) {
      _answer.write(token);
      onToken?.call(token);
    }

    if (decoded['done'] == true) {
      _completed = true;
      if (decoded['model'] is String) _model = decoded['model'] as String;
      if (decoded['chat_id'] is String) {
        _chatId = decoded['chat_id'] as String;
      }
    }
  }

  AiAnswer finish({String? fallbackChatId}) {
    final answer = _answer.toString().trim();
    if (!_completed || answer.isEmpty) {
      throw const FormatException('Luồng trả lời AI kết thúc không đầy đủ.');
    }
    return AiAnswer(
      answer: answer,
      model: _model,
      chatId: _chatId ?? fallbackChatId,
    );
  }
}
