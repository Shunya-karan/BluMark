import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../../fees/providers/fee_providers.dart';
import '../../fees/utils/fee_formatters.dart';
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
    final palette = StudentPalette.of(context);

    return StudentAsyncPage(
      value: ref.watch(studentDashboardProvider),
      skeleton: const Scaffold(body: StudentDashboardSkeleton()),
      onRefresh: () async {
        ref.invalidate(unreadNotificationsProvider);
        ref.invalidate(studentDashboardProvider);
        ref.invalidate(attendanceInsightsProvider);
        ref.invalidate(feeOverviewProvider);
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

        final unreadCount =
            unread ??
            notifications.where((item) => item['readAt'] == null).length;

        final rawName = studentString(
          profile['fullName'],
          user?.fullName ?? 'Student',
        );
        final formattedName = studentDisplayName(rawName);
        final className = studentDisplayName(
          studentString(schoolClass['name']),
        );
        final semester = schoolClass['semester'] != null
            ? 'Semester ${schoolClass['semester']}'
            : '';
        final academicLine = [
          className,
          semester,
        ].where((label) => label.isNotEmpty).join(' · ');
        final institutionName = studentDisplayName(
          studentString(institution['shortName'] ?? institution['name']),
        );

        return StudentPage(
          title: 'BluMark Student',
          showAppBar: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Refined Brand Top Bar
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: palette.border.withValues(alpha: 0.7),
                        ),
                        boxShadow: palette.cardShadow,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 28,
                          height: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'BluMark',
                        style: StudentTypography.largePageTitle.copyWith(
                          fontSize: 21,
                          color: palette.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    _TopBarIconButton(
                      tooltip: unreadCount > 0
                          ? 'Notifications, $unreadCount unread'
                          : 'Notifications',
                      onTap: () => context.push('/student/notifications'),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.notifications_outlined,
                            size: 21,
                            color: palette.textPrimary,
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: -5,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.error,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: palette.surface,
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    unreadCount > 99 ? '99+' : '$unreadCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Profile',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => onTab(4),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.secondarySurface,
                            border: Border.all(
                              color: studentSignature.withValues(alpha: 0.65),
                              width: 1.6,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              _initials(rawName),
                              style: StudentTypography.secondaryInfo.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: palette.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              DashboardHeader(
                institution: institutionName,
                details: academicLine,
                name: formattedName,
              ),
              const SizedBox(height: 14),
              AttendanceSummaryCard(
                attendance: studentMap(data['attendance']),
                onDetails: () => onTab(1),
              ),
              const SizedBox(height: 14),
              _InsightsShortcut(),
              const SizedBox(height: 14),
              // Primary Mark Attendance Action
              StudentScaleTap(
                borderRadius: BorderRadius.circular(18),
                onTap: () => onTab(2),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: palette.actionGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (palette.dark
                                    ? Colors.black
                                    : const Color(0xff0f766e))
                                .withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.bluetooth_searching_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mark attendance',
                              style: StudentTypography.cardTitle.copyWith(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Discover nearby Bluetooth sessions',
                              style: StudentTypography.secondaryInfo.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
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
                ),
              ),
              const SizedBox(height: 20),
              const StudentSectionTitle(title: 'Quick actions'),
              QuickActions(onTab: onTab, unreadCount: unreadCount),
              const SizedBox(height: 14),
              const _FeesShortcut(),
              const SizedBox(height: 22),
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
                    .indexed
                    .map(
                      (entry) => TodayTimetableCard(
                        slot: entry.$2,
                        dashboardIndex: entry.$1,
                      ),
                    ),
              const SizedBox(height: 20),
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
                    .map(
                      (item) => RecentNotificationsCard(
                        notification: item,
                        onTap: () => context.push('/student/notifications'),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _TopBarIconButton extends StatelessWidget {
  const _TopBarIconButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border.withValues(alpha: 0.75)),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
  return parts.isEmpty ? 'S' : parts;
}

class _InsightsShortcut extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(attendanceInsightsProvider).asData?.value;
    final subjects = studentMaps(data?['subjects']);
    final flagged =
        subjects
            .where(
              (subject) => const [
                'CRITICAL',
                'AT_RISK',
                'WARNING',
              ].contains(subject['risk']),
            )
            .toList()
          ..sort((a, b) {
            const priority = {'CRITICAL': 0, 'AT_RISK': 1, 'WARNING': 2};
            final rank = priority[a['risk']]!.compareTo(priority[b['risk']]!);
            if (rank != 0) return rank;
            return (a['attendancePercentage'] as num).compareTo(
              b['attendancePercentage'] as num,
            );
          });
    final prioritySubject = flagged.isEmpty ? null : flagged.first;
    final atRisk = subjects
        .where((s) => s['risk'] == 'AT_RISK' || s['risk'] == 'CRITICAL')
        .length;
    final warnings = subjects.where((s) => s['risk'] == 'WARNING').length;
    final palette = StudentPalette.of(context);
    final hasOnTrack = subjects.any((subject) => subject['risk'] == 'ON_TRACK');
    final (
      background,
      accent,
      icon,
      status,
    ) = switch (prioritySubject?['risk']) {
      'CRITICAL' || 'AT_RISK' => (
        palette.rose,
        palette.error,
        Icons.error_outline_rounded,
        'Below target',
      ),
      'WARNING' => (
        palette.amber,
        palette.warning,
        Icons.warning_amber_rounded,
        'Close to target',
      ),
      _ when hasOnTrack => (
        palette.green,
        palette.success,
        Icons.check_circle_outline_rounded,
        'On track',
      ),
      _ => (palette.lightBlue, palette.primary, Icons.insights_rounded, null),
    };
    final String message;
    if (prioritySubject != null) {
      final name = studentDisplayName(
        studentString(prioritySubject['subjectName']),
      );
      final rate = prioritySubject['attendancePercentage'];
      final target = prioritySubject['targetPercent'];
      message = '$name: $rate% attendance · $target% target';
    } else if (hasOnTrack) {
      message = 'Subjects with recorded sessions are on track.';
    } else {
      message = data == null
          ? 'View attendance and plan upcoming sessions.'
          : 'Insights appear after your first counted session.';
    }

    return StudentSurfaceCard(
      color: background,
      borderColor: accent.withValues(alpha: 0.45),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: ExcludeSemantics(child: Icon(icon, color: accent)),
        title: Text(
          'Attendance insights',
          style: StudentTypography.cardTitle.copyWith(
            color: palette.textPrimary,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (status != null)
              Text(
                status,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            Text(message, style: TextStyle(color: palette.textSecondary)),
            if (flagged.length > 1)
              Text(
                [
                  if (atRisk > 0) '$atRisk below target',
                  if (warnings > 0) '$warnings close to target',
                ].join(' · '),
                style: TextStyle(color: palette.textSecondary),
              ),
          ],
        ),
        trailing: Icon(Icons.chevron_right, color: palette.textPrimary),
        onTap: () => context.push('/student/attendance/insights'),
      ),
    );
  }
}

class _FeesShortcut extends ConsumerWidget {
  const _FeesShortcut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final overview = ref.watch(feeOverviewProvider).asData?.value;
    final summary = overview?.summary;

    final String subtitle;
    final Color accent;
    final Color background;
    final IconData icon;

    if (summary == null) {
      subtitle = 'View balances, installments, and PDF receipts';
      accent = palette.teal;
      background = palette.surface;
      icon = Icons.receipt_long_rounded;
    } else if (summary.assignmentCount == 0) {
      subtitle = 'No fees currently assigned';
      accent = palette.textSecondary;
      background = palette.surface;
      icon = Icons.receipt_long_outlined;
    } else if (summary.outstandingMinor == 0) {
      subtitle = 'All assigned fees paid';
      accent = palette.success;
      background = palette.green;
      icon = Icons.verified_rounded;
    } else if (summary.overdueMinor > 0) {
      subtitle =
          '${formatInrMinor(summary.outstandingMinor, currency: summary.currency)} due · Overdue ${formatInrMinor(summary.overdueMinor, currency: summary.currency)}';
      accent = palette.error;
      background = palette.rose;
      icon = Icons.warning_amber_rounded;
    } else {
      final next = summary.nextInstallment;
      final nextText = next?.dueOn != null
          ? ' · Next due ${formatFeeCalendarDate(next!.dueOn)}'
          : '';
      subtitle =
          '${formatInrMinor(summary.outstandingMinor, currency: summary.currency)} remaining$nextText';
      accent = palette.teal;
      background = palette.surface;
      icon = Icons.account_balance_wallet_outlined;
    }

    return StudentSurfaceCard(
      color: background,
      borderColor: summary != null && summary.overdueMinor > 0
          ? palette.error.withValues(alpha: 0.45)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => context.push('/student/fees'),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Fees',
                  style: StudentTypography.cardTitle.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: summary != null && summary.overdueMinor > 0
                        ? palette.error
                        : palette.textSecondary,
                    fontWeight: summary != null && summary.overdueMinor > 0
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: palette.textPrimary),
        ],
      ),
    );
  }
}
