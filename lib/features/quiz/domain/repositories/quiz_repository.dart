import '../../data/models/quiz_models.dart';

abstract interface class QuizRepository {
  List<Subject> get subjects;
  List<Exam> get exams;
  List<QuizResult> get recentResults;
  Exam? get activeExam;
  int get currentQuestionIndex;
  QuizResult? get lastResult;
  List<int?> get answers;
  int? get selectedAnswer;
  bool get currentQuestionChecked;
  Question? get currentQuestion;

  Subject? subjectById(String id);
  Exam? examById(String id);
  List<Exam> examsForSubject(String subjectId);
  List<Question> questionsForExam(String examId);
  List<Question> wrongQuestionsForSubject(String subjectId);
  Future<List<UserQuizRecord>> fetchOwnedQuizzes({int page = 0, int pageSize = 20});
  Future<List<UserQuizAttemptRecord>> fetchOwnedAttempts({int page = 0, int pageSize = 20});
  Future<String> saveUserQuiz({
    String? quizId,
    required String subjectId,
    required String title,
    required int durationMinutes,
    required QuizMode mode,
    required String sourceType,
    String? sourceDocumentId,
    required List<Map<String, Object?>> questions,
  });
  Future<void> submitUserQuiz(String quizId);
  Future<void> withdrawUserQuiz(String quizId);
  Future<void> deleteUserQuiz(String quizId);
  void startSession(String examId, {bool timed = false});
  void selectAnswer(int optionIndex);
  bool checkCurrentAnswer();
  void goToQuestion(int index);
  bool nextQuestion();
  QuizResult submitQuiz({DateTime? completedAt});
}
