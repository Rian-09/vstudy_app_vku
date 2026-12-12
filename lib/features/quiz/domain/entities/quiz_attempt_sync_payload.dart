class QuizAttemptAnswerSyncPayload {
  const QuizAttemptAnswerSyncPayload({
    required this.questionId,
    required this.selectedOptionIndex,
    required this.isCorrect,
  });

  final String questionId;
  final int? selectedOptionIndex;
  final bool? isCorrect;

  factory QuizAttemptAnswerSyncPayload.fromJson(Map<String, dynamic> json) =>
      QuizAttemptAnswerSyncPayload(
        questionId: json['questionId'] as String,
        selectedOptionIndex: (json['selectedOptionIndex'] as num?)?.toInt(),
        isCorrect: json['isCorrect'] as bool?,
      );
}

class QuizAttemptSyncPayload {
  const QuizAttemptSyncPayload({
    required this.attemptId,
    required this.ownerId,
    required this.quizId,
    required this.startedAt,
    required this.completedAt,
    required this.score,
    required this.correctCount,
    required this.wrongCount,
    required this.skippedCount,
    required this.durationSeconds,
    required this.answers,
  });

  final String attemptId;
  final String ownerId;
  final String quizId;
  final DateTime startedAt;
  final DateTime completedAt;
  final double score;
  final int correctCount;
  final int wrongCount;
  final int skippedCount;
  final int durationSeconds;
  final List<QuizAttemptAnswerSyncPayload> answers;

  factory QuizAttemptSyncPayload.fromJson(Map<String, dynamic> json) =>
      QuizAttemptSyncPayload(
        attemptId: json['attemptId'] as String,
        ownerId: json['ownerId'] as String,
        quizId: json['quizId'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        completedAt: DateTime.parse(json['completedAt'] as String),
        score: (json['score'] as num).toDouble(),
        correctCount: (json['correctCount'] as num).toInt(),
        wrongCount: (json['wrongCount'] as num).toInt(),
        skippedCount: (json['skippedCount'] as num).toInt(),
        durationSeconds: (json['durationSeconds'] as num).toInt(),
        answers: (json['answers'] as List)
            .map(
              (answer) => QuizAttemptAnswerSyncPayload.fromJson(
                Map<String, dynamic>.from(answer as Map),
              ),
            )
            .toList(growable: false),
      );
}
