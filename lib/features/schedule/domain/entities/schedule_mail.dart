class ScheduleMail {
  const ScheduleMail({
    required this.messageId,
    required this.subject,
    required this.sender,
    required this.sentAt,
    required this.plainText,
  });

  final String messageId;
  final String subject;
  final String sender;
  final DateTime sentAt;
  final String plainText;
}
