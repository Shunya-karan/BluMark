import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/app_metadata_service.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_information_card.dart';

class StudentProfileScreen extends ConsumerWidget {
  const StudentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    return StudentAsyncPage(
      value: ref.watch(profileProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 5)),
      onRefresh: () async => ref.invalidate(profileProvider),
      builder: (data) {
        final institution = studentMap(data['institution']);
        final enrollments = studentMaps(data['enrollments']);
        final schoolClass = enrollments.isEmpty
            ? <String, dynamic>{}
            : studentMap(enrollments.first['schoolClass']);

        final rawName = studentString(data['fullName']);
        final formattedName = studentDisplayName(rawName);
        final studentNumber = studentString(data['studentNumber']);
        final className = studentDisplayName(studentString(schoolClass['name']));
        final semester = schoolClass['semester'] != null
            ? 'Semester ${schoolClass['semester']}'
            : '';
        final academicSummary = [
          className,
          semester,
        ].where((v) => v.isNotEmpty).join(' · ');
        final instShort = studentString(
          institution['shortName'] ?? institution['code'],
        );
        final instName = studentDisplayName(
          studentString(institution['name'], 'Not available'),
        );

        return StudentPage(
          title: 'Profile',
          subtitle: 'Account & academic details',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProfileHeader(
                name: formattedName.isEmpty ? 'Student' : formattedName,
                studentNumber: studentNumber,
                academicDetails: academicSummary,
                institutionShortName: instShort,
                avatarUrl: studentString(
                  data['avatarUrl'] ?? data['profileImageUrl'],
                ),
                onEdit: () => context.push('/student/profile/edit'),
              ),
              const SizedBox(height: 22),
              const StudentSectionTitle(title: 'Personal information'),
              ProfileInformationCard(
                items: [
                  ProfileInfoItem(
                    icon: Icons.person_outline_rounded,
                    label: 'Full name',
                    value: formattedName.isEmpty ? 'Not provided' : formattedName,
                  ),
                  ProfileInfoItem(
                    icon: Icons.mail_outline_rounded,
                    label: 'Email address',
                    value: studentString(data['email'], 'Not provided'),
                  ),
                  ProfileInfoItem(
                    icon: Icons.phone_outlined,
                    label: 'Phone number',
                    value: studentString(data['phone'], 'Not provided'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const StudentSectionTitle(title: 'Academic information'),
              ProfileInformationCard(
                items: [
                  ProfileInfoItem(
                    icon: Icons.account_balance_outlined,
                    label: 'Institution',
                    value: instName,
                  ),
                  ProfileInfoItem(
                    icon: Icons.badge_outlined,
                    label: 'Student number',
                    value: studentNumber.isEmpty ? 'Not available' : studentNumber,
                  ),
                  ProfileInfoItem(
                    icon: Icons.class_outlined,
                    label: 'Class',
                    value: className.isEmpty ? 'Not enrolled' : className,
                  ),
                  ProfileInfoItem(
                    icon: Icons.layers_outlined,
                    label: 'Semester',
                    value: schoolClass['semester'] != null
                        ? 'Semester ${schoolClass['semester']}'
                        : 'Not available',
                  ),
                  ProfileInfoItem(
                    icon: Icons.menu_book_rounded,
                    label: 'Enrolled subjects',
                    value: 'View my subjects',
                    onTap: () => context.push('/student/subjects'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const StudentSectionTitle(title: 'Account and security'),
              _GroupedActionCard(
                children: [
                  _ActionTile(
                    icon: Icons.edit_outlined,
                    iconBg: palette.lightBlue,
                    iconColor: palette.blueAccent,
                    title: 'Edit profile',
                    subtitle: 'Update your display name and phone number',
                    onTap: () => context.push('/student/profile/edit'),
                  ),
                  _ActionTile(
                    icon: Icons.lock_outline_rounded,
                    iconBg: palette.lavender,
                    iconColor: palette.indigoAccent,
                    title: 'Change password',
                    subtitle: 'Update your sign-in password',
                    onTap: () => context.push('/student/settings/password'),
                  ),
                  _ActionTile(
                    icon: Icons.phone_android_rounded,
                    iconBg: palette.lightTeal,
                    iconColor: palette.teal,
                    title: 'Registered device',
                    subtitle: 'Check approval status or request replacement',
                    onTap: () => context.push('/student/device'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const StudentSectionTitle(title: 'Preferences and support'),
              _GroupedActionCard(
                children: [
                  _ActionTile(
                    icon: Icons.palette_outlined,
                    iconBg: palette.secondarySurface,
                    iconColor: palette.primary,
                    title: 'Settings',
                    subtitle: 'Theme appearance and app preferences',
                    onTap: () => context.push('/student/settings'),
                  ),
                  _ActionTile(
                    icon: Icons.help_outline_rounded,
                    iconBg: palette.amber,
                    iconColor: palette.warning,
                    title: 'Help & Support',
                    subtitle: 'FAQs, Bluetooth attendance & troubleshooting',
                    onTap: () => context.push('/student/help'),
                  ),
                  _ActionTile(
                    icon: Icons.info_outline_rounded,
                    iconBg: palette.lightBlue,
                    iconColor: palette.info,
                    title: 'About BluMark',
                    subtitle: 'Application details and version info',
                    onTap: () => showAboutBluMarkSheet(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              StudentSurfaceCard(
                padding: EdgeInsets.zero,
                color: palette.rose.withValues(alpha: palette.dark ? 0.65 : 0.7),
                borderColor: palette.error.withValues(alpha: 0.28),
                elevated: false,
                onTap: () => _confirmSignOut(context, ref),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: palette.error.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.logout_rounded,
                          color: palette.error,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sign out',
                              style: StudentTypography.cardTitle.copyWith(
                                color: palette.error,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Sign out of your student account on this device',
                              style: StudentTypography.secondaryInfo.copyWith(
                                color: palette.error.withValues(alpha: 0.85),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.error.withValues(alpha: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _confirmSignOut(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final palette = StudentPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will need to sign in again with your institution credentials to access BluMark Student.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(authProvider.notifier).logout();
    }
  }
}

class _GroupedActionCard extends StatelessWidget {
  const _GroupedActionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return StudentSurfaceCard(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(height: 1, indent: 60, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: StudentTypography.cardTitle.copyWith(
                      fontSize: 15,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: StudentTypography.secondaryInfo.copyWith(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAboutBluMarkSheet(BuildContext context, WidgetRef ref) {
  final palette = StudentPalette.of(context);
  final meta = ref.read(appMetadataProvider).asData?.value;
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 52,
                  height: 52,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BluMark Student',
                      style: StudentTypography.sectionHeading.copyWith(
                        fontSize: 20,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      meta?.displayVersion ?? 'Version info unavailable',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'BluMark is a Bluetooth Low Energy (BLE) attendance and academic companion designed for verified student devices and institution-isolated academic records.',
            style: StudentTypography.body.copyWith(
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
  );
}
