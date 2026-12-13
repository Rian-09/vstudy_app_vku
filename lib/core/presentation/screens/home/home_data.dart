import 'package:material_ui/material_ui.dart';

import '../../../../features/documents/data/models/document.dart';
import '../../../../features/quiz/data/models/quiz_models.dart';
import '../../../../features/schedule/data/models/calendar_event.dart';

class QuickAccessItem {
  const QuickAccessItem({
    required this.category,
    required this.title,
    required this.detail,
    required this.categoryColor,
    required this.categoryTextColor,
    required this.progressColor,
    required this.progress,
    this.illustrationAsset,
    this.documentId,
    this.examId,
    this.quizResult,
    this.updatedAt,
    this.isRecommendation = false,
  });

  final String category;
  final String title;
  final String detail;
  final Color categoryColor;
  final Color categoryTextColor;
  final Color progressColor;
  final double progress;
  final String? illustrationAsset;
  final String? documentId;
  final String? examId;
  final QuizResult? quizResult;
  final DateTime? updatedAt;
  final bool isRecommendation;

  QuickAccessItem copyWithRecommendation() => QuickAccessItem(
    category: category,
    title: title,
    detail: 'Tài liệu phổ biến · $detail',
    categoryColor: categoryColor,
    categoryTextColor: categoryTextColor,
    progressColor: progressColor,
    progress: 0,
    illustrationAsset: illustrationAsset,
    documentId: documentId,
    examId: examId,
    quizResult: quizResult,
    updatedAt: updatedAt,
    isRecommendation: true,
  );
}

List<QuickAccessItem> selectRecentQuickAccessItems(
  Iterable<QuickAccessItem> items, {
  int limit = 5,
}) {
  final sorted = items.toList()
    ..sort((a, b) {
      final aUpdatedAt = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bUpdatedAt = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final byRecency = bUpdatedAt.compareTo(aUpdatedAt);
      if (byRecency != 0) return byRecency;
      final byType = a.category.compareTo(b.category);
      if (byType != 0) return byType;
      return (a.documentId ?? a.examId ?? a.title).compareTo(
        b.documentId ?? b.examId ?? b.title,
      );
    });
  return List.unmodifiable(sorted.take(limit));
}

class DeadlineItem {
  const DeadlineItem({
    required this.title,
    required this.schedule,
    required this.tag,
    required this.remaining,
    required this.color,
    required this.tagColor,
    required this.remainingColor,
  });

  final String title;
  final String schedule;
  final String tag;
  final String remaining;
  final Color color;
  final Color tagColor;
  final Color remainingColor;
}

List<CalendarEvent> selectHomeUpcomingEvents(
  Iterable<CalendarEvent> events, {
  required DateTime now,
  int limit = 3,
}) {
  final upcoming =
      events
          .where(
            (event) =>
                event.endsAt.isAfter(now) &&
                event.status != CalendarEventStatus.done &&
                event.status != CalendarEventStatus.cancelled,
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return List<CalendarEvent>.unmodifiable(upcoming.take(limit));
}

List<StudyDocument> popularHomeDocuments(Iterable<StudyDocument> documents) {
  final result = documents.where((document) => document.isAvailable).toList()
    ..sort((a, b) {
      final popularity = b.downloads.compareTo(a.downloads);
      if (popularity != 0) return popularity;
      final recency = _documentDate(b.updatedAt)
          .compareTo(_documentDate(a.updatedAt));
      return recency != 0 ? recency : a.id.compareTo(b.id);
    });
  return List<StudyDocument>.unmodifiable(result.take(5));
}

DateTime _documentDate(String value) {
  final parts = value.split('/');
  if (parts.length != 3) return DateTime(0);
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final year = int.tryParse(parts[2]);
  return day == null || month == null || year == null
      ? DateTime(0)
      : DateTime(year, month, day);
}

