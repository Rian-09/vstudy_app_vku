class ActiveTimeInterval {
  const ActiveTimeInterval({
    required this.clientEventId,
    required this.startedAt,
    required this.endedAt,
  });

  final String clientEventId;
  final DateTime startedAt;
  final DateTime endedAt;
}

class ActiveIntervalClock {
  DateTime? _startedAt;
  String? _clientEventId;

  bool get isRunning => _startedAt != null;

  void start(DateTime startedAt, {required String clientEventId}) {
    if (_startedAt != null) return;
    _startedAt = startedAt;
    _clientEventId = clientEventId;
  }

  ActiveTimeInterval? checkpoint(DateTime endedAt) => _intervalAt(endedAt);

  ActiveTimeInterval? _intervalAt(DateTime endedAt) {
    final startedAt = _startedAt;
    final clientEventId = _clientEventId;
    if (startedAt == null ||
        clientEventId == null ||
        !endedAt.isAfter(startedAt)) {
      return null;
    }
    return ActiveTimeInterval(
      clientEventId: clientEventId,
      startedAt: startedAt,
      endedAt: endedAt,
    );
  }

  ActiveTimeInterval? stop(DateTime endedAt) {
    final interval = _intervalAt(endedAt);
    _startedAt = null;
    _clientEventId = null;
    return interval;
  }
}
