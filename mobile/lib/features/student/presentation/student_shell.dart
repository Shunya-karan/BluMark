import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../attendance/screens/attendance_screen.dart';
import '../dashboard/screens/student_dashboard_screen.dart';
import '../profile/screens/student_profile_screen.dart';
import '../attendance/screens/student_nearby_sessions_screen.dart';
import '../timetable/screens/timetable_screen.dart';
import 'widgets/student_bottom_navigation.dart';
import 'widgets/student_navigation_drawer.dart';

class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({super.key});
  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  var _index = 0;
  var _nearbyOpened = false;
  void _select(int index) => setState(() {
    _index = index;
    if (index == 2) _nearbyOpened = true;
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _index,
      children: [
        StudentDashboardScreen(onTab: _select),
        AttendanceScreen(onNavigateToNearby: () => _select(2)),
        if (_nearbyOpened)
          const StudentNearbySessionsScreen(embedded: true)
        else
          const SizedBox.shrink(),
        const TimetableScreen(),
        const StudentProfileScreen(),
      ],
    ),
    endDrawer: StudentNavigationDrawer(activeTab: _index, onSelectTab: _select),
    bottomNavigationBar: StudentBottomNavigation(
      index: _index,
      onChanged: _select,
    ),
  );
}
