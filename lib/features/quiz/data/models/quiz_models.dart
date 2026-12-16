import 'dart:math';

import 'package:flutter/foundation.dart';

enum QuizMode { practice, exam }

@immutable
class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.imageAsset,
    required this.questionCount,
    required this.examCount,
    required this.rating,
    required this.progress,
  });

  final String id;
  final String name;
  final String imageAsset;
  final int questionCount;
  final int examCount;
  final double rating;
  final double progress;
}

@immutable
class Exam {
  const Exam({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.chapterTitle,
    required this.questionCount,
    required this.durationMinutes,
    required this.difficulty,
    required this.questions,
    this.mode = QuizMode.practice,
    this.shuffleOptions = false,
    this.score,
    this.isCompleted = false,
  });

  final String id;
  final String subjectId;
  final String title;
  final String chapterTitle;
  final int questionCount;
  final int durationMinutes;
  final int difficulty;
  final List<Question> questions;
  final QuizMode mode;
  final bool shuffleOptions;
  final double? score;
  final bool isCompleted;

  Exam copyWith({List<Question>? questions}) => Exam(
    id: id,
    subjectId: subjectId,
    title: title,
    chapterTitle: chapterTitle,
    questionCount: questionCount,
    durationMinutes: durationMinutes,
    difficulty: difficulty,
    questions: questions ?? this.questions,
    mode: mode,
    shuffleOptions: shuffleOptions,
    score: score,
    isCompleted: isCompleted,
  );
}

@immutable
class Question {
  const Question({
    required this.id,
    required this.examId,
    required this.topic,
    required this.chapterTitle,
    required this.text,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.optionOrder = const [0, 1, 2, 3],
    this.previousAnswerIndex,
    this.wrongCount = 0,
  }) : assert(options.length == 4);

  final String id;
  final String examId;
  final String topic;
  final String chapterTitle;
  final String text;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final List<int> optionOrder;
  final int? previousAnswerIndex;
  final int wrongCount;

  bool get wasAnsweredIncorrectly =>
      previousAnswerIndex != null && previousAnswerIndex != correctIndex;

  Question shuffleOptions({Random? random}) {
    final order = List<int>.generate(options.length, (index) => index)
      ..shuffle(random);
    return copyWith(
      options: order.map((index) => options[index]).toList(growable: false),
      correctIndex: order.indexOf(correctIndex),
      optionOrder: order,
    );
  }

  Question copyWith({
    String? id,
    String? examId,
    List<String>? options,
    int? correctIndex,
    List<int>? optionOrder,
    int? previousAnswerIndex,
    int? wrongCount,
  }) => Question(
    id: id ?? this.id,
    examId: examId ?? this.examId,
    topic: topic,
    chapterTitle: chapterTitle,
    text: text,
    options: options ?? this.options,
    correctIndex: correctIndex ?? this.correctIndex,
    explanation: explanation,
    optionOrder: optionOrder ?? this.optionOrder,
    previousAnswerIndex: previousAnswerIndex ?? this.previousAnswerIndex,
    wrongCount: wrongCount ?? this.wrongCount,
  );
}

@immutable
class QuizResult {
  const QuizResult({
    required this.examId,
    required this.correctCount,
    required this.wrongCount,
    required this.skippedCount,
    required this.durationMinutes,
    required this.score,
    required this.completedAt,
    this.answers = const [],
    this.checkedQuestions = const [],
    this.durationSeconds = 0,
    this.topicCorrectCounts = const {},
    this.topicTotalCounts = const {},
  });

  final String examId;
  final int correctCount;
  final int wrongCount;
  final int skippedCount;
  final int durationMinutes;
  final double score;
  final DateTime completedAt;
  final List<int?> answers;
  final List<bool> checkedQuestions;
  final int durationSeconds;
  final Map<String, int> topicCorrectCounts;
  final Map<String, int> topicTotalCounts;
}

@immutable
class QuizPlayArguments {
  const QuizPlayArguments({required this.examId, this.isTimed = false});

  final String examId;
  final bool isTimed;
}

enum UserQuizReviewStatus { private, pending, approved, rejected }

@immutable
class UserQuizRecord {
  const UserQuizRecord({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.durationMinutes,
    required this.mode,
    required this.sourceType,
    this.subjectName,
    this.questionCount = 0,
    this.sourceDocumentTitle,
    this.sourceDocumentId,
    required this.reviewStatus,
    required this.createdAt,
    this.submittedAt,
    this.reviewedAt,
    this.rejectionNote,
  });

  final String id;
  final String title;
  final String subjectId;
  final int durationMinutes;
  final QuizMode mode;
  final String sourceType;
  final String? subjectName;
  final int questionCount;
  final String? sourceDocumentTitle;
  final String? sourceDocumentId;
  final UserQuizReviewStatus reviewStatus;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? rejectionNote;

  factory UserQuizRecord.fromJson(Map<String, dynamic> json) {
    final status = UserQuizReviewStatus.values.firstWhere(
      (value) => value.name == json['review_status'],
      orElse: () => UserQuizReviewStatus.private,
    );
    final subject = json['subjects'];
    final questions = json['quiz_questions'];
    final document = json['source_document'];
    return UserQuizRecord(
      id: json['id'] as String,
      title: json['title'] as String,
      subjectId: json['subject_id'] as String,
      durationMinutes: json['duration_minutes'] as int,
      mode: json['mode'] == 'exam' ? QuizMode.exam : QuizMode.practice,
      sourceType: json['source_type'] as String? ?? 'uploaded',
      subjectName: subject is Map ? subject['name'] as String? : null,
      questionCount: questions is List ? questions.length : 0,
      sourceDocumentTitle: document is Map
          ? document['title'] as String?
          : null,
      sourceDocumentId: json['source_document_id'] as String?,
      reviewStatus: status,
      createdAt: DateTime.parse(json['created_at'] as String),
      submittedAt: DateTime.tryParse(json['submitted_at'] as String? ?? ''),
      reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
      rejectionNote: json['rejection_note'] as String?,
    );
  }
}

@immutable
class UserQuizAttemptRecord {
  const UserQuizAttemptRecord({
    required this.id,
    required this.quizId,
    required this.quizTitle,
    required this.score,
    required this.correctCount,
    required this.completedAt,
    this.totalQuestions = 0,
  });

  final String id;
  final String quizId;
  final String quizTitle;
  final double score;
  final int correctCount;
  final int totalQuestions;
  final DateTime? completedAt;

  factory UserQuizAttemptRecord.fromJson(Map<String, dynamic> json) {
    final quiz = json['quizzes'];
    final questionRows = quiz is Map ? quiz['quiz_questions'] : null;
    final questionCount = questionRows is List ? questionRows.length : 0;
    final score = (json['score'] as num?)?.toDouble() ?? 0;
    final storedCorrectCount = (json['correct_count'] as num?)?.toInt() ?? 0;
    final normalizedPercent = score <= 10 ? score * 10 : score;
    return UserQuizAttemptRecord(
      id: json['id'] as String,
      quizId: json['quiz_id'] as String,
      quizTitle: quiz is Map ? quiz['title'] as String? ?? 'Đề ôn' : 'Đề ôn',
      score: score,
      correctCount: storedCorrectCount > 0 || normalizedPercent <= 0 || questionCount == 0
          ? storedCorrectCount
          : (questionCount * normalizedPercent / 100).round(),
      completedAt: DateTime.tryParse(json['completed_at'] as String? ?? ''),
      totalQuestions: questionCount,
    );
  }
}
