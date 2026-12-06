import 'package:blumark/features/student/presentation/widgets/student_bottom_navigation.dart';
import 'package:blumark/features/teacher/presentation/widgets/teacher_bottom_navigation.dart';
import 'package:blumark/core/theme/student_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'student navigation fits a compact phone with dark mode and large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: studentTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: StudentBottomNavigation(
              index: 2,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Bluetooth is the central student action and opens index 2', (
    tester,
  ) async {
    var selectedIndex = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: StudentBottomNavigation(
            index: selectedIndex,
            onChanged: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    expect(find.text('Materials'), findsNothing);
    await tester.tap(find.text('Nearby'));
    expect(selectedIndex, 2);
  });

  testWidgets('teacher Attendance destination opens its attendance route', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/teacher',
      routes: [
        GoRoute(
          path: '/teacher',
          builder: (context, state) => Scaffold(
            body: const Text('Teacher home'),
            bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 0),
          ),
        ),
        GoRoute(
          path: '/teacher/attendance',
          builder: (context, state) =>
              const Scaffold(body: Text('Attendance entry')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();

    expect(find.text('Attendance entry'), findsOneWidget);
  });
}
