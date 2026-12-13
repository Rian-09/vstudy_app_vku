import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/documents/data/repositories/progress_repository.dart';

void main() {
  group('offline reading progress conflict resolution', () {
    final storedAt = DateTime.utc(2026, 11, 23, 10);

    test('a newer device timestamp wins', () {
      expect(
        incomingProgressWins(
          incomingTimestamp: storedAt.add(const Duration(seconds: 1)),
          incomingPage: 2,
          storedTimestamp: storedAt,
          storedPage: 8,
        ),
        isTrue,
      );
    });

    test(
      'equal timestamps keep the larger page and exact ties stay stored',
      () {
        expect(
          incomingProgressWins(
            incomingTimestamp: storedAt,
            incomingPage: 9,
            storedTimestamp: storedAt,
            storedPage: 8,
          ),
          isTrue,
        );
        expect(
          incomingProgressWins(
            incomingTimestamp: storedAt,
            incomingPage: 8,
            storedTimestamp: storedAt,
            storedPage: 8,
          ),
          isFalse,
        );
        expect(
          incomingProgressWins(
            incomingTimestamp: storedAt,
            incomingPage: 7,
            storedTimestamp: storedAt,
            storedPage: 8,
          ),
          isFalse,
        );
      },
    );

    test('timestamps more than five minutes ahead clamp to server now', () {
      final serverNow = DateTime.utc(2026, 11, 23, 10, 0);
      expect(
        clampProgressTimestamp(
          serverNow.add(const Duration(minutes: 5, seconds: 1)),
          serverNow,
        ),
        serverNow,
      );
      expect(
        clampProgressTimestamp(
          serverNow.add(const Duration(minutes: 5)),
          serverNow,
        ),
        serverNow.add(const Duration(minutes: 5)),
      );
    });

    test('page values are nonnegative and clamp to the known total', () {
      expect(normalizeCurrentPage(currentPage: 14, totalPages: 10), 10);
      expect(
        () => normalizeCurrentPage(currentPage: -1, totalPages: 10),
        throwsArgumentError,
      );
      expect(normalizeCurrentPage(currentPage: 14, totalPages: 0), 14);
    });
  });
}
