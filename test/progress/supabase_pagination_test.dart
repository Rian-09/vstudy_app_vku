import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/progress/data/datasources/supabase_pagination.dart';

void main() {
  test(
    'fetches all rows in stable page ranges until the last partial page',
    () async {
      final source = List<int>.generate(7, (index) => index);
      final ranges = <List<int>>[];

      final rows = await fetchAllPages<int>(
        pageSize: 3,
        fetchPage: (from, to) async {
          ranges.add([from, to]);
          return source.skip(from).take(to - from + 1).toList();
        },
      );

      expect(rows, source);
      expect(ranges, [
        [0, 2],
        [3, 5],
        [6, 8],
      ]);
    },
  );

  test('rejects a non-positive page size', () async {
    await expectLater(
      fetchAllPages<int>(pageSize: 0, fetchPage: (_, _) async => const []),
      throwsArgumentError,
    );
  });
}
