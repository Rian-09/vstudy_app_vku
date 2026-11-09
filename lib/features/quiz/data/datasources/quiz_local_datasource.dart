import 'dart:convert';

import '../../../../core/database/app_database.dart';
import '../models/quiz_models.dart';

class QuizLocalDataSource {
  const QuizLocalDataSource(this._database);

  static const _publishedBankId = 'published';

  final AppDatabase _database;

  Future<void> savePublishedBank({
    required List<Subject> subjects,
    required List<Exam> exams,
  }) async {
    final payload = jsonEncode({
      'subjects': subjects.map(_subjectToJson).toList(growable: false),
      'exams': exams.map(_examToJson).toList(growable: false),
    });
    await _database.saveCachedQuizBank(
      bankId: _publishedBankId,
      payloadJson: payload,
    );
  }

  Future<({List<Subject> subjects, List<Exam> exams})?> loadPublishedBank()
  async {
    final payload = await _database.findCachedQuizBank(_publishedBankId);
    if (payload == null) return null;

    final json = Map<String, dynamic>.from(jsonDecode(payload) as Map);
    final subjects = (json['subjects'] as List)
        .map((item) => _subjectFromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
    final exams = (json['exams'] as List)
        .map((item) => _examFromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
    if (subjects.isEmpty || exams.isEmpty) return null;

    return (subjects: subjects, exams: exams);
  }

  Map<String, Object?> _subjectToJson(Subject subject) => {
    'id': subject.id,
    'name': subject.name,
    'imageAsset': subject.imageAsset,
    'questionCount': subject.questionCount,
    'examCount': subject.examCount,
    'rating': subject.rating,
    'progress': subject.progress,
  };

  Subject _subjectFromJson(Map<String, dynamic> json) => Subject(
    id: json['id'] as String,
    name: json['name'] as String,
    imageAsset: json['imageAsset'] as String,
    questionCount: (json['questionCount'] as num).toInt(),
    examCount: (json['examCount'] as num).toInt(),
    rating: (json['rating'] as num).toDouble(),
    progress: (json['progress'] as num).toDouble(),
  );

  Map<String, Object?> _examToJson(Exam exam) => {
    'id': exam.id,
    'subjectId': exam.subjectId,
    'title': exam.title,
    'chapterTitle': exam.chapterTitle,
    'questionCount': exam.questionCount,
    'durationMinutes': exam.durationMinutes,
    'difficulty': exam.difficulty,
    'questions': exam.questions.map(_questionToJson).toList(growable: false),
  };

  Exam _examFromJson(Map<String, dynamic> json) {
    final questions = (json['questions'] as List)
        .map(
          (item) =>
              _questionFromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false);
    return Exam(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String,
      title: json['title'] as String,
      chapterTitle: json['chapterTitle'] as String,
      questionCount: (json['questionCount'] as num).toInt(),
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      difficulty: (json['difficulty'] as num).toInt(),
      questions: questions,
    );
  }

  Map<String, Object?> _questionToJson(Question question) => {
    'id': question.id,
    'examId': question.examId,
    'topic': question.topic,
    'chapterTitle': question.chapterTitle,
    'text': question.text,
    'options': question.options,
    'correctIndex': question.correctIndex,
    'explanation': question.explanation,
  };

  Question _questionFromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String,
    examId: json['examId'] as String,
    topic: json['topic'] as String,
    chapterTitle: json['chapterTitle'] as String,
    text: json['text'] as String,
    options: (json['options'] as List).cast<String>(),
    correctIndex: (json['correctIndex'] as num).toInt(),
    explanation: json['explanation'] as String,
  );
}
