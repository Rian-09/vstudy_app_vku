class OcrDeadlineCandidate {
  const OcrDeadlineCandidate({
    required this.title,
    required this.subject,
    required this.dueAt,
  });

  final String title;
  final String subject;
  final DateTime dueAt;
}
