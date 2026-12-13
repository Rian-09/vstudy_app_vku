import 'package:flutter_application_1/features/schedule/data/models/schedule_event_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('generates a UUID v4 for remotely persisted schedule events', () {
    final id = newScheduleEventId();

    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
  });
}
