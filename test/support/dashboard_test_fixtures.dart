import 'package:flutter_application_1/features/progress/data/models/study_activity_interval.dart';

class DashboardIntervalFixture {
  const DashboardIntervalFixture({
    required this.ownerId,
    required this.interval,
  });

  final String ownerId;
  final StudyActivityInterval interval;

  Map<String, Object?> toRow() => {
    'owner_id': ownerId,
    'client_event_id': interval.clientEventId,
    'activity_type': interval.activityType,
    'started_at': interval.startedAt.toIso8601String(),
    'ended_at': interval.endedAt.toIso8601String(),
  };
}

class DashboardPagedFixtureSource {
  DashboardPagedFixtureSource(Iterable<DashboardIntervalFixture> fixtures)
    : _rows = fixtures.map((fixture) => fixture.toRow()).toList();

  final List<Map<String, Object?>> _rows;
  final pageRequests = <({String ownerId, int from, int to})>[];

  Future<List<Map<String, Object?>>> fetchPage({
    required String ownerId,
    required int from,
    required int to,
  }) async {
    pageRequests.add((ownerId: ownerId, from: from, to: to));
    final ownerRows = _rows.where((row) => row['owner_id'] == ownerId);
    return ownerRows.skip(from).take(to - from + 1).toList(growable: false);
  }
}
