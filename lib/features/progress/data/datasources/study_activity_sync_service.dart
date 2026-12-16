import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_pagination.dart';
import '../models/study_activity_interval.dart';

typedef StudyActivityUpsert = Future<void> Function(
  String table,
  Map<String, dynamic> payload,
  String onConflict,
);

class StudyActivitySyncService extends ChangeNotifier {
  StudyActivitySyncService._({
    Future<SharedPreferences> Function()? preferencesProvider,
    Stream<List<ConnectivityResult>> Function()? connectivityChanges,
    String? Function()? currentUserIdProvider,
    StudyActivityUpsert? upsert,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance,
       _connectivityChanges =
           connectivityChanges ?? (() => Connectivity().onConnectivityChanged),
       _currentUserIdProvider =
           currentUserIdProvider ??
           (() => Supabase.instance.client.auth.currentUser?.id),
       _upsert = upsert ?? _upsertWithSupabase;

  @visibleForTesting
  factory StudyActivitySyncService.forTesting({
    required String? Function() currentUserId,
    required StudyActivityUpsert upsert,
    required Stream<List<ConnectivityResult>> Function() connectivityChanges,
    Future<SharedPreferences> Function()? preferencesProvider,
  }) => StudyActivitySyncService._(
    currentUserIdProvider: currentUserId,
    upsert: upsert,
    connectivityChanges: connectivityChanges,
    preferencesProvider: preferencesProvider,
  );

  static final StudyActivitySyncService instance = StudyActivitySyncService._();

  final Future<SharedPreferences> Function() _preferencesProvider;
  final Stream<List<ConnectivityResult>> Function() _connectivityChanges;
  final String? Function() _currentUserIdProvider;
  final StudyActivityUpsert _upsert;

  String? _userId;
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _remoteIntervals = [];
  List<Map<String, dynamic>> _remoteForegroundSessions = [];
  Map<DateTime, int>? _aggregatedStudyMinutes;
  Map<String, int> _dailyGoals = {};
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;
  String? _lastSyncError;
  String? _startingUserId;
  Future<void>? _startFuture;

  int get pendingCount =>
      _records.where((record) => record['pending'] == true).length;
  bool get hasPendingChanges => pendingCount > 0;
  String? get lastSyncError => _lastSyncError;
  bool hasStoredEvent(String eventId) =>
      _records.any((record) => record['eventId'] == eventId);

  List<Map<String, dynamic>> get pendingQuizAttempts => List.unmodifiable(
    _records
        .where(
          (record) =>
              record['table'] == 'quiz_attempts' &&
              record['pending'] == true &&
              record['payload'] is Map,
        )
        .map((record) => Map<String, dynamic>.from(record['payload'] as Map)),
  );

  void reportLocalError(Object error) {
    _lastSyncError = error.toString();
    notifyListeners();
  }

  Map<DateTime, int> get dailyGoals => {
    for (final entry in _dailyGoals.entries) _parseDate(entry.key): entry.value,
  };

  Future<void> startForUser(String userId) async {
    final pendingStart = _startFuture;
    if (pendingStart != null) {
      if (_startingUserId == userId) {
        await pendingStart;
        return;
      }
      await pendingStart;
      return startForUser(userId);
    }
    if (_userId == userId) return;

    _startingUserId = userId;
    final start = _initializeForUser(userId);
    _startFuture = start;
    try {
      await start;
    } catch (_) {
      if (_userId == userId) {
        _userId = null;
        _records = [];
        _remoteIntervals = [];
        _remoteForegroundSessions = [];
        _aggregatedStudyMinutes = null;
        _dailyGoals = {};
      }
      rethrow;
    } finally {
      if (identical(_startFuture, start)) {
        _startFuture = null;
        _startingUserId = null;
      }
    }
  }

  Future<void> _initializeForUser(String userId) async {
    await _connectivitySubscription?.cancel();
    _userId = userId;
    _records = [];
    _remoteIntervals = [];
    _remoteForegroundSessions = [];
    _aggregatedStudyMinutes = null;
    _dailyGoals = {};
    _lastSyncError = null;

    final preferences = await _preferencesProvider();
    final rawRecords = preferences.getString(_recordsKey(userId));
    if (rawRecords != null) {
      final decoded = jsonDecode(rawRecords);
      if (decoded is! List) {
        throw const FormatException('Dữ liệu đồng bộ học tập không hợp lệ.');
      }
      _records = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    final rawGoals = preferences.getString(_goalsKey(userId));
    if (rawGoals != null) {
      final decoded = jsonDecode(rawGoals);
      if (decoded is! Map) {
        throw const FormatException('Dữ liệu mục tiêu học tập không hợp lệ.');
      }
      _dailyGoals = decoded.map(
        (key, value) => MapEntry(key.toString(), (value as num).toInt()),
      );
    }

    final legacyGoal = preferences.getInt('vstudy.daily_goal.$userId');
    final today = _dateString(DateTime.now());
    if (legacyGoal != null && !_dailyGoals.containsKey(today)) {
      _dailyGoals[today] = legacyGoal.clamp(30, 240);
      await _persistGoals(userId);
      await _enqueue(
        table: 'daily_learning_goals',
        onConflict: 'user_id,goal_date',
        eventId: 'goal:$today',
        payload: {
          'user_id': userId,
          'goal_date': today,
          'goal_minutes': _dailyGoals[today],
        },
        startSync: false,
      );
    }

    _connectivitySubscription = _connectivityChanges().listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        unawaited(syncPending());
      }
    });
    notifyListeners();
    unawaited(syncPending());
  }

  Future<void> setDailyGoal(DateTime date, int minutes) async {
    final userId = _requireUserId();
    final key = _dateString(date);
    final previousGoal = _dailyGoals[key];
    _dailyGoals[key] = minutes;
    try {
      await _persistGoals(userId);
    } catch (_) {
      _restoreGoal(key, previousGoal);
      rethrow;
    }
    try {
      await _enqueue(
        table: 'daily_learning_goals',
        onConflict: 'user_id,goal_date',
        eventId: 'goal:$key',
        payload: {'user_id': userId, 'goal_date': key, 'goal_minutes': minutes},
      );
    } catch (error, stackTrace) {
      _restoreGoal(key, previousGoal);
      try {
        await _persistGoals(userId);
      } catch (rollbackError) {
        Error.throwWithStackTrace(
          StateError(
            'Không thể lưu mục tiêu học tập ($error) hoặc khôi phục giá trị trước đó ($rollbackError).',
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  int? goalForDate(DateTime date) => _dailyGoals[_dateString(date)];

  bool isGoalPending(DateTime date) => _records.any(
    (record) =>
        record['table'] == 'daily_learning_goals' &&
        record['pending'] == true &&
        record['payload'] is Map &&
        (record['payload'] as Map)['goal_date'] == _dateString(date),
  );

  Future<void> hydrateGoals(SupabaseClient client) async {
    final userId = _requireUserId(client);
    final rows = await fetchAllPages<Map<String, dynamic>>(
      fetchPage: (from, to) async => await client
          .from('daily_learning_goals')
          .select('goal_date, goal_minutes')
          .eq('user_id', userId)
          .order('goal_date')
          .range(from, to),
    );
    final pendingDates = _records
        .where(
          (record) =>
              record['table'] == 'daily_learning_goals' &&
              record['pending'] == true,
        )
        .map((record) => (record['payload'] as Map)['goal_date'] as String)
        .toSet();
    for (final row in rows) {
      final date = row['goal_date'] as String;
      if (!pendingDates.contains(date)) {
        _dailyGoals[date] = (row['goal_minutes'] as num).toInt();
      }
    }
    await _persistGoals(userId);
    notifyListeners();
  }

  Future<String> recordStudyInterval({
    required String activityType,
    required DateTime startedAt,
    required DateTime endedAt,
    String? documentId,
    String? quizAttemptId,
    String? queueDependencyId,
    String? clientEventId,
    String? subject,
    bool startSync = true,
  }) async {
    if (!const {'read', 'summary', 'qa', 'quiz'}.contains(activityType)) {
      throw ArgumentError.value(activityType, 'activityType');
    }
    if (!endedAt.isAfter(startedAt)) {
      throw ArgumentError('An activity interval must end after it starts.');
    }
    final userId = _requireUserId();
    final eventId = clientEventId ?? _newEventId();
    final seconds = endedAt.difference(startedAt).inSeconds;
    await _enqueue(
      table: 'study_sessions',
      onConflict: 'user_id,client_event_id',
      eventId: eventId,
      payload: {
        'user_id': userId,
        'client_event_id': eventId,
        'document_id': documentId,
        'quiz_attempt_id': quizAttemptId,
        'subject': subject,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt.toUtc().toIso8601String(),
        'duration_minutes': seconds ~/ Duration.secondsPerMinute,
        'activity_type': activityType,
      },
      dependencyId: queueDependencyId,
      startSync: startSync,
    );
    return eventId;
  }

  Future<void> recordForegroundInterval({
    required String eventId,
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    if (!endedAt.isAfter(startedAt)) return;
    final userId = _requireUserId();
    await _enqueue(
      table: 'app_foreground_sessions',
      onConflict: 'user_id,client_event_id',
      eventId: eventId,
      payload: {
        'user_id': userId,
        'client_event_id': eventId,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt.toUtc().toIso8601String(),
        'duration_seconds': endedAt.difference(startedAt).inSeconds,
      },
    );
  }

  Future<void> enqueueQuizAttempt({
    required String attemptId,
    required Map<String, dynamic> payload,
  }) async {
    final userId = _requireUserId();
    await _enqueue(
      table: 'quiz_attempts',
      onConflict: 'id',
      eventId: 'quiz-attempt:$attemptId',
      payload: {...payload, 'id': attemptId, 'owner_id': userId},
      insertBeforeDependency: attemptId,
      startSync: false,
    );
  }

  Future<void> enqueueAttemptAnswers({
    required String attemptId,
    required List<Map<String, dynamic>> answers,
  }) async {
    for (final answer in answers) {
      final questionId = answer['question_id'] as String;
      await _enqueue(
        table: 'attempt_answers',
        onConflict: 'attempt_id,question_id',
        eventId: 'answer:$attemptId:$questionId',
        payload: {...answer, 'attempt_id': attemptId},
        startSync: false,
      );
    }
  }

  Future<void> hydrateActivityIntervals(SupabaseClient client) async {
    final userId = _requireUserId(client);
    _remoteIntervals = await fetchAllPages<Map<String, dynamic>>(
      fetchPage: (from, to) async => await client
          .from('study_sessions')
          .select(
            'id, client_event_id, activity_type, started_at, ended_at, subject',
          )
          .eq('user_id', userId)
          .inFilter('activity_type', ['read', 'summary', 'qa', 'quiz'])
          .not('ended_at', 'is', null)
          .order('id')
          .range(from, to),
    );
    _aggregatedStudyMinutes = null;
    notifyListeners();
  }

  Future<void> hydrateForegroundSessions(SupabaseClient client) async {
    final userId = _requireUserId(client);
    _remoteForegroundSessions = await fetchAllPages<Map<String, dynamic>>(
      fetchPage: (from, to) async => await client
          .from('app_foreground_sessions')
          .select('id, client_event_id, started_at, ended_at')
          .eq('user_id', userId)
          .order('id')
          .range(from, to),
    );
    notifyListeners();
  }

  List<Map<String, dynamic>> get foregroundSessions {
    final recordsById = <String, Map<String, dynamic>>{};
    for (final record in _records) {
      if (record['table'] != 'app_foreground_sessions' ||
          record['payload'] is! Map) {
        continue;
      }
      final payload = Map<String, dynamic>.from(record['payload'] as Map);
      recordsById[payload['client_event_id'] as String] = payload;
    }
    for (final record in _remoteForegroundSessions) {
      final eventId =
          record['client_event_id'] as String? ?? 'remote:${record['id']}';
      recordsById[eventId] = {...record, 'client_event_id': eventId};
    }
    return List.unmodifiable(recordsById.values);
  }

  int studyMinutesForDate(DateTime date) {
    final dateKey = DateTime(date.year, date.month, date.day);
    return _aggregateStudyMinutes()[dateKey] ?? 0;
  }

  List<StudyActivityInterval> get activityIntervals =>
      List.unmodifiable(_studyIntervals);

  Set<DateTime> get studyDates => _aggregateStudyMinutes().keys.toSet();

  Map<DateTime, int> _aggregateStudyMinutes() =>
      _aggregatedStudyMinutes ??= aggregateStudyMinutes(_studyIntervals);

  List<StudyActivityInterval> get _studyIntervals => [
    ..._remoteIntervals.map(_toInterval),
    ..._records
        .where(
          (record) =>
              record['table'] == 'study_sessions' && record['payload'] is Map,
        )
        .map((record) => _toInterval(record['payload'] as Map)),
  ];

  Future<void> syncPending() async {
    final userId = _userId;
    if (_isSyncing || userId == null) return;
    try {
      if (_currentUserIdProvider() != userId) return;
    } catch (error) {
      _lastSyncError = error.toString();
      notifyListeners();
      return;
    }

    _isSyncing = true;
    try {
      final pendingEventIds = _records
          .where((record) => record['pending'] == true)
          .map((record) => record['eventId'] as String)
          .toList(growable: false);
      for (final eventId in pendingEventIds) {
        final index = _records.indexWhere(
          (record) => record['eventId'] == eventId && record['pending'] == true,
        );
        if (index < 0) continue;
        final record = _records[index];
        final table = record['table'] as String;
        final payload = Map<String, dynamic>.from(record['payload'] as Map);
        final onConflict = record['onConflict'] as String;
        final revision = (record['revision'] as num?)?.toInt() ?? 0;
        await _upsert(table, payload, onConflict);
        final currentIndex = _records.indexWhere(
          (current) => current['eventId'] == eventId,
        );
        if (currentIndex >= 0) {
          final current = _records[currentIndex];
          final currentRevision = (current['revision'] as num?)?.toInt() ?? 0;
          if (currentRevision == revision) {
            _records[currentIndex] = {...current, 'pending': false};
          }
        }
        await _persistRecords(userId);
      }
      _lastSyncError = null;
    } catch (error) {
      _lastSyncError = error.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
      if (_lastSyncError == null && hasPendingChanges) {
        unawaited(syncPending());
      }
    }
  }

  Future<void> endUserSession() async {
    final pendingStart = _startFuture;
    if (pendingStart != null) await pendingStart;
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _userId = null;
    _records = [];
    _remoteIntervals = [];
    _remoteForegroundSessions = [];
    _aggregatedStudyMinutes = null;
    _dailyGoals = {};
    _lastSyncError = null;
    notifyListeners();
  }

  Future<void> _enqueue({
    required String table,
    required String onConflict,
    required String eventId,
    required Map<String, dynamic> payload,
    bool startSync = true,
    String? dependencyId,
    String? insertBeforeDependency,
  }) async {
    final userId = _requireUserId();
    final previousRecords = List<Map<String, dynamic>>.of(_records);
    final previousAggregatedStudyMinutes = _aggregatedStudyMinutes;
    final index = _records.indexWhere((record) => record['eventId'] == eventId);
    final previousRevision = index < 0
        ? 0
        : (_records[index]['revision'] as num?)?.toInt() ?? 0;
    final record = {
      'eventId': eventId,
      'table': table,
      'onConflict': onConflict,
      'payload': payload,
      'pending': true,
      'revision': previousRevision + 1,
    };
    if (table == 'study_sessions') _aggregatedStudyMinutes = null;
    if (dependencyId != null) record['dependencyId'] = dependencyId;
    if (index >= 0) {
      _records.removeAt(index);
      if (dependencyId != null && table == 'study_sessions') {
        final lastDependentIndex = _records.lastIndexWhere(
          (existing) => existing['dependencyId'] == dependencyId,
        );
        if (lastDependentIndex >= 0) {
          _records.insert(lastDependentIndex + 1, record);
        } else {
          _records.add(record);
        }
      } else {
        _records.insert(index, record);
      }
    } else if (insertBeforeDependency != null) {
      final dependentIndex = _records.indexWhere(
        (existing) => existing['dependencyId'] == insertBeforeDependency,
      );
      if (dependentIndex < 0) {
        _records.add(record);
      } else {
        _records.insert(dependentIndex, record);
      }
    } else {
      _records.add(record);
    }
    try {
      await _persistRecords(userId);
    } catch (_) {
      _records = previousRecords;
      _aggregatedStudyMinutes = previousAggregatedStudyMinutes;
      rethrow;
    }
    notifyListeners();
    if (startSync) unawaited(syncPending());
  }

  void _restoreGoal(String key, int? previousGoal) {
    if (previousGoal == null) {
      _dailyGoals.remove(key);
    } else {
      _dailyGoals[key] = previousGoal;
    }
  }

  Future<void> _persistRecords(String userId) async {
    final preferences = await _preferencesProvider();
    final persisted = await preferences.setString(
      _recordsKey(userId),
      jsonEncode(_records),
    );
    if (!persisted) {
      throw StateError('Không thể lưu hàng đợi đồng bộ học tập trên thiết bị.');
    }
  }

  Future<void> _persistGoals(String userId) async {
    final preferences = await _preferencesProvider();
    final persisted = await preferences.setString(
      _goalsKey(userId),
      jsonEncode(_dailyGoals),
    );
    if (!persisted) {
      throw StateError('Không thể lưu mục tiêu học tập trên thiết bị.');
    }
  }

  StudyActivityInterval _toInterval(Map row) {
    final clientEventId =
        row['client_event_id'] as String? ?? 'remote:${row['id']}';
    return StudyActivityInterval(
      clientEventId: clientEventId,
      activityType: row['activity_type'] as String? ?? '',
      startedAt: DateTime.parse(row['started_at'] as String).toLocal(),
      endedAt: DateTime.parse(row['ended_at'] as String).toLocal(),
      subject: row['subject'] as String?,
    );
  }

  String _requireUserId([SupabaseClient? client]) {
    final activeUserId =
        client?.auth.currentUser?.id ?? _currentUserIdProvider();
    if (activeUserId == null || activeUserId != _userId) {
      throw StateError('Vui lòng đăng nhập để đồng bộ dữ liệu học tập.');
    }
    return activeUserId;
  }

  static Future<void> _upsertWithSupabase(
    String table,
    Map<String, dynamic> payload,
    String onConflict,
  ) async {
    await Supabase.instance.client
        .from(table)
        .upsert(payload, onConflict: onConflict);
  }

  static DateTime _parseDate(String value) {
    final parsed = DateTime.parse(value);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _recordsKey(String userId) =>
      'vstudy.study_activity_records.$userId';
  static String _goalsKey(String userId) => 'vstudy.daily_goals.$userId';

  static String _newEventId() {
    final random = Random.secure();
    final value =
        '${DateTime.now().microsecondsSinceEpoch}-'
        '${List<int>.generate(16, (_) => random.nextInt(256)).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join()}';
    return value;
  }

  static String newClientEventId() => _newEventId();

  static String newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }
}
