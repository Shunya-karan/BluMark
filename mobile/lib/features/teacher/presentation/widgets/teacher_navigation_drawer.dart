import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/teacher_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../providers/teacher_providers.dart';
import 'teacher_ui.dart';

typedef _Destination = ({String title, IconData icon, String path});

const _profilePath = '/teacher/profile';

class TeacherNavigationDrawer extends ConsumerWidget {
  const TeacherNavigationDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final router = GoRouter.of(context);
    final currentPath = GoRouterState.of(context).uri.path;
    final account = ref.watch(authProvider).user;
    final data = ref.watch(teacherProfileProvider).asData?.value;
    final profile = teacherMap(data?['profile'] ?? data?['teacher'] ?? data);
    final institution = teacherMap(profile['institution']);
    final teacher = teacherMap(profile['teacherDetails']);
    final department = profile['department'] ?? teacher['department'];
    final name = teacherDisplayName(
      teacherString(
        profile['fullName'],
        teacherString(account?.fullName, 'Teacher'),
      ),
    );
    final institutionName = teacherString(
      institution['shortName'],
      teacherString(
        institution['name'],
        teacherString(account?.institutionName),
      ),
    );

    void open(String path, {bool primary = false}) {
      Navigator.of(context).pop();
      if (path == currentPath) return;
      if (primary) {
        router.go(path);
      } else {
        router.push<void>(path);
      }
    }

    final sections =
        <
          ({
            String title,
            Color tint,
            Color accent,
            bool primary,
            List<_Destination> items,
          })
        >[
          (
            title: 'Workspace',
            tint: palette.blueTint,
            accent: palette.deepOcean,
            primary: true,
            items: const [
              (title: 'Home', icon: Icons.home_outlined, path: '/teacher'),
              (
                title: 'Classes',
                icon: Icons.class_outlined,
                path: '/teacher/classes',
              ),
              (
                title: 'Timetable',
                icon: Icons.calendar_month_outlined,
                path: '/teacher/timetable',
              ),
            ],
          ),
          (
            title: 'Attendance',
            tint: palette.tealTint,
            accent: palette.deepOcean,
            primary: false,
            items: const [
              (
                title: 'Attendance overview',
                icon: Icons.fact_check_outlined,
                path: '/teacher/attendance',
              ),
              (
                title: 'Start a session',
                icon: Icons.bluetooth_searching_rounded,
                path: '/teacher/attendance/create',
              ),
              (
                title: 'Session history',
                icon: Icons.history_rounded,
                path: '/teacher/attendance/history',
              ),
              (
                title: 'Attendance risk',
                icon: Icons.monitor_heart_outlined,
                path: '/teacher/attendance/risk',
              ),
              (
                title: 'Correction requests',
                icon: Icons.edit_calendar_outlined,
                path: '/teacher/attendance/correction-requests',
              ),
              (
                title: 'Session recovery',
                icon: Icons.sync_rounded,
                path: '/teacher/attendance/recovery',
              ),
              (
                title: 'Reports',
                icon: Icons.insert_chart_outlined,
                path: '/teacher/attendance/reports',
              ),
            ],
          ),
          (
            title: 'Teaching resources',
            tint: palette.indigoTint,
            accent: palette.indigoAccent,
            primary: false,
            items: const [
              (
                title: 'Student directory',
                icon: Icons.groups_outlined,
                path: '/teacher/students',
              ),
              (
                title: 'Study materials',
                icon: Icons.folder_outlined,
                path: '/teacher/materials',
              ),
              (
                title: 'Upload material',
                icon: Icons.upload_file_outlined,
                path: '/teacher/materials/upload',
              ),
              (
                title: 'Notifications',
                icon: Icons.notifications_outlined,
                path: '/teacher/notifications',
              ),
            ],
          ),
          (
            title: 'Account & support',
            tint: palette.neutralTint,
            accent: palette.neutralAccent,
            primary: false,
            items: const [
              (
                title: 'Profile',
                icon: Icons.person_outline_rounded,
                path: _profilePath,
              ),
              (
                title: 'Edit profile',
                icon: Icons.edit_outlined,
                path: '/teacher/profile/edit',
              ),
              (
                title: 'Settings',
                icon: Icons.settings_outlined,
                path: '/teacher/settings',
              ),
              (
                title: 'Change password',
                icon: Icons.lock_outline_rounded,
                path: '/teacher/settings/password',
              ),
              (
                title: 'Help & support',
                icon: Icons.help_outline_rounded,
                path: '/teacher/help',
              ),
            ],
          ),
        ];

    return Drawer(
      width: math.min(370, MediaQuery.sizeOf(context).width * 0.89),
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      semanticLabel: 'Teacher menu',
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Teacher menu',
                    style: TeacherTypography.sectionHeading.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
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
            TeacherGradientCard(
              gradient: palette.actionGradient,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: TeacherAvatar(
                            name: name,
                            radius: 23,
                            backgroundColor: const Color(0xFFD9F3F0),
                            foregroundColor: const Color(0xFF075451),
                          ),
                        ),
                      ),
                      const Spacer(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Image.asset(
                          'assets/images/logo2.png',
                          width: 34,
                          height: 34,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: TeacherTypography.sectionHeading.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  for (final detail in [
                    teacherDisplayName(
                      department is Map
                          ? teacherString(department['name'])
                          : teacherString(department),
                    ),
                    institutionName,
                  ])
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TeacherTypography.supporting.copyWith(
                          color: Colors.white,
                        ),
                      ),
                  const SizedBox(height: 4),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    onPressed: () => open(_profilePath, primary: true),
                    child: const Text('View profile'),
                  ),
                ],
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
                    style: TeacherTypography.supporting.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              for (final item in section.items)
                ListTile(
                  selected: currentPath == item.path,
                  selectedTileColor: palette.active,
                  selectedColor: palette.deepOcean,
                  textColor: palette.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  minTileHeight: 48,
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
                    style: TeacherTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: currentPath == item.path
                      ? const Icon(Icons.check_rounded, size: 18)
                      : null,
                  onTap: () => open(
                    item.path,
                    primary:
                        section.primary ||
                        item.path == _profilePath ||
                        item.path == '/teacher/attendance',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
