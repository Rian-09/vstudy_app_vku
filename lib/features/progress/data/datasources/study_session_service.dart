import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_activity_sync_service.dart';

class StudySessionRecord {
  const StudySessionRecord({
    required this.eventId,
    required this.startedAt,
    required this.endedAt,
  });

  final String eventId;
  final DateTime startedAt;
  final DateTime endedAt;

  int get durationMinutes =>
      endedAt.difference(startedAt).inMinutes.clamp(0, 24 * 60);

  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'eventId': eventId,
  };

  static StudySessionRecord? fromJson(Map<String, dynamic> json) {
    final startedAt = DateTime.tryParse(json['startedAt'] as String? ?? '');
    final endedAt = DateTime.tryParse(json['endedAt'] as String? ?? '');
    if (startedAt == null || endedAt == null || !endedAt.isAfter(startedAt)) {
      return null;
    }
    return StudySessionRecord(
      eventId:
          json['eventId'] as String? ??
          StudyActivitySyncService.newClientEventId(),
      startedAt: startedAt,
      endedAt: endedAt,
    );
  }
}

/// Tracks foreground time. A session is closed whenever the app is paused or
/// the user logs out. This is intentionally local-first and keyed by user id.
class StudySessionService with WidgetsBindingObserver, ChangeNotifier {
  StudySessionService._();

  static final StudySessionService instance = StudySessionService._();

  String? _userId;
  DateTime? _startedAt;
  List<StudySessionRecord> _records = const [];
  Timer? _refreshTimer;
  bool _isObservingLifecycle = false;

  bool get hasActiveSession => _startedAt != null;
  StudySessionRecord? get activeRecord {
    final startedAt = _startedAt;
    final userId = _userId;
    final endedAt = DateTime.now();
    if (startedAt == null || userId == null || !endedAt.isAfter(startedAt)) {
      return null;
    }
    return StudySessionRecord(
      eventId: 'active:$userId:${startedAt.microsecondsSinceEpoch}',
      startedAt: startedAt,
      endedAt: endedAt,
    );
  }

  List<StudySessionRecord> get records {
    final recordsById = <String, StudySessionRecord>{
      for (final record in _records) record.eventId: record,
    };
    for (final row in StudyActivitySyncService.instance.foregroundSessions) {
      final startedAt = DateTime.tryParse(row['started_at'] as String? ?? '');
      final endedAt = DateTime.tryParse(row['ended_at'] as String? ?? '');
      if (startedAt == null || endedAt == null || !endedAt.isAfter(startedAt)) {
        continue;
      }
      final eventId = row['client_event_id'] as String;
      recordsById[eventId] = StudySessionRecord(
        eventId: eventId,
        startedAt: startedAt.toLocal(),
        endedAt: endedAt.toLocal(),
      );
    }
    return List.unmodifiable(recordsById.values);
  }

  Future<void> startForUser(String userId) async {
    if (_userId == userId && _startedAt != null) return;
    await stop();
    _userId = userId;
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_storageKey(userId));
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _records = decoded
            .whereType<Map>()
            .map(
              (item) =>
                  StudySessionRecord.fromJson(Map<String, dynamic>.from(item)),
            )
            .whereType<StudySessionRecord>()
            .toList(growable: false);
      }
    }
    final persisted = await preferences.setString(
      _storageKey(userId),
      jsonEncode(_records.map((record) => record.toJson()).toList()),
    );
    if (!persisted) {
      throw StateError('Không thể tải dữ liệu thời gian sử dụng ứng dụng.');
    }
    for (final record in _records) {
      if (StudyActivitySyncService.instance.hasStoredEvent(record.eventId)) {
        continue;
      }
      await StudyActivitySyncService.instance.recordForegroundInterval(
        eventId: record.eventId,
        startedAt: record.startedAt,
        endedAt: record.endedAt,
      );
    }
    _startedAt = DateTime.now();
    _observeLifecycle();
    _startRefreshTimer();
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_userId != null && _startedAt == null) {
        _startedAt = DateTime.now();
        _startRefreshTimer();
        notifyListeners();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(
        stop().catchError((Object error, StackTrace stackTrace) {
          StudyActivitySyncService.instance.reportLocalError(error);
        }),
      );
    }
  }

  Future<void> stop() async {
    final startedAt = _startedAt;
    final userId = _userId;
    _startedAt = null;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    if (startedAt == null || userId == null) return;
    final endedAt = DateTime.now();
    if (endedAt.difference(startedAt).inSeconds < 1) return;
    final record = StudySessionRecord(
      eventId: StudyActivitySyncService.newClientEventId(),
      startedAt: startedAt,
      endedAt: endedAt,
    );
    _records = [..._records, record];
    final preferences = await SharedPreferences.getInstance();
    final persisted = await preferences.setString(
      _storageKey(userId),
      jsonEncode(_records.map((record) => record.toJson()).toList()),
    );
    if (!persisted) {
      throw StateError(
        'Không thể lưu thời gian sử dụng ứng dụng trên thiết bị.',
      );
    }
    await StudyActivitySyncService.instance.recordForegroundInterval(
      eventId: record.eventId,
      startedAt: record.startedAt,
      endedAt: record.endedAt,
    );
    notifyListeners();
  }

  Future<void> clear() async {
    await stop();
    if (_isObservingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _isObservingLifecycle = false;
    }
    _userId = null;
    _records = const [];
    notifyListeners();
  }

  void _observeLifecycle() {
    if (_isObservingLifecycle) return;
    WidgetsBinding.instance.addObserver(this);
    _isObservingLifecycle = true;
  }

  void _startRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      notifyListeners();
    });
  }

  List<StudySessionRecord> recordsForDate(DateTime date) {
    return records
        .where((record) {
          return record.startedAt.year == date.year &&
              record.startedAt.month == date.month &&
              record.startedAt.day == date.day;
        })
        .toList(growable: false);
  }

  int minutesForDate(DateTime date) =>
      recordsForDate(date)
          .fold(0, (total, record) => total + record.durationMinutes) +
      activeMinutesForDate(date);

  int activeMinutesForDate(DateTime date) {
    final startedAt = _startedAt;
    if (startedAt == null) return 0;
    final now = DateTime.now();
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final overlapStart = startedAt.isAfter(dayStart) ? startedAt : dayStart;
    final overlapEnd = now.isBefore(dayEnd) ? now : dayEnd;
    if (!overlapEnd.isAfter(overlapStart)) return 0;
    return overlapEnd.difference(overlapStart).inMinutes;
  }

  String _storageKey(String userId) => 'vstudy.study_sessions.$userId';
}
