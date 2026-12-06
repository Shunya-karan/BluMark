import 'package:blumark/features/teacher/attendance/screens/active_attendance_screen.dart';
import 'package:blumark/features/teacher/providers/teacher_providers.dart';
import 'package:blumark/features/teacher/data/teacher_repository.dart';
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
    final absent = find.widgetWithText(FilledButton, 'A');
    await Scrollable.ensureVisible(tester.element(absent), alignment: 0.5);
    await tester.pump();
    await tester.tap(absent);
    await tester.pump();
    expect(find.widgetWithText(FilledButton, 'P'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'P'));
    await tester.pump();
    expect(absent, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Save and end pops only after both operations succeed', (
    tester,
  ) async {
    final repository = _AttendanceRepository();
    final router = GoRouter(
      initialLocation: '/history',
      routes: [
        GoRoute(
          path: '/history',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/active/test'),
              child: const Text('History list'),
            ),
          ),
        ),
        GoRoute(
          path: '/active/:sessionId',
          builder: (_, _) => const ActiveAttendanceScreen(fromHistory: true),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teacherRepositoryProvider.overrideWithValue(repository),
          teacherSessionRosterProvider('test').overrideWith(
            (ref) async => {
              'session': {'status': 'ACTIVE', 'rosterCaptured': true},
              'roster': [
                {
                  'student': {'id': 'student', 'fullName': 'Test Student'},
                  'attendance': {
                    'status': repository.operations.contains('save')
                        ? 'ABSENT'
                        : 'PRESENT',
                    'id': 'record',
                  },
                },
              ],
            },
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('History list'));
    await tester.pumpAndSettle();

    final present = find.widgetWithText(FilledButton, 'P');
    await tester.scrollUntilVisible(
      present,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(present);
    await tester.pump();
    await tester.tap(find.text('Save Attendance'));
    await tester.pumpAndSettle();
    expect(find.text('End Session'), findsOneWidget);
    expect(repository.operations, ['save']);

    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    expect(find.textContaining('marked absent automatically'), findsOneWidget);
    await tester.tap(find.text('Save and end'));
    await tester.pumpAndSettle();

    expect(repository.operations, ['save', 'end']);
    expect(find.text('History list'), findsOneWidget);
    expect(find.text('End Session'), findsNothing);
  });
}

class _AttendanceRepository extends Fake implements TeacherRepository {
  final operations = <String>[];

  @override
  Future<Map<String, dynamic>> bulkUpdateAttendance({
    required String sessionId,
    required List<Map<String, dynamic>> records,
  }) async {
    operations.add('save');
    return {
      'records': [
        for (final record in records)
          {
            'id': record['recordId'],
            'status': record['status'],
            'student': {'id': 'student'},
          },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> endAttendanceSession(String sessionId) async {
    operations.add('end');
    return {};
  }
}
