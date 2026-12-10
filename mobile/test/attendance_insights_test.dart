import 'package:blumark/core/theme/student_theme.dart';
import 'package:blumark/features/student/attendance/screens/attendance_insights_screen.dart';
import 'package:blumark/features/student/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens subject trends and applies the practical filter', (
    tester,
  ) async {
    String? fetchedKind;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          attendanceInsightsProvider.overrideWith(
            (ref) async => {
              'policy': {'targetSource': 'INSTITUTION', 'targetPercent': 80},
              'overall': {
                'attendancePercentage': 70,
                'attendedSessions': 7,
                'totalSessions': 10,
              },
              'subjects': [
                {
                  'subjectId': 'math',
                  'subjectName': 'Mathematics',
                  'risk': 'CRITICAL',
                  'attendancePercentage': 70,
                  'presentSessions': 7,
                  'totalSessions': 10,
                },
              ],
            },
          ),
          attendanceInsightDetailProvider.overrideWith((ref, key) async {
            fetchedKind = key.kind;
            return {
              'subject': {'name': 'Mathematics', 'code': 'MATH'},
              'targetPercent': 85,
              'attendancePercentage': 70,
              'risk': 'CRITICAL',
              'requiredSessions': 10,
              'attendedSessions': 7,
              'missedSessions': 3,
              'safeAbsences': 0,
              'afterAttending': 72.73,
              'afterMissing': 63.64,
              'kinds': ['LECTURE', 'PRACTICAL'],
              'trend': [
                {
                  'month': '2026-11',
                  'percentage': 60,
                  'attended': 3,
                  'total': 5,
                },
                {
                  'month': '2026-12',
                  'percentage': 80,
                  'attended': 4,
                  'total': 5,
                },
              ],
            };
          }),
        ],
        child: MaterialApp(
          theme: studentTheme(Brightness.dark),
          home: const AttendanceInsightsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final subject = find.text('Mathematics');
    await tester.ensureVisible(subject);
    await tester.tap(subject);
    await tester.pumpAndSettle();
    expect(find.textContaining('Target 85%'), findsOneWidget);
    expect(find.text('Monthly attendance trend'), findsOneWidget);

    await tester.tap(find.text('All types'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practical').last);
    await tester.pumpAndSettle();
    expect(fetchedKind, 'PRACTICAL');
    expect(tester.takeException(), isNull);
  });
}
