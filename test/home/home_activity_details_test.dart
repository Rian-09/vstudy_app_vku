import 'package:flutter_application_1/features/progress/data/models/stats_models.dart';
import 'package:flutter_application_1/features/progress/domain/services/foreground_activity_aggregator.dart';
import 'package:flutter_application_1/features/progress/presentation/screens/activity_duration_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows total and non-overlapping activity breakdown', (
    tester,
  ) async {
    final result = ForegroundActivityResult(
      totalForegroundSeconds: 3661,
      breakdown: const [
        ActivityDuration(activityType: 'read', durationSeconds: 60),
        ActivityDuration(activityType: 'quiz', durationSeconds: 61),
        ActivityDuration(activityType: 'ai', durationSeconds: 120),
        ActivityDuration(activityType: 'other', durationSeconds: 3420),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ActivityDurationBreakdown(result: result)),
      ),
    );

    expect(find.text('1 giờ 1 phút 1 giây'), findsOneWidget);
    expect(find.text('Đọc tài liệu'), findsOneWidget);
    expect(find.text('Làm quiz'), findsOneWidget);
    expect(find.text('Hỏi đáp / tóm tắt với AI'), findsOneWidget);
    expect(find.text('Hoạt động khác'), findsOneWidget);
    expect(find.text('1 phút 0 giây'), findsOneWidget);
  });

  testWidgets('shows empty and retryable error states', (tester) async {
    var retries = 0;
    const empty = ForegroundActivityResult(
      totalForegroundSeconds: 0,
      breakdown: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ActivityDurationBreakdown(result: empty)),
      ),
    );
    expect(find.text('Chưa có dữ liệu hoạt động trong ngày.'), findsOneWidget);
    expect(find.text('0 giây'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActivityDurationBreakdown(
            result: empty,
            hasError: true,
            onRetry: () => retries++,
          ),
        ),
      ),
    );
    expect(find.text('Không thể tải dữ liệu hoạt động.'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(retries, 1);
  });
}
