import 'package:blumark/features/teacher/dashboard/widgets/teacher_quick_actions.dart';
import 'package:blumark/features/teacher/dashboard/widgets/teacher_summary_card.dart';
import 'package:blumark/features/teacher/dashboard/widgets/today_classes_card.dart';
import 'package:blumark/features/teacher/presentation/widgets/teacher_bottom_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final scale in [1.0, 1.6]) {
    testWidgets('Teacher dashboard fits a 320px phone at text scale $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 0),
            body: ListView(
              padding: const EdgeInsets.all(12),
              children: const [
                TeacherQuickActions(),
                TeacherSummaryCard(data: {'totalStudents': 12345}),
                TodayClassesCard(
                  data: {
                    'schedule': [
                      {
                        'subject': {'name': 'Computer Science'},
                        'room': 'Engineering building, second floor',
                        'startTime': '09:00',
                        'endTime': '10:00',
                      },
                    ],
                  },
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byTooltip('Attendance'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Engineering building, second floor'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
