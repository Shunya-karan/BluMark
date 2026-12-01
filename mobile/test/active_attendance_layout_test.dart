import 'package:blumark/features/teacher/attendance/screens/active_attendance_screen.dart';
import 'package:blumark/features/teacher/providers/teacher_providers.dart';
import 'package:flutter/material.dart';
import 'package:blumark/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('active session renders roster on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: '/active/test',
      routes: [
        GoRoute(
          path: '/active/:sessionId',
          builder: (_, state) => const ActiveAttendanceScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherSessionRosterProvider('test').overrideWith(
            (ref) async => {
              'session': {
                'status': 'ACTIVE',
                'sessionCode': 'THIRDYEARCOMPUTERSCIENCE-AI-335-0441',
                'startsAt': '2026-12-01T08:00:00Z',
                'expiresAt': '2027-12-01T09:00:00Z',
                'classSubject': {
                  'subject': {'name': 'Computer Science'},
                  'schoolClass': {'name': 'FYCS', 'division': 'A'},
                },
              },
              'roster': [
                {
                  'student': {'id': '1', 'fullName': 'Test Student'},
                  'attendance': {'status': 'UNMARKED'},
                },
              ],
            },
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Attendance'), findsOneWidget);
    expect(find.text('Save Attendance'), findsOneWidget);
    expect(find.text('FYCS (A) • Computer Science'), findsOneWidget);
    expect(find.text('THIRDYEARCOMPUTERSCIENCE-AI-335-0441'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Test Student'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Test Student'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
