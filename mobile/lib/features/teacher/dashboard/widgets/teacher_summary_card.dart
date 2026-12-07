import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../presentation/widgets/teacher_ui.dart';

class TeacherSummaryCard extends StatelessWidget {
  const TeacherSummaryCard({
    super.key,
    required this.data,
    this.attendanceSummary,
    this.todayCount,
  });

  final Map<String, dynamic> data;
  final Map<String, dynamic>? attendanceSummary;
  final int? todayCount;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final summary = data['summary'] is Map
        ? teacherMap(data['summary'])
        : data;
    final attSummary = attendanceSummary ??
        (data['attendanceSummary'] is Map
            ? teacherMap(data['attendanceSummary'])
            : <String, dynamic>{});

    final classesCount = teacherInt(
      summary['totalClasses'] ?? summary['classesCount'],
    );
    final subjectsCount = teacherInt(
      summary['totalSubjects'] ?? summary['subjectsCount'],
    );
    final studentsCount = teacherInt(
      summary['totalStudents'] ?? summary['studentsCount'],
    );
    final sessionsCount = teacherInt(
      summary['totalAttendanceSessions'] ?? summary['sessionsCount'],
    );
    final totalRecords = teacherInt(attSummary['total']);
    final percentage = teacherDouble(attSummary['attendancePercentage']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final twoCol = constraints.maxWidth / scale >= 245;
            final cardWidth = twoCol
                ? (constraints.maxWidth - 10) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: TeacherMetricCard(
                    label: 'Assigned classes',
                    value: classesCount.toString(),
                    icon: Icons.class_rounded,
                    accentColor: palette.primaryAction,
                    tintColor: palette.tealTint,
                    supporting: '$subjectsCount subjects',
                    onTap: () => context.go('/teacher/classes'),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: TeacherMetricCard(
                    label: 'Active students',
                    value: studentsCount.toString(),
                    icon: Icons.groups_rounded,
                    accentColor: palette.info,
                    tintColor: palette.blueTint,
                    supporting: 'Across assigned classes',
                    onTap: () => context.push('/teacher/students'),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: TeacherMetricCard(
                    label: 'Sessions held',
                    value: sessionsCount.toString(),
                    icon: Icons.sensors_rounded,
                    accentColor: palette.indigoAccent,
                    tintColor: palette.indigoTint,
                    supporting: todayCount != null
                        ? '$todayCount scheduled today'
                        : 'Total recorded',
                    onTap: () => context.push('/teacher/attendance/history'),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: TeacherMetricCard(
                    label: 'Attendance rate',
                    value: totalRecords > 0
                        ? '${percentage.toStringAsFixed(percentage % 1 == 0 ? 0 : 1)}%'
                        : '—',
                    icon: Icons.analytics_outlined,
                    accentColor: palette.success,
                    tintColor: palette.greenTint,
                    supporting: totalRecords > 0
                        ? 'All recorded sessions'
                        : 'No records yet',
                    onTap: () => context.push('/teacher/attendance/history'),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
