import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/attendance_filter_bar.dart';
import '../widgets/attendance_history_list.dart';
import '../widgets/attendance_overview_card.dart';

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key, required this.onNavigateToNearby});

  final VoidCallback onNavigateToNearby;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final summaryAsync = ref.watch(attendanceSummaryProvider);
    final fromFilter = ref.watch(attendanceFromFilterProvider);
    final toFilter = ref.watch(attendanceToFilterProvider);
    final hasFilters = AttendanceFilterBar.activeCount(ref) > 0;

    return StudentAsyncPage(
      value: ref.watch(filteredAttendanceHistoryProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 4)),
      onRefresh: () async {
        ref.invalidate(attendanceSummaryProvider);
        ref.invalidate(attendanceHistoryProvider);
        ref.invalidate(filteredAttendanceHistoryProvider);
      },
      builder: (history) {
        final records = studentMaps(history['records']);
        final reportingPeriod = _computeReportingPeriod(
          records: records,
          fromFilter: fromFilter,
          toFilter: toFilter,
        );

        return StudentPage(
          title: 'Attendance',
          subtitle: 'Participation & session analytics',
          actions: [
            IconButton(
              tooltip: 'My attendance requests',
              icon: const Icon(Icons.assignment_outlined),
              onPressed: () =>
                  context.push('/student/attendance/correction-requests'),
            ),
            IconButton(
              tooltip: 'How attendance is calculated',
              icon: Icon(
                Icons.info_outline_rounded,
                color: palette.textPrimary,
              ),
              onPressed: () => _showCalculationInfo(context),
            ),
            IconButton(
              onPressed: onNavigateToNearby,
              icon: Icon(
                Icons.bluetooth_searching_rounded,
                color: palette.primary,
              ),
              tooltip: 'Nearby Bluetooth sessions',
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summaryAsync.when(
                data: (summary) {
                  final subjects = studentMaps(summary['subjects']);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AttendanceOverviewCard(
                        attendance: summary,
                        reportingPeriod: reportingPeriod,
                      ),
                      if (subjects.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        StudentSectionTitle(
                          title: 'Subject analytics',
                          subtitle:
                              '${subjects.length} ${subjects.length == 1 ? 'subject' : 'subjects'} tracked',
                        ),
                        for (final subject in subjects)
                          _SubjectAnalyticsCard(subject: subject),
                      ],
                    ],
                  );
                },
                loading: () => const Column(
                  children: [
                    StudentSkeletonBox(height: 184, radius: 20),
                    SizedBox(height: 16),
                    StudentSkeletonBox(height: 92, radius: 16),
                  ],
                ),
                error: (error, stackTrace) => StudentSurfaceCard(
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: palette.error),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Attendance summary is currently unavailable.',
                          style: StudentTypography.body.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              StudentSectionTitle(
                title: 'Attendance history',
                subtitle: records.isNotEmpty
                    ? '${records.length} ${records.length == 1 ? 'record' : 'records'} shown'
                    : null,
              ),
              summaryAsync.maybeWhen(
                data: (summary) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AttendanceFilterBar(
                    subjects: studentMaps(summary['subjects']),
                  ),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              AttendanceHistoryList(
                records: records,
                hasActiveFilters: hasFilters,
                onClearFilters: () => AttendanceFilterBar.clearAll(ref),
              ),
            ],
          ),
        );
      },
    );
  }

  static void _showCalculationInfo(BuildContext context) {
    final palette = StudentPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: palette.teal),
            const SizedBox(width: 10),
            const Expanded(child: Text('Attendance calculation')),
          ],
        ),
        content: const Text(
          'Your attendance percentage is calculated from all completed or expired sessions for your enrolled classes. Sessions marked as Present, Late, or Excused count toward your attended sessions.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  static String? _computeReportingPeriod({
    required List<Map<String, dynamic>> records,
    DateTime? fromFilter,
    DateTime? toFilter,
  }) {
    if (fromFilter != null && toFilter != null) {
      return '${studentDate(fromFilter)} – ${studentDate(toFilter)}';
    }
    final dates = records
        .map(
          (r) => DateTime.tryParse(studentString(r['date'] ?? r['startTime'])),
        )
        .whereType<DateTime>()
        .map((d) => d.toLocal())
        .toList();
    if (dates.isEmpty) return null;
    dates.sort();
    final first = dates.first;
    final last = dates.last;
    if (DateUtils.isSameDay(first, last)) {
      return studentDate(first);
    }
    return '${studentDate(first)} – ${studentDate(last)}';
  }
}

class _SubjectAnalyticsCard extends StatelessWidget {
  const _SubjectAnalyticsCard({required this.subject});

  final Map<String, dynamic> subject;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final name = studentDisplayName(
      studentString(subject['subjectName'], 'Subject'),
    );
    final code = studentString(subject['subjectCode']);
    final attended = studentInt(subject['presentSessions']);
    final total = studentInt(subject['totalSessions']);
    final lateCount = studentInt(subject['lateSessions']);
    final excusedCount = studentInt(subject['excusedSessions']);
    final absentCount = studentInt(subject['absentSessions']);
    final pct = (subject['attendancePercentage'] as num? ?? 0).toDouble().clamp(
      0.0,
      100.0,
    );
    final pctLabel = '${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)}%';
    final policyStatus = studentString(subject['policyStatus']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StudentSurfaceCard(
        padding: const EdgeInsets.all(14),
        radius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (code.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.lightBlue,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            code,
                            style: StudentTypography.secondaryInfo.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                      ],
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StudentTypography.cardTitle.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      pctLabel,
                      style: StudentTypography.sectionHeading.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: palette.teal,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (policyStatus.isNotEmpty)
                      Text(
                        policyStatus,
                        style: StudentTypography.secondaryInfo.copyWith(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: pct / 100),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
                  color: palette.teal,
                  backgroundColor: palette.border,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '$attended of $total attended',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (absentCount > 0)
                  _MiniChip(
                    label: '$absentCount absent',
                    color: palette.error,
                    bg: palette.rose,
                  ),
                if (lateCount > 0)
                  _MiniChip(
                    label: '$lateCount late',
                    color: palette.warning,
                    bg: palette.amber,
                  ),
                if (excusedCount > 0)
                  _MiniChip(
                    label: '$excusedCount excused',
                    color: palette.info,
                    bg: palette.lightBlue,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.label, required this.color, required this.bg});

  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: StudentTypography.secondaryInfo.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
