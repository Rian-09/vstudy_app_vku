import 'package:flutter_application_1/features/progress/presentation/screens/study_stats_screen.dart';
import 'package:flutter_application_1/features/progress/presentation/screens/subject_stats_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('statistics keeps its period layout and states empty real data', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StudyStatsScreen())),
    );

    expect(find.text('Thống kê học tập'), findsOneWidget);
    expect(find.text('Tuần'), findsOneWidget);
    expect(find.text('Tháng'), findsOneWidget);
    expect(find.text('Học kỳ'), findsOneWidget);
    await tester.tap(find.text('Học kỳ'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có dữ liệu theo tuần.'), findsOneWidget);
  });

  testWidgets('subject statistics has an explicit no-data state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SubjectStatsScreen())),
    );

    expect(find.text('Theo môn học'), findsOneWidget);
    expect(find.text('Chưa có dữ liệu thống kê theo môn.'), findsOneWidget);
    expect(find.text('Xem lộ trình ôn thi'), findsOneWidget);
  });
}
