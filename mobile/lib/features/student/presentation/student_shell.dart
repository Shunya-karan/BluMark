import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../attendance/screens/attendance_screen.dart';
import '../dashboard/screens/student_dashboard_screen.dart';
import '../profile/screens/student_profile_screen.dart';
import '../attendance/screens/student_nearby_sessions_screen.dart';
import '../timetable/screens/timetable_screen.dart';
import 'widgets/student_bottom_navigation.dart';

class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({super.key});
  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  var _index = 0;
  void _select(int index) => setState(() => _index = index);
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _index,
      children: [
        StudentDashboardScreen(onTab: _select),
        AttendanceScreen(onNavigateToNearby: () => _select(2)),
        const StudentNearbySessionsScreen(embedded: true),
        const TimetableScreen(),
        const StudentProfileScreen(),
      ],
    ),
    bottomNavigationBar: StudentBottomNavigation(
      index: _index,
      onChanged: _select,
    ),
  );
}
