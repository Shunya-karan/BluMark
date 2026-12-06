import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/attendance_summary_card.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/quick_actions.dart';
import '../widgets/recent_notifications_card.dart';
import '../widgets/today_timetable_card.dart';

class StudentDashboardScreen extends ConsumerWidget {
  const StudentDashboardScreen({super.key, required this.onTab});
  final ValueChanged<int> onTab;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final unread = ref.watch(unreadNotificationsProvider).asData?.value;
    return StudentAsyncPage(
      value: ref.watch(studentDashboardProvider),
      onRefresh: () async {
        ref.invalidate(unreadNotificationsProvider);
        ref.invalidate(studentDashboardProvider);
      },
      builder: (data) {
        final profile = studentMap(data['profile']);
        final notifications = studentMaps(data['latestNotifications']);
        final upcoming = studentMaps(data['upcomingTimetable']);
        final now = DateTime.now();
        final today = upcoming.where((slot) {
          final starts = DateTime.tryParse(
            studentString(slot['nextOccurrence']),
          );
          return DateUtils.isSameDay(starts?.toLocal(), now);
        }).toList();
        final institution = studentMap(data['institution']);
        final schoolClass = studentMap(
          studentMap(data['enrollment'])['schoolClass'],
        );
        return StudentPage(
          title: 'BluMark Student',
          actions: [
            IconButton(
              tooltip: unread != null && unread > 0
                  ? 'Notifications, $unread unread'
                  : 'Notifications',
              onPressed: () => context.push('/student/notifications'),
              icon: Badge(
                isLabelVisible: unread != null
                    ? unread > 0
                    : notifications.any((item) => item['readAt'] == null),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Profile',
              onPressed: () => onTab(4),
              icon: const Icon(Icons.account_circle_outlined),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardHeader(
                details: [
                  studentString(institution['name']),
                  studentString(schoolClass['name']),
                  if (schoolClass['semester'] != null)
                    'Semester ${schoolClass['semester']}',
                ].where((label) => label.isNotEmpty).join(' · '),
                name: studentString(
                  profile['fullName'],
                  user?.fullName ?? 'Student',
                ),
              ),
              const SizedBox(height: 20),
              AttendanceSummaryCard(
                attendance: studentMap(data['attendance']),
                onDetails: () => onTab(1),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.bluetooth_searching),
                  label: const Text('Mark attendance'),
                  onPressed: () => onTab(2),
                ),
              ),
              const Text('Find nearby Bluetooth attendance sessions.'),
              const SizedBox(height: 24),
              const StudentSectionTitle(title: 'Quick actions'),
              QuickActions(onTab: onTab),
              const SizedBox(height: 24),
              StudentSectionTitle(
                title: today.isEmpty
                    ? 'Upcoming classes'
                    : 'Today’s upcoming classes',
                action: 'View timetable',
                onTap: () => onTab(3),
              ),
              if (upcoming.isEmpty)
                const StudentEmptyCard(
                  icon: Icons.event_available_outlined,
                  title: 'No classes scheduled',
                  message:
                      'There are no upcoming timetable slots assigned to you.',
                )
              else
                ...(today.isEmpty ? upcoming : today)
                    .take(3)
                    .map((item) => TodayTimetableCard(slot: item)),
              const SizedBox(height: 24),
              StudentSectionTitle(
                title: 'Recent notifications',
                action: 'View all',
                onTap: () => context.push('/student/notifications'),
              ),
              if (notifications.isEmpty)
                const StudentEmptyCard(
                  icon: Icons.notifications_none_rounded,
                  title: 'You’re all caught up',
                  message: 'New institution updates will appear here.',
                )
              else
                ...notifications
                    .take(3)
                    .map((item) => RecentNotificationsCard(notification: item)),
            ],
          ),
        );
      },
    );
  }
}
