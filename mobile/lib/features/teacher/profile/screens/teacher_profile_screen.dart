import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/teacher_bottom_navigation.dart';
import '../../presentation/widgets/teacher_navigation_drawer.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_live_session_provider.dart';
import '../../providers/teacher_providers.dart';

class TeacherProfileScreen extends ConsumerWidget {
  const TeacherProfileScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final liveSession = ref.read(teacherLiveBleSessionProvider);
    final hasLive = liveSession.hasActiveSession;
    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'Sign Out?',
      message: hasLive
          ? 'A live attendance session is currently active on this device. Signing out will stop local Bluetooth advertising. Do you want to sign out?'
          : 'You will need to sign in again with your institution email and password.',
      confirmLabel: 'Sign Out',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (confirmed != true || !context.mounted) return;
    if (hasLive || liveSession.bleStarted) {
      await ref
          .read(teacherLiveBleSessionProvider.notifier)
          .stopAndClearAfterSessionEnded();
    }
    await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final profileAsync = ref.watch(teacherProfileProvider);
    final subjectsAsync = ref.watch(teacherSubjectsProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(
          'Profile',
          style: TeacherTypography.largePageTitle.copyWith(
            fontSize: 22,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/teacher/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: RefreshIndicator(
          color: palette.primaryAction,
          onRefresh: () async {
            ref.invalidate(teacherProfileProvider);
            ref.invalidate(teacherSubjectsProvider);
          },
          child: profileAsync.when(
            data: (data) {
              final profile = data['profile'] is Map
                  ? teacherMap(data['profile'])
                  : data;
              final teacherDetails = teacherMap(profile['teacherDetails']);
              final institution = teacherMap(profile['institution']);
              final deptObj =
                  profile['department'] ?? teacherDetails['department'];
              final departmentName = teacherDisplayName(
                deptObj is Map
                    ? teacherString(deptObj['name'], 'Department')
                    : teacherString(deptObj, 'Department'),
              );

              final fullName = teacherDisplayName(
                teacherString(
                  profile['fullName'],
                  user?.fullName ?? 'Teacher',
                ),
              );
              final email = teacherString(
                profile['email'],
                user?.email ?? 'Not provided',
              );
              final phone = teacherString(profile['phone'], 'Not provided');
              final employeeId = teacherString(
                profile['employeeId'],
                teacherString(teacherDetails['employeeId'], 'Not assigned'),
              );
              final institutionName = teacherDisplayName(
                teacherString(institution['name']),
              );
              final institutionCode = teacherString(institution['code']);

              final assignments = teacherMaps(
                subjectsAsync.asData?.value['subjects'] ??
                    subjectsAsync.asData?.value['data'] ??
                    subjectsAsync.asData?.value,
              );

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isCompactPhone(context) ? 14 : 16,
                  10,
                  isCompactPhone(context) ? 14 : 16,
                  28,
                ),
                children: [
                  const TeacherResumeSessionBanner(),
                  // 1. Gradient Identity Card
                  TeacherGradientCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        TeacherAvatar(
                          name: fullName,
                          radius: 34,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          fullName,
                          textAlign: TextAlign.center,
                          style: TeacherTypography.greetingTitle.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (departmentName.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  departmentName,
                                  style: TeacherTypography.supporting.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'ID: $employeeId',
                                style: TeacherTypography.supporting.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (institutionName.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            institutionCode.isNotEmpty
                                ? '$institutionName ($institutionCode)'
                                : institutionName,
                            textAlign: TextAlign.center,
                            style: TeacherTypography.supporting.copyWith(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Personal & Professional Info
                  TeacherSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Contact & Academic Details',
                          style: TeacherTypography.sectionHeading.copyWith(
                            fontSize: 16,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ProfileRow(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: email,
                          palette: palette,
                        ),
                        _ProfileRow(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: phone,
                          palette: palette,
                        ),
                        _ProfileRow(
                          icon: Icons.badge_outlined,
                          label: 'Employee ID',
                          value: employeeId,
                          palette: palette,
                        ),
                        _ProfileRow(
                          icon: Icons.domain_outlined,
                          label: 'Department',
                          value: departmentName,
                          palette: palette,
                          showDivider: institutionName.isNotEmpty,
                        ),
                        if (institutionName.isNotEmpty)
                          _ProfileRow(
                            icon: Icons.account_balance_outlined,
                            label: 'Institution',
                            value: institutionCode.isNotEmpty
                                ? '$institutionName ($institutionCode)'
                                : institutionName,
                            palette: palette,
                            showDivider: false,
                          ),
                      ],
                    ),
                  ),
                  if (assignments.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    TeacherSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Teaching Assignments (${assignments.length})',
                            style: TeacherTypography.sectionHeading.copyWith(
                              fontSize: 16,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final a in assignments)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.tealTint,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: palette.brandAccent
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    _assignmentLabel(a),
                                    style: TeacherTypography.supporting
                                        .copyWith(
                                          fontSize: 12,
                                          color: palette.primaryAction,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // 3. Account & Preferences Menu
                  TeacherSurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        _MenuTile(
                          icon: Icons.edit_outlined,
                          tint: palette.tealTint,
                          accent: palette.primaryAction,
                          title: 'Edit profile',
                          subtitle: 'Update your display name and phone number',
                          palette: palette,
                          onTap: () => context.push('/teacher/profile/edit'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _MenuTile(
                          icon: Icons.lock_outline_rounded,
                          tint: palette.indigoTint,
                          accent: palette.indigoAccent,
                          title: 'Change password',
                          subtitle: 'Update your account password',
                          palette: palette,
                          onTap: () =>
                              context.push('/teacher/settings/password'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _MenuTile(
                          icon: Icons.settings_outlined,
                          tint: palette.blueTint,
                          accent: palette.info,
                          title: 'Settings',
                          subtitle: 'Appearance (Light / Dark) & app details',
                          palette: palette,
                          onTap: () => context.push('/teacher/settings'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _MenuTile(
                          icon: Icons.help_outline_rounded,
                          tint: palette.amberTint,
                          accent: palette.warning,
                          title: 'Help centre',
                          subtitle:
                              'Attendance workflows, BLE & troubleshooting',
                          palette: palette,
                          onTap: () => context.push('/teacher/help'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Separate Destructive Sign Out Card
                  TeacherSurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    color: palette.redTint,
                    borderColor: palette.error.withValues(alpha: 0.35),
                    onTap: () => _confirmSignOut(context, ref),
                    child: Row(
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          color: palette.error,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Sign out',
                            style: TeacherTypography.cardHeading.copyWith(
                              color: palette.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.error,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
            loading: () => const TeacherListSkeleton(itemCount: 4),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pageInsets(context),
              children: [
                TeacherErrorState(
                  message: teacherFriendlyError(
                    error,
                    'Failed to load your profile.',
                  ),
                  onRetry: () => ref.invalidate(teacherProfileProvider),
                ),
              ],
            ),
          ),
        ),
      ),
      endDrawer: const TeacherNavigationDrawer(),
      bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 4),
    );
  }

  static String _assignmentLabel(Map<String, dynamic> a) {
    final subject = teacherDisplayName(
      teacherString(teacherMap(a['subject'])['name'], 'Subject'),
    );
    final cls = teacherMap(a['schoolClass']);
    final clsName = teacherDisplayName(teacherString(cls['name']));
    final div = teacherString(cls['division']);
    final classPart =
        div.isNotEmpty && clsName.isNotEmpty ? '$clsName ($div)' : clsName;
    return classPart.isNotEmpty ? '$subject · $classPart' : subject;
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final TeacherPalette palette;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.tealTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: palette.primaryAction),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      style: TeacherTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.tint,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color accent;
  final String title;
  final String subtitle;
  final TeacherPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: accent, size: 20),
      ),
      title: Text(
        title,
        style: TeacherTypography.cardHeading.copyWith(
          fontSize: 15,
          color: palette.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TeacherTypography.supporting.copyWith(
          fontSize: 12,
          color: palette.textSecondary,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: palette.textSecondary,
      ),
    );
  }
}
