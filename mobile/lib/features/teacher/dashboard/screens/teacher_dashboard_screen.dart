import '../../attendance/screens/teacher_risk_screen.dart';
import '../../providers/teacher_recovery_provider.dart';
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
import '../widgets/teacher_quick_actions.dart';
import '../widgets/teacher_summary_card.dart';
import '../widgets/today_classes_card.dart';

class TeacherDashboardScreen extends ConsumerWidget {
  const TeacherDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final authUser = ref.watch(authProvider).user;
    final dashboardAsync = ref.watch(teacherDashboardProvider);
    final profileAsync = ref.watch(teacherProfileProvider);
    final unreadCount =
        ref.watch(teacherUnreadNotificationsCountProvider).asData?.value ?? 0;
    final recovery = ref.watch(teacherRecoveryProvider);
    final liveSession = ref.watch(teacherLiveBleSessionProvider);
    final backendActive = ref
        .watch(teacherActiveBackendSessionProvider)
        .asData
        ?.value;

    final profileData = profileAsync.asData?.value ?? const <String, dynamic>{};
    final dashData = dashboardAsync.asData?.value ?? const <String, dynamic>{};
    final dashProfile = teacherMap(dashData['profile']);
    final teacherDetails = teacherMap(profileData['teacherDetails']);
    final department = teacherMap(
      dashProfile['department'] ?? teacherDetails['department'],
    );
    final institution = teacherMap(profileData['institution']);

    final rawName = teacherString(
      dashProfile['fullName'],
      teacherString(profileData['fullName'], authUser?.fullName ?? 'Teacher'),
    );
    final displayName = teacherDisplayName(rawName);
    final departmentName = teacherDisplayName(
      teacherString(department['name']),
    );
    final employeeId = teacherString(
      dashProfile['employeeId'],
      teacherString(teacherDetails['employeeId']),
    );
    final institutionName = teacherDisplayName(
      teacherString(institution['name']),
    );
    final institutionCode = teacherString(institution['code']);

    final hasActiveSession =
        liveSession.hasActiveSession || backendActive != null;

    return Scaffold(
      backgroundColor: palette.background,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: palette.primaryAction,
            onRefresh: () async {
              ref.invalidate(teacherDashboardProvider);
              ref.invalidate(teacherRiskSummaryProvider);
              ref.invalidate(teacherProfileProvider);
              ref.invalidate(teacherUnreadNotificationsCountProvider);
              ref.invalidate(teacherActiveBackendSessionProvider);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    isCompactPhone(context) ? 14 : 16,
                    10,
                    isCompactPhone(context) ? 14 : 16,
                    24,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _DashboardTopBar(
                        displayName: displayName,
                        unreadCount: unreadCount,
                        palette: palette,
                      ),
                      const SizedBox(height: 12),
                      _WelcomeBanner(
                        displayName: displayName,
                        departmentName: departmentName,
                        employeeId: employeeId,
                        institutionName: institutionName,
                        institutionCode: institutionCode,
                        palette: palette,
                      ),
                      const SizedBox(height: 14),
                      if (recovery.unresolved > 0 || recovery.failed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: TeacherSurfaceCard(
                            color: palette.tealTint,
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: const Icon(Icons.sync_problem_outlined),
                              title: const Text('Session recovery'),
                              subtitle: Text(
                                recovery.failed
                                    ? 'Could not load stored attendance'
                                    : '${recovery.unresolved} unresolved check-ins',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () =>
                                  context.push('/teacher/attendance/recovery'),
                            ),
                          ),
                        ),
                      const TeacherResumeSessionBanner(),
                      const TeacherRiskDashboardCard(),
                      if (!hasActiveSession) ...[
                        _StartAttendanceCta(palette: palette),
                        const SizedBox(height: 18),
                      ],
                      dashboardAsync.when(
                        data: (data) {
                          final schedule = teacherMaps(data['todaySchedule']);
                          final attendanceSummary = teacherMap(
                            data['attendanceSummary'],
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const TeacherSectionHeading(
                                title: 'Academic overview',
                              ),
                              const SizedBox(height: 10),
                              TeacherSummaryCard(
                                data: data,
                                attendanceSummary: attendanceSummary,
                                todayCount: schedule.length,
                              ),
                              const SizedBox(height: 20),
                              const TeacherQuickActions(),
                              const SizedBox(height: 22),
                              TeacherSectionHeading(
                                title: 'Today\'s schedule',
                                subtitle: teacherDate(DateTime.now()),
                                actionLabel: 'Full timetable',
                                onAction: () =>
                                    context.go('/teacher/timetable'),
                              ),
                              const SizedBox(height: 10),
                              TodayClassesCard(data: data, hidePastSlots: true),
                            ],
                          );
                        },
                        loading: () => const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TeacherSkeletonBox(height: 104),
                            SizedBox(height: 12),
                            TeacherSkeletonBox(height: 104),
                            SizedBox(height: 16),
                            TeacherSkeletonBox(height: 132),
                          ],
                        ),
                        error: (error, _) => Column(
                          children: [
                            TeacherErrorState(
                              message: teacherFriendlyError(
                                error,
                                'Could not load your teaching dashboard.',
                              ),
                              onRetry: () {
                                ref.invalidate(teacherDashboardProvider);
                                ref.invalidate(teacherProfileProvider);
                              },
                            ),
                            const SizedBox(height: 20),
                            const TeacherQuickActions(),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      endDrawer: const TeacherNavigationDrawer(),
      bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 0),
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({
    required this.displayName,
    required this.unreadCount,
    required this.palette,
  });

  final String displayName;
  final int unreadCount;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: palette.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'BluMark',
                    style: TeacherTypography.sectionHeading.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tealTint,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: palette.brandAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'Teacher',
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.primaryAction,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => context.push('/teacher/notifications'),
              style: IconButton.styleFrom(
                backgroundColor: palette.surface,
                side: BorderSide(color: palette.border),
                minimumSize: const Size(44, 44),
              ),
              icon: Icon(
                Icons.notifications_none_rounded,
                color: palette.textPrimary,
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                right: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  decoration: BoxDecoration(
                    color: palette.error,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: palette.surface, width: 1.5),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: teacherFontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        TeacherAvatar(
          name: displayName,
          radius: 21,
          onTap: () => context.go('/teacher/profile'),
        ),
      ],
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({
    required this.displayName,
    required this.departmentName,
    required this.employeeId,
    required this.institutionName,
    required this.institutionCode,
    required this.palette,
  });

  final String displayName;
  final String departmentName;
  final String employeeId;
  final String institutionName;
  final String institutionCode;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final instLine = institutionCode.isNotEmpty && institutionName.isNotEmpty
        ? '$institutionName ($institutionCode)'
        : institutionName.isNotEmpty
        ? institutionName
        : institutionCode;

    return TeacherGradientCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  teacherTimeGreeting(),
                  style: TeacherTypography.supporting.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  teacherDate(DateTime.now()),
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 11.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            displayName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TeacherTypography.greetingTitle.copyWith(
              color: Colors.white,
            ),
          ),
          if (departmentName.isNotEmpty || employeeId.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (departmentName.isNotEmpty) departmentName,
                if (employeeId.isNotEmpty) 'ID: $employeeId',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TeacherTypography.supporting.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ],
          if (instLine.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.account_balance_outlined,
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    instLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StartAttendanceCta extends StatelessWidget {
  const _StartAttendanceCta({required this.palette});
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return TeacherGradientCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      gradient: palette.actionGradient,
      onTap: () => context.push('/teacher/attendance/create'),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.bluetooth_searching_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Start attendance',
                  style: TeacherTypography.cardHeading.copyWith(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Create a Bluetooth attendance session',
                  style: TeacherTypography.supporting.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}
