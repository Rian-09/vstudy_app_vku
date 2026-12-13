import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/core/presentation/screens/home/home_data.dart';
import 'package:flutter_application_1/core/presentation/screens/home/home_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows an empty-state message when the schedule has no items', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UpcomingDeadlines(
            items: const [],
            onSeeAllTap: () {},
            emptyMessage: 'Không tải được lịch. Vui lòng thử lại.',
          ),
        ),
      ),
    );

    expect(find.text('Không tải được lịch. Vui lòng thử lại.'), findsOneWidget);
    expect(find.text('Xem thêm'), findsNothing);
  });

  testWidgets('opens the full schedule when see-all is tapped', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UpcomingDeadlines(
            items: const [
              DeadlineItem(
                title: 'Lịch học sắp tới',
                schedule: 'Hôm nay 09:00 - 10:00',
                tag: 'Lịch học',
                remaining: 'Còn 1h',
                color: Color(0xFF1F2A44),
                tagColor: Color(0xFF731647),
                remainingColor: Color(0xB31F2A44),
              ),
            ],
            onSeeAllTap: () => opened++,
            emptyMessage: 'Chưa có lịch sắp đến.',
          ),
        ),
      ),
    );
    await tester.tap(find.text('Xem thêm'));
    expect(opened, 1);
  });
}
