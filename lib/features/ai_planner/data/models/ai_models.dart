import 'package:flutter/foundation.dart';

@immutable
class AiChatMessage {
  const AiChatMessage({
    required this.text,
    required this.fromUser,
    this.id,
    this.chatId,
    this.ownerId,
    this.sourceDocumentId,
    this.createdAt,
  });

  final String text;
  final bool fromUser;
  final String? id;
  final String? chatId;
  final String? ownerId;
  final String? sourceDocumentId;
  final DateTime? createdAt;
}

@immutable
class AiChatConversation {
  const AiChatConversation({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.documentId,
  });

  final String id;
  final String ownerId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? documentId;
}

@immutable
class AiMindMapNode {
  const AiMindMapNode({required this.label, this.children = const []});

  final String label;
  final List<AiMindMapNode> children;

  factory AiMindMapNode.fromJson(Map<String, dynamic> json) {
    final label = json['label'];
    final children = json['children'];
    if (label is! String || label.trim().isEmpty || children is! List) {
      throw const FormatException('Sơ đồ tư duy không đúng định dạng.');
    }
    return AiMindMapNode(
      label: label.trim(),
      children: children
          .map(
            (node) =>
                AiMindMapNode.fromJson(Map<String, dynamic>.from(node as Map)),
          )
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'label': label,
    'children': children.map((node) => node.toJson()).toList(growable: false),
  };
}

@immutable
class AiRoadmapDay {
  const AiRoadmapDay({
    required this.day,
    required this.tasks,
    required this.minutes,
    required this.startTime,
    required this.endTime,
  });

  final String day;
  final List<String> tasks;
  final int minutes;
  final String startTime;
  final String endTime;
}

@immutable
class AiRoadmapWeek {
  const AiRoadmapWeek({
    required this.week,
    required this.focus,
    required this.days,
  });

  final int week;
  final String focus;
  final List<AiRoadmapDay> days;
}

@immutable
class AiStudyRoadmap {
  const AiStudyRoadmap({
    required this.id,
    required this.goal,
    required this.title,
    required this.overview,
    required this.weeks,
    required this.insufficientData,
  });

  final String id;
  final String goal;
  final String title;
  final String overview;
  final List<AiRoadmapWeek> weeks;
  final bool insufficientData;
}

@immutable
class AiQuizQuestion {
  const AiQuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
}

@immutable
class AiQuizDraft {
  const AiQuizDraft({
    required this.title,
    required this.sourceName,
    required this.ownerId,
    required this.sourceType,
    required this.questions,
    this.sourceDocumentId,
  });

  final String title;
  final String sourceName;
  final String ownerId;
  final String sourceType;
  final String? sourceDocumentId;
  final List<AiQuizQuestion> questions;

  factory AiQuizDraft.fromResponse({
    required String sourceName,
    required String ownerId,
    required String sourceType,
    String? sourceDocumentId,
    required int expectedQuestionCount,
    required dynamic response,
  }) {
    final rawQuestions = response is Map ? response['questions'] : null;
    if (rawQuestions is! List || rawQuestions.length != expectedQuestionCount) {
      throw const FormatException('AI không tạo đủ số câu hỏi yêu cầu.');
    }
    final questions = rawQuestions
        .map((raw) {
          if (raw is! Map ||
              raw['question'] is! String ||
              raw['options'] is! List ||
              raw['correctIndex'] is! int ||
              raw['explanation'] is! String) {
            throw const FormatException('Một câu hỏi AI không đúng định dạng.');
          }
          final prompt = (raw['question'] as String).trim();
          final options = (raw['options'] as List).whereType<String>().toList();
          final correct = raw['correctIndex'] as int;
          if (prompt.isEmpty ||
              options.length != 4 ||
              options.any((option) => option.trim().isEmpty) ||
              correct < 0 ||
              correct > 3) {
            throw const FormatException('Một câu hỏi AI không hợp lệ.');
          }
          return AiQuizQuestion(
            question: prompt,
            options: options,
            correctIndex: correct,
            explanation: (raw['explanation'] as String).trim(),
          );
        })
        .toList(growable: false);
    return AiQuizDraft(
      title: 'Đề ôn · $sourceName',
      sourceName: sourceName,
      ownerId: ownerId,
      sourceType: sourceType,
      sourceDocumentId: sourceDocumentId,
      questions: questions,
    );
  }
}

@immutable
class AiRoadmapTask {
  const AiRoadmapTask({
    required this.title,
    required this.subtitle,
    this.done = false,
  });

  final String title;
  final String subtitle;
  final bool done;

  AiRoadmapTask copyWith({bool? done}) =>
      AiRoadmapTask(title: title, subtitle: subtitle, done: done ?? this.done);
}

@immutable
class AiSummaryData {
  const AiSummaryData({
    required this.title,
    required this.content,
    this.summaryId,
    this.documentId,
    this.ownerId,
    this.sourceType,
    this.createdAt,
    this.detailedContent,
    this.mindMap,
  });

  final String title;
  final String content;
  final String? summaryId;
  final String? documentId;
  final String? ownerId;
  final String? sourceType;
  final DateTime? createdAt;
  final String? detailedContent;
  final AiMindMapNode? mindMap;
}

@immutable
class AiSummaryRequest {
  const AiSummaryRequest({
    required this.title,
    this.documentId,
    this.fileName,
    this.contentType,
    this.bytes,
    this.extractedText,
  }) : assert(documentId != null || (fileName != null && (bytes != null || extractedText != null)));

  final String title;
  final String? documentId;
  final String? fileName;
  final String? contentType;
  final Uint8List? bytes;
  final String? extractedText;
}
