bool localScheduleChangeWins({
  required DateTime localUpdatedAt,
  DateTime? remoteUpdatedAt,
}) {
  final remoteTimestamp =
      remoteUpdatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
  // Equal timestamps keep the local operation deterministically.
  return !remoteTimestamp.isAfter(localUpdatedAt);
}
