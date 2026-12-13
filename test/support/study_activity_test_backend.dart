import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/features/progress/data/datasources/study_activity_sync_service.dart';

class StudyActivityTestBackend {
  String userId = 'user-1';
  bool online = false;
  final requests = <({String table, Map<String, dynamic> payload})>[];
  final remoteRows = <String, Map<String, dynamic>>{};

  StudyActivitySyncService createService({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) => StudyActivitySyncService.forTesting(
    currentUserId: () => userId,
    upsert: _upsert,
    connectivityChanges: () => const Stream<List<ConnectivityResult>>.empty(),
    preferencesProvider: preferencesProvider,
  );

  Future<void> _upsert(
    String table,
    Map<String, dynamic> payload,
    String onConflict,
  ) async {
    requests.add((table: table, payload: Map.of(payload)));
    if (!online) throw StateError('offline');
    final conflictValues = onConflict
        .split(',')
        .map((field) => payload[field])
        .toList();
    final key = '$table:${jsonEncode(conflictValues)}';
    remoteRows[key] = Map.of(payload);
  }

  List<Map<String, dynamic>> rowsFor(String table) => remoteRows.entries
      .where((entry) => entry.key.startsWith('$table:'))
      .map((entry) => entry.value)
      .toList(growable: false);
}

Future<void> initializeStudyActivityPreferences() async {
  SharedPreferences.setMockInitialValues({});
}

Future<void> waitForCondition(bool Function() condition) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Condition was not met before the timeout.');
}
