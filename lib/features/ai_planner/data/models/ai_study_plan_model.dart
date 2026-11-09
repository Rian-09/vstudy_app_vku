import '../../domain/entities/ai_study_plan.dart';

class AiStudyPlanModel extends AiStudyPlan {
  const AiStudyPlanModel({
    super.id,
    required super.title,
    required super.generatedAt,
    required super.dailyPlan,
    required super.deadlineAnalysis,
    required super.recommendedQuizzes,
    required super.suitableDocuments,
  });

  factory AiStudyPlanModel.fromJson(Map<String, dynamic> json) =>
      AiStudyPlanModel(
        id: json['id'] as String?,
        title: json['title'] as String,
        generatedAt: DateTime.parse(json['generatedAt'] as String).toLocal(),
        dailyPlan: (json['dailyPlan'] as List)
            .map(
              (day) => _dayFromJson(Map<String, dynamic>.from(day as Map)),
            )
            .toList(growable: false),
        deadlineAnalysis: (json['deadlineAnalysis'] as List)
            .map(
              (item) => _deadlineFromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(growable: false),
        recommendedQuizzes: (json['recommendedQuizzes'] as List)
            .map(
              (item) => _recommendationFromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(growable: false),
        suitableDocuments: (json['suitableDocuments'] as List)
            .map(
              (item) => _recommendationFromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(growable: false),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'dailyPlan': [
      for (final day in dailyPlan)
        {
          'date': _dateOnly(day.date),
          'items': [
            for (final item in day.items)
              {
                'title': item.title,
                'subject': item.subject,
                'startTime': item.startTime,
                'durationMinutes': item.durationMinutes,
                'reason': item.reason,
                'relatedDeadlineId': item.relatedDeadlineId,
              },
          ],
        },
    ],
    'deadlineAnalysis': [
      for (final item in deadlineAnalysis)
        {
          'deadlineId': item.deadlineId,
          'title': item.title,
          'dueAt': item.dueAt.toUtc().toIso8601String(),
          'urgency': item.urgency,
          'advice': item.advice,
        },
    ],
    'recommendedQuizzes': [
      for (final item in recommendedQuizzes) _recommendationToJson(item),
    ],
    'suitableDocuments': [
      for (final item in suitableDocuments) _recommendationToJson(item),
    ],
  };

  static AiStudyDay _dayFromJson(Map<String, dynamic> json) => AiStudyDay(
    date: DateTime.parse(json['date'] as String).toLocal(),
    items: (json['items'] as List)
        .map(
          (item) => _taskFromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false),
  );

  static AiStudyTask _taskFromJson(Map<String, dynamic> json) => AiStudyTask(
    title: json['title'] as String,
    subject: json['subject'] as String,
    startTime: json['startTime'] as String,
    durationMinutes: (json['durationMinutes'] as num).toInt(),
    reason: json['reason'] as String,
    relatedDeadlineId: json['relatedDeadlineId'] as String?,
  );

  static AiDeadlineAdvice _deadlineFromJson(Map<String, dynamic> json) =>
      AiDeadlineAdvice(
        deadlineId: json['deadlineId'] as String,
        title: json['title'] as String,
        dueAt: DateTime.parse(json['dueAt'] as String).toLocal(),
        urgency: json['urgency'] as String,
        advice: json['advice'] as String,
      );

  static AiPlanRecommendation _recommendationFromJson(
    Map<String, dynamic> json,
  ) => AiPlanRecommendation(
    id: json['id'] as String,
    title: json['title'] as String,
    subject: json['subject'] as String,
    reason: json['reason'] as String,
  );

  static Map<String, Object?> _recommendationToJson(
    AiPlanRecommendation item,
  ) => {
    'id': item.id,
    'title': item.title,
    'subject': item.subject,
    'reason': item.reason,
  };

  static String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
