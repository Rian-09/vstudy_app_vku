class AiStudyPlan {
  const AiStudyPlan({
    this.id,
    required this.title,
    required this.generatedAt,
    required this.dailyPlan,
    required this.deadlineAnalysis,
    required this.recommendedQuizzes,
    required this.suitableDocuments,
  });

  final String? id;
  final String title;
  final DateTime generatedAt;
  final List<AiStudyDay> dailyPlan;
  final List<AiDeadlineAdvice> deadlineAnalysis;
  final List<AiPlanRecommendation> recommendedQuizzes;
  final List<AiPlanRecommendation> suitableDocuments;
}

class AiStudyDay {
  const AiStudyDay({required this.date, required this.items});

  final DateTime date;
  final List<AiStudyTask> items;
}

class AiStudyTask {
  const AiStudyTask({
    required this.title,
    required this.subject,
    required this.startTime,
    required this.durationMinutes,
    required this.reason,
    this.relatedDeadlineId,
  });

  final String title;
  final String subject;
  final String startTime;
  final int durationMinutes;
  final String reason;
  final String? relatedDeadlineId;
}

class AiDeadlineAdvice {
  const AiDeadlineAdvice({
    required this.deadlineId,
    required this.title,
    required this.dueAt,
    required this.urgency,
    required this.advice,
  });

  final String deadlineId;
  final String title;
  final DateTime dueAt;
  final String urgency;
  final String advice;
}

class AiPlanRecommendation {
  const AiPlanRecommendation({
    required this.id,
    required this.title,
    required this.subject,
    required this.reason,
  });

  final String id;
  final String title;
  final String subject;
  final String reason;
}

enum AiStudyPlanSource { remote, cache, fallback }

class AiStudyPlanDelivery {
  const AiStudyPlanDelivery({
    required this.plan,
    required this.source,
    this.message,
  });

  final AiStudyPlan plan;
  final AiStudyPlanSource source;
  final String? message;
}

class AiPlanInputs {
  const AiPlanInputs({
    this.deadlines = const [],
    this.quizResults = const [],
    this.quizzes = const [],
    this.documents = const [],
    this.totalCredits = 0,
  });

  final List<AiPlanDeadlineInput> deadlines;
  final List<AiPlanQuizResultInput> quizResults;
  final List<AiPlanContentInput> quizzes;
  final List<AiPlanContentInput> documents;
  final int totalCredits;
}

class AiPlanDeadlineInput {
  const AiPlanDeadlineInput({
    required this.id,
    required this.title,
    required this.subject,
    required this.dueAt,
    required this.priority,
  });

  final String id;
  final String title;
  final String subject;
  final DateTime dueAt;
  final String priority;
}

class AiPlanQuizResultInput {
  const AiPlanQuizResultInput({
    required this.quizId,
    required this.subject,
    required this.score,
    required this.completedAt,
  });

  final String quizId;
  final String subject;
  final double score;
  final DateTime completedAt;
}

class AiPlanContentInput {
  const AiPlanContentInput({
    required this.id,
    required this.title,
    required this.subject,
  });

  final String id;
  final String title;
  final String subject;
}
