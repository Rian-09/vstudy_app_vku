import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/core/presentation/screens/home/home_widgets.dart';

void main() {
  Widget buildCard({
    required int completedMinutes,
    required int goalMinutes,
    bool hasGoal = true,
  }) => MaterialApp(
    home: Scaffold(
      body: StudyProgressCard(
        completedMinutes: completedMinutes,
        goalMinutes: goalMinutes,
        hasGoal: hasGoal,
        onQuizTap: () {},
      ),
    ),
  );

  testWidgets('circle percentage matches completed study minutes', (
    tester,
  ) async {
    await tester.pumpWidget(buildCard(completedMinutes: 1, goalMinutes: 120));

    expect(find.text('1%'), findsOneWidget);
    expect(find.text('1/120 phút'), findsOneWidget);
  });

  testWidgets('circle progress is capped and empty when no goal is set', (
    tester,
  ) async {
    await tester.pumpWidget(buildCard(completedMinutes: 150, goalMinutes: 120));

    expect(find.text('100%'), findsOneWidget);

    await tester.pumpWidget(
      buildCard(completedMinutes: 90, goalMinutes: 120, hasGoal: false),
    );
    expect(find.text('-'), findsOneWidget);
  });
}
