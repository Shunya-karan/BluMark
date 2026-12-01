import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/student_providers.dart';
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final data = await ref.read(deviceProvider.future);
        if (!mounted || data['activeDevice'] != null || data['pendingDevice'] != null) return;
        final register = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
          title: const Text('Register your attendance device'),
          content: const Text('Register the device you intend to use for marking attendance. A replacement needs administrator approval.'),
          actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Register device'))],
        ));
        if (register == true && mounted) context.push('/student/device');
      } catch (_) { /* The device screen provides a retry when connectivity returns. */ }
    });
  }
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
