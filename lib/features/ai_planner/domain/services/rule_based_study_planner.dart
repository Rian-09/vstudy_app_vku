import '../entities/ai_study_plan.dart';

class RuleBasedStudyPlanner {
  const RuleBasedStudyPlanner();

  AiStudyPlan generate(AiPlanInputs inputs, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final endDate = today.add(const Duration(days: 6));
    final upcomingDeadlines = inputs.deadlines
        .where((deadline) => deadline.dueAt.isAfter(current))
        .toList()
      ..sort((first, second) => first.dueAt.compareTo(second.dueAt));

    final deadlineAdvice = [
      for (final deadline in upcomingDeadlines)
        AiDeadlineAdvice(
          deadlineId: deadline.id,
          title: deadline.title,
          dueAt: deadline.dueAt,
          urgency: _urgency(deadline.dueAt, current),
          advice: _advice(deadline, current),
        ),
    ];

    final days = <DateTime, List<AiStudyTask>>{};
    for (final deadline in upcomingDeadlines) {
      var studyDate = DateTime(
        deadline.dueAt.year,
        deadline.dueAt.month,
        deadline.dueAt.day,
      ).subtract(const Duration(days: 1));
      if (studyDate.isBefore(today)) studyDate = today;
      if (studyDate.isAfter(endDate)) continue;
      final tasks = days.putIfAbsent(studyDate, () => []);
      if (tasks.length >= 5) continue;
      tasks.add(
        AiStudyTask(
          title: 'Ôn tập: ${deadline.title}',
          subject: deadline.subject,
          startTime: '19:00',
          durationMinutes: 45,
          reason: 'Chuẩn bị trước deadline "${deadline.title}".',
          relatedDeadlineId: deadline.id,
        ),
      );
    }

    final subjectScores = <String, List<double>>{};
    for (final result in inputs.quizResults) {
      if (result.subject.isEmpty) continue;
      subjectScores.putIfAbsent(result.subject, () => []).add(result.score);
    }
    final weakSubjects = subjectScores.entries
        .map(
          (entry) => MapEntry(
            entry.key,
            entry.value.reduce((first, second) => first + second) /
                entry.value.length,
          ),
        )
        .where((entry) => entry.value < 70)
        .toList()
      ..sort((first, second) => first.value.compareTo(second.value));

    for (var index = 0; index < weakSubjects.length; index++) {
      final subject = weakSubjects[index].key;
      final day = today.add(Duration(days: index % 7));
      final tasks = days.putIfAbsent(day, () => []);
      if (tasks.length >= 5) continue;
      tasks.add(
        AiStudyTask(
          title: 'Luyện tập môn $subject',
          subject: subject,
          startTime: '20:00',
          durationMinutes: 30,
          reason: 'Ưu tiên ôn môn có điểm trung bình dưới 70%.',
        ),
      );
    }

    final recommendedQuizzes = <AiPlanRecommendation>[];
    final recommendedDocuments = <AiPlanRecommendation>[];
    for (final subject in weakSubjects.map((entry) => entry.key)) {
      final quiz = _firstForSubject(inputs.quizzes, subject);
      if (quiz != null) {
        recommendedQuizzes.add(
          AiPlanRecommendation(
            id: quiz.id,
            title: quiz.title,
            subject: quiz.subject,
            reason: 'Ôn môn đang có điểm trung bình thấp.',
          ),
        );
      }
      final document = _firstForSubject(inputs.documents, subject);
      if (document != null) {
        recommendedDocuments.add(
          AiPlanRecommendation(
            id: document.id,
            title: document.title,
            subject: document.subject,
            reason: 'Tài liệu đã lưu cho môn cần ưu tiên.',
          ),
        );
      }
    }

    return AiStudyPlan(
      title: 'Lộ trình học 7 ngày',
      generatedAt: current,
      dailyPlan: [
        for (final entry in days.entries.toList()
          ..sort((first, second) => first.key.compareTo(second.key)))
          AiStudyDay(date: entry.key, items: entry.value),
      ],
      deadlineAnalysis: deadlineAdvice,
      recommendedQuizzes: recommendedQuizzes,
      suitableDocuments: recommendedDocuments,
    );
  }

  AiPlanContentInput? _firstForSubject(
    List<AiPlanContentInput> items,
    String subject,
  ) {
    for (final item in items) {
      if (item.subject == subject) return item;
    }
    return null;
  }

  String _urgency(DateTime dueAt, DateTime now) {
    final hours = dueAt.difference(now).inHours;
    if (hours <= 48) return 'high';
    if (hours <= 168) return 'medium';
    return 'low';
  }

  String _advice(AiPlanDeadlineInput deadline, DateTime now) {
    final days = deadline.dueAt.difference(now).inDays;
    if (days <= 1) return 'Hoàn tất phần quan trọng trước hạn; còn khoảng một ngày.';
    if (days <= 3) return 'Chia nội dung thành các phiên ngắn và bắt đầu hôm nay.';
    return 'Lên các phiên ôn tập sớm, tránh dồn việc sát hạn.';
  }
}
