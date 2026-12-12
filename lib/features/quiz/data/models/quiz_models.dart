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
    this.attemptId,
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
  final String? attemptId;
}

@immutable
class QuizPlayArguments {
  const QuizPlayArguments({required this.examId, this.isTimed = false});

  final String examId;
  final bool isTimed;
}
