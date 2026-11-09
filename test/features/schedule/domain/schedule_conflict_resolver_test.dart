import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/domain/entities/schedule_conflict_resolver.dart';

void main() {
  test('prefers the newest local schedule update', () {
    final local = DateTime.utc(2026, 11, 9, 12);
    final remote = DateTime.utc(2026, 11, 9, 11);

    expect(
      localScheduleChangeWins(localUpdatedAt: local, remoteUpdatedAt: remote),
      isTrue,
    );
  });

  test('prefers a newer remote schedule update', () {
    final local = DateTime.utc(2026, 11, 9, 11);
    final remote = DateTime.utc(2026, 11, 9, 12);

    expect(
      localScheduleChangeWins(localUpdatedAt: local, remoteUpdatedAt: remote),
      isFalse,
    );
  });

  test('keeps local update when timestamps are equal', () {
    final timestamp = DateTime.utc(2026, 11, 9, 12);

    expect(
      localScheduleChangeWins(
        localUpdatedAt: timestamp,
        remoteUpdatedAt: timestamp,
      ),
      isTrue,
    );
  });
}
