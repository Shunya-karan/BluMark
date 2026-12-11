import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/student_theme.dart';
import '../../../../core/widgets/navigation_drawer_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../providers/student_providers.dart';
import 'student_ui.dart';

typedef _MenuItem = ({String title, IconData icon, Object destination});

class StudentNavigationDrawer extends ConsumerWidget {
  const StudentNavigationDrawer({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
  });

  final int activeTab;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final account = ref.watch(authProvider).user;
    final profile = ref.watch(profileProvider).asData?.value;
    final institution = studentMap(profile?['institution']);
    final enrollments = studentMaps(profile?['enrollments']);
    final schoolClass = studentMap(enrollments.firstOrNull?['schoolClass']);
    final name = studentDisplayName(
      studentString(
        profile?['fullName'],
        studentString(account?.fullName, 'Student'),
      ),
    );
    final school = studentString(
      institution['shortName'],
      studentString(
        institution['name'],
        studentString(account?.institutionName),
      ),
    );
    final semester = schoolClass['semester'];
    final classDetails = [
      studentDisplayName(studentString(schoolClass['name'])),
      if (semester != null) 'Semester $semester',
    ].where((detail) => detail.isNotEmpty).join(' · ');
    final avatarUrl = studentString(
      profile?['avatarUrl'] ?? profile?['profileImageUrl'],
    );
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();

    void selectTab(int index) {
      Navigator.of(context).pop();
      if (index != activeTab) onSelectTab(index);
    }

    final sections =
        <({String title, Color tint, Color accent, List<_MenuItem> items})>[
          (
            title: 'Academics',
            tint: palette.lightBlue,
            accent: palette.blueAccent,
            items: const [
              (title: 'Home', icon: Icons.home_outlined, destination: 0),
              (
                title: 'Timetable',
                icon: Icons.calendar_month_outlined,
                destination: 3,
              ),
              (
                title: 'My subjects',
                icon: Icons.menu_book_outlined,
                destination: '/student/subjects',
              ),
              (
                title: 'Study materials',
                icon: Icons.folder_outlined,
                destination: '/student/materials',
              ),
            ],
          ),
          (
            title: 'Attendance',
            tint: palette.lightTeal,
            accent: palette.primary,
            items: const [
              (
                title: 'Attendance history',
                icon: Icons.fact_check_outlined,
                destination: 1,
              ),
              (
                title: 'Scan nearby sessions',
                icon: Icons.bluetooth_searching_rounded,
                destination: 2,
              ),
              (
                title: 'Attendance insights',
                icon: Icons.insights_outlined,
                destination: '/student/attendance/insights',
              ),
              (
                title: 'Correction requests',
                icon: Icons.edit_calendar_outlined,
                destination: '/student/attendance/correction-requests',
              ),
              (
                title: 'Request a correction',
                icon: Icons.post_add_rounded,
                destination: '/student/attendance/correction-candidates',
              ),
            ],
          ),
          (
            title: 'Account & support',
            tint: palette.lavender,
            accent: palette.indigoAccent,
            items: const [
              (
                title: 'My Fees',
                icon: Icons.receipt_long_outlined,
                destination: '/student/fees',
              ),
              (
                title: 'Notifications',
                icon: Icons.notifications_outlined,
                destination: '/student/notifications',
              ),
              (
                title: 'Edit profile',
                icon: Icons.edit_outlined,
                destination: '/student/profile/edit',
              ),
              (
                title: 'Registered device',
                icon: Icons.phone_android_outlined,
                destination: '/student/device',
              ),
              (
                title: 'Settings',
                icon: Icons.settings_outlined,
                destination: '/student/settings',
              ),
              (
                title: 'Change password',
                icon: Icons.lock_outline_rounded,
                destination: '/student/settings/password',
              ),
              (
                title: 'Help & support',
                icon: Icons.help_outline_rounded,
                destination: '/student/help',
              ),
            ],
          ),
        ];

    return Drawer(
      width: math.min(370, MediaQuery.sizeOf(context).width * 0.89),
      semanticLabel: 'Student menu',
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Student menu',
                    style: StudentTypography.sectionHeading.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close menu',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Scaffold.of(context).closeEndDrawer(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            NavigationDrawerProfile(
              name: name,
              nameStyle: StudentTypography.sectionHeading,
              detailStyle: StudentTypography.secondaryInfo,
              details: [classDetails, school],
              gradient: palette.actionGradient,
              onViewProfile: () => selectTab(4),
              avatar: CircleAvatar(
                radius: 23,
                backgroundColor: const Color(0xFFD9F3F0),
                foregroundColor: const Color(0xFF075451),
                foregroundImage: avatarUrl.isEmpty
                    ? null
                    : NetworkImage(avatarUrl),
                onForegroundImageError: avatarUrl.isEmpty ? null : (_, _) {},
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(initials, style: StudentTypography.cardTitle),
                  ),
                ),
              ),
            ),
            for (final section in sections) ...[
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: Semantics(
                  header: true,
                  child: Text(
                    section.title,
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              for (final item in section.items)
                ListTile(
                  selected: activeTab == item.destination,
                  selectedTileColor: palette.active,
                  selectedColor: palette.primary,
                  textColor: palette.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minTileHeight: 48,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: DecoratedBox(
                    decoration: BoxDecoration(
                      color: section.tint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(item.icon, color: section.accent, size: 18),
                    ),
                  ),
                  title: Text(
                    item.title,
                    style: StudentTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: activeTab == item.destination
                      ? const Icon(Icons.check_rounded, size: 18)
                      : null,
                  onTap: () {
                    switch (item.destination) {
                      case final int tab:
                        selectTab(tab);
                      case final String path:
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push<void>(path);
                    }
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
