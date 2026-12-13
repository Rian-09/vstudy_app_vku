import 'package:flutter_application_1/features/progress/data/datasources/supabase_pagination.dart';
import 'package:flutter_application_1/features/progress/data/models/study_activity_interval.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dashboard_test_fixtures.dart';

void main() {
  test('fixture paging is bounded to the requested owner', () async {
    final start = DateTime(2026, 12, 11, 9);
    final source = DashboardPagedFixtureSource([
      for (var index = 0; index < 5; index++)
        DashboardIntervalFixture(
          ownerId: index.isEven ? 'user-a' : 'user-b',
          interval: StudyActivityInterval(
            clientEventId: 'event-$index',
            activityType: 'read',
            startedAt: start.add(Duration(minutes: index)),
            endedAt: start.add(Duration(minutes: index + 1)),
          ),
        ),
    ]);

    final rows = await fetchAllPages<Map<String, Object?>>(
      pageSize: 1,
      fetchPage: (from, to) =>
          source.fetchPage(ownerId: 'user-a', from: from, to: to),
    );

    expect(rows.map((row) => row['owner_id']), everyElement('user-a'));
    expect(rows.map((row) => row['client_event_id']), [
      'event-0',
      'event-2',
      'event-4',
    ]);
    expect(source.pageRequests, hasLength(4));
  });
}
